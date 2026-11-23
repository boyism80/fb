#include <fb/bot/container.h>
#include <fb/bot/game_bot.h>
#include <fb/bot/game_controller.h>
#include <fb/bot/gateway_bot.h>
#include <fb/bot/gateway_controller.h>
#include <fb/bot/login_bot.h>
#include <fb/bot/login_controller.h>

#include <chrono>
#include <cstdint>
#include <functional>
#include <memory>
#include <utility>

using namespace fb::bot;

constexpr auto TIMER_TERM = std::chrono::milliseconds{1};

bot_container::bot_container(boost::asio::io_context& context, uint32_t thread_count) :
    _context(context),
    fb::async_executor(context, "BOT", thread_count)
{
    // deletor no longer needed - RAII handles cleanup automatically

    for (int i = 0; i < this->threads.count(); i++)
    {
        auto thread = this->threads.at(i);
        thread->term(TIMER_TERM);
        auto builder = thread->new_builder<void>();
        builder.func = [](auto& thread) -> async::task<void> {
            thread.data(std::make_unique<bot_thread_params>());
            co_return;
        };

        builder.enqueue();
    }
}

void bot_container::set_gateway_bot_controller(std::shared_ptr<gateway_bot_controller> bot_controller)
{
    this->gateway = bot_controller;
}

void bot_container::set_login_bot_controller(std::shared_ptr<login_bot_controller> bot_controller)
{
    this->login = bot_controller;
}

void bot_container::set_game_bot_controller(std::shared_ptr<game_bot_controller> bot_controller)
{
    this->game = bot_controller;
}

void bot_container::initialize()
{
    this->_running = true;
    // Timer setup moved to individual bot_controllers
    if (this->gateway)
        this->gateway->initialize();

    if (this->login)
        this->login->initialize();

    if (this->game)
        this->game->initialize();
}

bot_container::~bot_container()
{ }

boost::asio::io_context& bot_container::context() const
{
    return this->_context;
}

async::task<void> bot_container::dispatch(uint32_t id, std::function<async::task<void>(fb::thread&)>&& fn)
{
    auto index   = id % this->threads.size();
    auto thread  = this->threads[index];
    auto builder = thread->new_builder<void>();
    builder.func = std::move(fn);
    co_await builder.dispatch();
}
