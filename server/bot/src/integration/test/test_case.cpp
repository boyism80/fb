#include <fb/bot/integration/test_case.h>

#include <fb/bot/integration/game_controller.h>
#include <fb/bot/integration/gateway_controller.h>
#include <fb/config.h>
#include <fb/game/protocol.h>
#include <fb/logger.h>

#include <algorithm>
#include <chrono>
#include <cstddef>
#include <cstdint>
#include <exception>
#include <format>
#include <memory>
#include <optional>
#include <queue>
#include <stdexcept>
#include <string>
#include <string_view>
#include <thread>
#include <unordered_map>
#include <utility>
#include <vector>

using namespace std::chrono_literals;
using namespace fb::bot::integration;

bot_integration_test::bot_integration_test(game_bot_controller& controller, uint32_t bot_count) :
    controller(controller),
    bot_count(bot_count)
{
    // Register common hooks for sequence and position responses
    this->controller.hook(this, this, &bot_integration_test::on_hook_sequence);
    this->controller.hook(this, this, &bot_integration_test::on_hook_position);
    this->controller.hook<game_resp::show>(this, [this](game_bot& bot, const auto& resp) {
        return this->on_hook_show(bot, resp);
    });

    this->controller.hook<game_resp::update_external>(this, [this](game_bot& bot, const auto& resp) {
        return this->on_hook_update_external(bot, resp);
    });

    this->controller.hook<game_resp::map_config>(this, [this](game_bot& bot, const auto& resp) {
        return this->on_hook_map_config(bot, resp);
    });

    this->controller.hook<game_resp::update_internal>(this, [this](game_bot& bot, const auto& resp) {
        return this->on_hook_update_internal(bot, resp);
    });
}

bot_integration_test::test_state bot_integration_test::get_state() const
{
    return this->_state;
}

void bot_integration_test::set_state(test_state state)
{
    this->assert_thread();
    this->_state = state;
}

bool bot_integration_test::is_complete() const
{
    return this->_state == test_state::completed;
}

bool bot_integration_test::is_running() const
{
    return this->_state == test_state::running;
}

void bot_integration_test::on_bot_connected(std::shared_ptr<fb::bot::game_bot> bot)
{
    this->assert_thread();

    auto slot = bot->slot();
    if (bot->transfer_from_bot_id() != 0 || slot.has_value() == false)
    {
        this->_test_bots.push_back(bot);
    }
    else
    {
        auto position = std::find_if(this->_test_bots.begin(), this->_test_bots.end(), [&slot](const auto& joined) {
            return joined->slot().has_value() && joined->slot().value() > slot.value();
        });

        this->_test_bots.insert(position, bot);
    }

    this->try_notify_ready();
}

void bot_integration_test::on_bot_disconnected(std::shared_ptr<fb::bot::game_bot> bot)
{
    fb::logger::debug("{}: Bot {} disconnected", this->name(), bot->fd());
}

void bot_integration_test::notify_ready()
{
    auto promise = this->_ready_promise;
    if (promise == nullptr)
        return;

    auto* seat = this->controller.seat_thread(this->suite_slot());
    if (seat == nullptr || seat->id() == std::this_thread::get_id())
    {
        // The ready wait may already have timed out, so completion can legitimately fail here.
        auto completion_exception = std::exception_ptr{};
        if (promise->try_set_value(completion_exception) == false && completion_exception != nullptr)
            std::rethrow_exception(completion_exception);

        return;
    }

    auto builder = seat->new_builder<void>();
    builder.func = [promise](auto&) -> async::task<void> {
        auto completion_exception = std::exception_ptr{};
        if (promise->try_set_value(completion_exception) == false && completion_exception != nullptr)
            std::rethrow_exception(completion_exception);

        co_return;
    };

    builder.enqueue();
}

void bot_integration_test::prepare_ready_wait()
{
    this->_ready_promise = std::make_shared<async::task_completion_source<void>>();
}

async::task<void> bot_integration_test::wait_until_ready()
{
    auto* seat = this->controller.seat_thread(this->suite_slot());
    if (seat == nullptr)
        throw std::runtime_error(std::format("{}: seat thread is not assigned", this->name()));

    if (this->_ready_promise == nullptr)
        this->prepare_ready_wait();

    if (this->is_ready() && this->get_state() == test_state::idle)
    {
        this->set_state(test_state::ready);
        this->_ready_promise->set_value();
    }

    auto promise = this->_ready_promise;
    auto error   = std::make_exception_ptr(
        std::runtime_error(std::format("{}: bots were not ready within {}s",
                                       this->name(),
                                       std::chrono::duration_cast<std::chrono::seconds>(READY_TIMEOUT).count())));
    auto timer = seat->settimer(
        [promise, error](auto& datetime, auto thread_id) -> async::task<void> {
            auto completion_exception = std::exception_ptr{};
            if (promise->try_set_exception(error, completion_exception) == false && completion_exception != nullptr)
                std::rethrow_exception(completion_exception);

            co_return;
        },
        READY_TIMEOUT,
        fb::timer::repeat_type::once);

    co_await promise->task();
    timer->cancel();
}

std::string bot_integration_test::key() const
{
    return this->name();
}

void bot_integration_test::suite_slot(uint32_t slot)
{
    this->_suite_slot = slot;
}

uint32_t bot_integration_test::suite_slot() const
{
    return this->_suite_slot;
}

void bot_integration_test::extra_slot(std::optional<uint32_t> slot)
{
    this->_extra_slot = slot;
}

std::optional<uint32_t> bot_integration_test::extra_slot() const
{
    return this->_extra_slot;
}

void bot_integration_test::needs_extra_slot(bool value)
{
    this->_needs_extra_slot = value;
}

bool bot_integration_test::needs_extra_slot() const
{
    return this->_needs_extra_slot;
}

void bot_integration_test::serial(bool value)
{
    this->_serial = value;
}

bool bot_integration_test::serial() const
{
    return this->_serial;
}

async::task<void> bot_integration_test::on_finished()
{
    auto                  bots = this->get_test_bots();
    std::vector<uint32_t> bot_ids;
    for (auto& bot : bots)
    {
        if (bot == nullptr)
            continue;

        bot_ids.push_back(bot->id);
        bot->close();
    }

    auto deadline = std::chrono::steady_clock::now() + 10s;
    while (true)
    {
        auto remaining = size_t{0};
        for (auto id : bot_ids)
        {
            if (this->controller.contains(id))
                remaining++;
        }

        if (remaining == 0)
            break;

        if (std::chrono::steady_clock::now() >= deadline)
            break;

        auto* thread = this->controller.seat_thread(this->suite_slot());
        if (thread == nullptr)
            break;

        co_await thread->sleep(50ms);
    }

    fb::logger::debug("{} test finished - all bots disconnected", this->name());
    co_return;
}

bool bot_integration_test::is_ready() const
{
    auto bots = this->get_test_bots();
    if (bots.size() < this->bot_count)
        return false;

    for (auto& bot : bots)
    {
        if (bot == nullptr)
            return false;

        if (bot->oid() == 0 || bot->inited() == false || bot->map() == 0xFFFF || bot->has_position() == false ||
            bot->has_internal() == false)
            return false;
    }

    return true;
}

void bot_integration_test::mark_bot_logged_in(game_bot& bot)
{
    if (bot.inited() == false)
        bot.inited(true);
}

void bot_integration_test::try_complete_transfer(game_bot& bot)
{
    this->assert_thread();

    const auto source_bot_id = bot.transfer_from_bot_id();
    if (source_bot_id == 0)
        return;

    if (bot.oid() == 0 || bot.inited() == false || bot.map() == 0xFFFF || bot.has_position() == false ||
        bot.has_internal() == false)
        return;

    this->controller.move_owner(source_bot_id, bot.id);

    auto reconnected_index = std::optional<uint32_t>{};
    auto it                = std::find_if(this->_test_bots.begin(), this->_test_bots.end(), [&bot](auto& b) {
        return b.get() == &bot;
    });

    for (uint32_t i = 0; i < this->_test_bots.size(); i++)
    {
        auto& b = this->_test_bots[i];
        if (&bot == b.get())
            continue;

        if (b->id == source_bot_id)
        {
            reconnected_index = i;
            break;
        }
    }

    fb::logger::debug(
        "bot transfer hook: test={} bot={} bot_id={} source_bot_id={} oid={} inited={} reconnected_index={}",
        this->name(),
        bot.name(),
        bot.id,
        source_bot_id,
        bot.oid(),
        bot.inited(),
        reconnected_index.has_value() ? std::to_string(reconnected_index.value()) : "none");

    if (reconnected_index.has_value() && it != this->_test_bots.end())
    {
        this->_test_bots[reconnected_index.value()] = std::move(*it);
        this->_test_bots.erase(it);

        if (this->controller.has_transfer_context(source_bot_id))
        {
            const auto invoked =
                this->controller.invoke_transfer_context(source_bot_id, bot.shared_from_this_as<game_bot>());
            if (invoked == false)
            {
                fb::logger::warn(
                    "bot transfer hook: test={} bot={} bot_id={} source_bot_id={} invoke_transfer_context failed",
                    this->name(),
                    bot.name(),
                    bot.id,
                    source_bot_id);
            }
        }

        bot.set_transfer_from_bot_id(0);
    }
    else
    {
        fb::logger::debug("bot transfer hook skipped: test={} bot={} bot_id={} source_bot_id={} (awaiting reconnect)",
                          this->name(),
                          bot.name(),
                          bot.id,
                          source_bot_id);
    }
}

void bot_integration_test::try_notify_ready()
{
    this->assert_thread();

    if (this->is_ready() == false)
        return;

    if (this->get_state() != test_state::idle)
        return;

    this->set_state(test_state::ready);
    this->notify_ready();
}

std::vector<std::shared_ptr<fb::bot::game_bot>> bot_integration_test::get_test_bots() const
{
    return this->_test_bots;
}

fb::bot::client_profile bot_integration_test::profile(uint32_t slot) const
{
    return fb::bot::client_profile::configured();
}

async::task<void> bot_integration_test::on_activated(game_bot_controller& controller)
{
    auto ip = controller.container.ipv4(fb::config<std::string_view>("ip"));
    auto endpoint =
        boost::asio::ip::tcp::endpoint(boost::asio::ip::address::from_string(ip), fb::config<uint16_t>("port"));

    fb::logger::debug("{} initializing and spawning {} bots (suite_slot={})",
                      this->name(),
                      this->bot_count,
                      this->_suite_slot);

    for (auto i = 0u; i < this->bot_count; i++)
    {
        auto gateway_bot = controller.container.gateway->create();
        gateway_bot->profile(this->profile(i));
        gateway_bot->slot(i);
        controller.own(gateway_bot->id, this);
        fb::logger::debug("{} spawning bot slot={} client={}", this->name(), i, gateway_bot->profile().to_string());
        gateway_bot->connect(endpoint);
    }

    fb::logger::debug("{} initialization completed - {} bots spawned", this->name(), this->bot_count);

    auto scenario_generator = this->on_generate_scenario();
    while (scenario_generator.next())
    {
        auto scenario = scenario_generator.value();
        this->_scenario_queue.push(scenario);
    }

    co_return;
}

async::task<void> bot_integration_test::on_initialize(game_bot_controller& controller)
{
    auto bots = this->get_test_bots();
    auto slot = this->_suite_slot;
    for (int i = 0; i < bots.size(); i++)
    {
        auto& bot   = bots[i];
        std::ignore = co_await bot->map_move("낙랑의방", 6, 6, slot, DEFAULT_TIMEOUT);
        std::ignore = co_await bot->request<game_resp::message>(
            *bot->make<game_reqs::chat>(false, "/자연회복 끄기"),
            [](auto& resp) -> bool {
                return resp.text == "자연회복을 껐습니다.";
            },
            DEFAULT_TIMEOUT);
        for (auto attempt = 0; attempt < 2; attempt++)
        {
            auto&& toggled = co_await bot->request<game_resp::message>(
                *bot->make<game_reqs::update_option>(fb::model::enum_value::OPTION::GROUP, false),
                [](auto& resp) -> bool {
                    return resp.text.find("그룹허가") != std::string::npos;
                },
                DEFAULT_TIMEOUT);
            if (toggled.text.find(": OFF") != std::string::npos)
                break;
        }
    }
}

async::task<bool> bot_integration_test::check_should_skip()
{
    co_return false;
}

async::task<bool> bot_integration_test::execute()
{
    if (this->get_state() == test_state::running || this->get_state() == test_state::completed)
        co_return false;

    this->set_state(test_state::running);

    if (co_await this->check_should_skip())
    {
        fb::logger::debug("{}: test skipped by should_skip", this->name());
        co_await this->on_finished();
        this->set_state(test_state::completed);
        co_return true;
    }

    auto failed         = false;
    auto scenario_index = 0;
    fb::logger::debug("{}: Starting test execution", this->name());
    co_await this->on_initialize(this->controller);
    while (this->_scenario_queue.empty() == false)
    {
        auto scenario = this->_scenario_queue.front();
        this->_scenario_queue.pop();
        try
        {
            co_await this->on_scenario_started(scenario_index);
            if (co_await scenario() == false)
                failed = true;
        }
        catch (const std::exception& e)
        {
            fb::logger::fatal("{}: Scenario {} failed: {}", this->name(), scenario_index, e.what());
            failed = true;
        }

        co_await this->on_scenario_finished(scenario_index);
        scenario_index++;
    }

    co_await this->on_finished();
    if (failed)
        this->set_state(test_state::failed);
    else
        this->set_state(test_state::completed);

    co_return !failed;
}

async::task<void> bot_integration_test::on_scenario_started(uint32_t scenario_index)
{
    co_return;
}

async::task<void> bot_integration_test::on_scenario_finished(uint32_t scenario_index)
{
    co_return;
}

async::task<void> bot_integration_test::on_parallel_scenario_started(uint32_t id)
{
    co_return;
}

async::task<void> bot_integration_test::on_parallel_scenario_finished(uint32_t id)
{
    co_return;
}

async::task<void> bot_integration_test::execute_parallel_scenario(std::shared_ptr<parallel_scenarios_context> context,
                                                                  uint32_t                                    index)
{
    auto& queue = context->queues[index];
    while (queue.empty() == false)
    {
        auto scenario = queue.front();
        queue.pop();

        try
        {
            co_await this->on_parallel_scenario_started(index);
            if (co_await scenario() == false)
                context->success = false;
        }
        catch (const std::exception& e)
        {
            context->success = false;
        }
        catch (...)
        {
            context->success = false;
        }

        co_await this->on_parallel_scenario_finished(index);
        context->processed++;
        if (context->processed == context->count)
            context->promise->set_value(context->success);
    }
}

async::task<bool>
bot_integration_test::parallel_scenarios(const std::vector<std::pair<uint32_t, scenario_t>>& scenarios)
{
    auto context       = std::make_shared<parallel_scenarios_context>();
    context->promise   = std::make_shared<async::task_completion_source<bool>>();
    context->processed = 0;
    context->success   = true;
    context->queues    = std::unordered_map<uint32_t, std::queue<scenario_t>>();

    for (auto& [index, scenario] : scenarios)
    {
        if (context->queues.contains(index) == false)
            context->queues.insert({index, std::queue<scenario_t>()});

        context->queues[index].push(scenario);
        context->count++;
    }

    for (auto& [index, queue] : context->queues)
    {
        async::awaitable_then(this->execute_parallel_scenario(context, index), [this](auto result) {
            try
            {
                result();
            }
            catch (const std::exception& e)
            {
                fb::logger::fatal("{}: Parallel scenario failed: {}", this->name(), e.what());
            }
            catch (...)
            {
                fb::logger::fatal("{}: Parallel scenario failed", this->name());
            }
        });
    }

    return context->promise->task();
}

async::task<void> bot_integration_test::on_hook_sequence(fb::bot::game_bot& bot, const game_resp::id& resp)
{
    if (bot.oid() == resp.oid)
        this->mark_bot_logged_in(bot);

    this->try_complete_transfer(bot);
    this->try_notify_ready();
    co_return;
}

async::task<void> bot_integration_test::on_hook_position(fb::bot::game_bot& bot, const game_resp::position& resp)
{
    this->mark_bot_logged_in(bot);
    this->try_complete_transfer(bot);
    this->try_notify_ready();
    co_return;
}

template <fb::protocol::CLIENT_VERSION V>
async::task<void> bot_integration_test::on_hook_show(fb::bot::game_bot& bot, const game_resp::show<V>& resp)
{
    if (bot.oid() == 0)
        bot.set_oid(resp.oid);

    this->mark_bot_logged_in(bot);
    this->try_complete_transfer(bot);
    this->try_notify_ready();
    co_return;
}

template <fb::protocol::CLIENT_VERSION V>
async::task<void> bot_integration_test::on_hook_map_config(fb::bot::game_bot& bot, const game_resp::map_config<V>& resp)
{
    this->try_complete_transfer(bot);
    this->try_notify_ready();
    co_return;
}

template <fb::protocol::CLIENT_VERSION V>
async::task<void> bot_integration_test::on_hook_update_internal(fb::bot::game_bot&                   bot,
                                                                const game_resp::update_internal<V>& resp)
{
    this->try_complete_transfer(bot);
    this->try_notify_ready();
    co_return;
}

template <fb::protocol::CLIENT_VERSION V>
async::task<void> bot_integration_test::on_hook_update_external(fb::bot::game_bot&                   bot,
                                                                const game_resp::update_external<V>& resp)
{
    if (bot.oid() == 0)
        bot.set_oid(resp.oid);

    if (bot.oid() == resp.oid)
        this->mark_bot_logged_in(bot);

    this->try_complete_transfer(bot);
    this->try_notify_ready();
    co_return;
}

fb::thread_switch_awaiter bot_integration_test::sleep(std::chrono::milliseconds duration)
{
    return this->controller.container.threads.current()->sleep(duration);
}

void bot_integration_test::assert_thread() const
{
    auto* seat = this->_suite_slot != 0 ? this->controller.seat_thread(this->_suite_slot) : nullptr;
    if (seat != nullptr && seat->id() == std::this_thread::get_id())
        return;

    fb::logger::fatal("thread mismatch: {} is mutated off its seat thread", this->name());
#if defined(DEBUG) || defined(_DEBUG)
    if (this->_suite_slot == 0)
        throw std::runtime_error(std::format("{}: suite_slot is not assigned", this->name()));
    else
        throw std::runtime_error(std::format("{}: test mutation on non-seat thread", this->name()));
#endif
}
