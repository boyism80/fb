#include <fb/bot/brain/brain.h>

#include <fb/bot/builtin/brain.h>
#include <fb/bot/builtin/integration_test.h>
#include <fb/bot/game_controller.h>
#include <fb/encoding.h>
#include <fb/bot/integration/lua_integration_model.h>
#include <fb/bot/integration/lua_integration_protocol.h>
#include <fb/logger.h>
#include <fb/thread.h>

#include <algorithm>
#include <cctype>
#include <cmath>
#include <chrono>
#include <limits>
#include <string>
#include <string_view>

using namespace fb::bot;

namespace game_reqs = fb::protocol::game::request;
namespace game_resp = fb::protocol::game::response;
using namespace std::chrono_literals;

constexpr auto RETRY_FLOOR     = 100ms;
constexpr auto STALL_FACTOR    = 2;
constexpr auto ALERT_MODULE    = "brain.policies.alert";
constexpr auto DECIDE_MODULE   = "brain.decide";
constexpr auto SKILLS_MODULE   = "brain.skills";
constexpr auto PLANNER_MODULE  = "brain.planner";
constexpr auto OBSERVE_TIMEOUT = 5s;

brain::brain(bool recording) :
    _recording(recording)
{ }

brain::~brain()
{
    if (this->_planner == nullptr)
        return;

    this->_planner->exit();
    this->_planner->join();
}

void brain::attach(game_bot& bot, const profile& profile)
{
    auto self    = this->shared_from_this_as<brain>();
    auto shared  = bot.shared_from_this_as<game_bot>();
    auto session = uint64_t{0};
    {
        auto lock     = std::lock_guard(this->_mutex);
        session       = ++this->_sessions;
        auto& found   = this->_minds[bot.id];
        found         = mind{};
        auto archived = this->_archive.find(bot.name());
        if (archived != this->_archive.end())
        {
            found.memory  = std::move(archived->second.memory);
            found.records = std::move(archived->second.records);
            found.paces   = std::move(archived->second.paces);
            found.died    = std::move(archived->second.died);
            this->_archive.erase(archived);
        }
        found.traits  = profile;
        found.session = session;
        for (auto& [key, value] : profile.memory)
        {
            found.memory.insert_or_assign(key, value);
        }
        if (bot.last_death().has_value())
            found.died = bot.last_death();
        found.random.seed(profile.seed != 0 ? profile.seed : bot.id);
    }
    this->close(bot);
    bot.attached(self);
    this->start(shared, session);
}

void brain::transfer(game_bot& from, game_bot& to)
{
    auto self    = this->shared_from_this_as<brain>();
    auto shared  = to.shared_from_this_as<game_bot>();
    auto session = uint64_t{0};
    {
        auto lock  = std::lock_guard(this->_mutex);
        auto found = this->_minds.find(from.id);
        if (found == this->_minds.end())
            return;

        auto moved    = std::move(found->second);
        session       = ++this->_sessions;
        moved.session = session;
        this->_minds.erase(found);
        this->_minds.insert_or_assign(to.id, std::move(moved));
    }
    this->close(to);
    if (from.attached().get() == this)
        from.attached(nullptr);
    to.attached(self);
    this->start(shared, session);
}

void brain::close(game_bot& bot)
{
    auto menu  = std::optional<integration::dialog_bot>{};
    auto ext   = std::optional<integration::dialog_ext_bot>{};
    auto seq   = bot.last_dialog(menu, ext);
    auto lock  = std::lock_guard(this->_mutex);
    auto found = this->_minds.find(bot.id);
    if (found != this->_minds.end())
        found->second.closed = seq;
}

bool brain::talking(const game_bot& bot) const
{
    auto menu  = std::optional<integration::dialog_bot>{};
    auto ext   = std::optional<integration::dialog_ext_bot>{};
    auto seq   = bot.last_dialog(menu, ext);
    auto lock  = std::lock_guard(this->_mutex);
    auto found = this->_minds.find(bot.id);
    return found != this->_minds.end() && seq != found->second.closed;
}

async::task<void> brain::stop(game_bot& bot)
{
    auto finished = std::shared_ptr<async::task_completion_source<bool>>{};
    {
        auto lock  = std::lock_guard(this->_mutex);
        auto found = this->_minds.find(bot.id);
        if (found != this->_minds.end())
        {
            auto loop = this->_loops.find(found->second.session);
            if (loop != this->_loops.end())
                finished = loop->second;
        }
    }
    this->detach(bot);
    if (finished == nullptr)
        co_return;

    bot.wake();
    std::ignore = co_await finished->task();
}

bool brain::active(uint32_t bot) const
{
    auto lock  = std::lock_guard(this->_mutex);
    auto found = this->_minds.find(bot);
    return found != this->_minds.end() && found->second.interrupted == false;
}

void brain::start(const std::shared_ptr<game_bot>& bot, uint64_t session)
{
    fb::logger::debug("brain: start bot_id={} session={}", bot->id, session);
    {
        auto lock = std::lock_guard(this->_mutex);
        this->_loops.insert_or_assign(session, std::make_shared<async::task_completion_source<bool>>());
    }
    auto self    = this->shared_from_this_as<brain>();
    auto target  = bot->executor().actors.address(bot);
    auto builder = bot->thread()->new_builder<void>();
    builder.func = [self, bot, session, target](auto&) -> async::task<void> {
        std::ignore = co_await target.enter([&](fb::bot::game_bot&) {
            return self->run(bot, session);
        });
    };
    builder.enqueue();
}

void brain::detach(game_bot& bot)
{
    {
        auto lock  = std::lock_guard(this->_mutex);
        auto found = this->_minds.find(bot.id);
        if (found != this->_minds.end())
        {
            this->_archive.insert_or_assign(bot.name(), std::move(found->second));
            this->_minds.erase(found);
        }
    }
    brain::vacate(bot.name());
    auto waiting = std::vector<std::shared_ptr<async::task_completion_source<bool>>>{};
    {
        auto lock = std::lock_guard(this->_plan_mutex);
        this->_plans.erase(bot.name());
        this->_requests.erase(bot.name());
        auto found = this->_awaiting.find(bot.name());
        if (found != this->_awaiting.end())
        {
            waiting = std::move(found->second);
            this->_awaiting.erase(found);
        }
    }

    for (auto& waiter : waiting)
    {
        auto failure = std::exception_ptr{};
        std::ignore  = waiter->try_set_value(false, failure);
    }

    if (bot.attached().get() == this)
        bot.attached(nullptr);
}

void brain::persona(uint32_t bot, const std::unordered_map<std::string, double>& values)
{
    auto lock  = std::lock_guard(this->_mutex);
    auto found = this->_minds.find(bot);
    if (found == this->_minds.end())
        return;

    for (auto& [key, value] : values)
    {
        found->second.traits.persona.insert_or_assign(key, value);
    }
}

void brain::release()
{
    auto lock = std::lock_guard(this->_mutex);
    this->_minds.clear();
}

brain::snapshot brain::observe(const game_bot& bot)
{
    auto result   = snapshot{};
    result.level  = bot.level();
    result.ghost  = bot.state() == fb::model::enum_value::STATE::GHOST;
    result.map    = bot.map();
    result.nation = bot.nation();
    if (fb::model::table::promotion->name2class(bot.class_name(), result.cls, result.promotion) == false)
    {
        result.cls       = fb::model::enum_value::CLASS::NONE;
        result.promotion = 0;
    }
    return result;
}

const char* brain::name(STATE value)
{
    switch (value)
    {
    case STATE::DEAD:
        return "DEAD";
    case STATE::PREPARE:
        return "PREPARE";
    case STATE::TRAVEL:
        return "TRAVEL";
    case STATE::HUNT:
        return "HUNT";
    case STATE::RETURN:
        return "RETURN";
    case STATE::PROGRESS:
        return "PROGRESS";
    }
    return "";
}

const char* brain::name(ROLE value)
{
    switch (value)
    {
    case ROLE::SOLO:
        return "SOLO";
    case ROLE::LEADER:
        return "LEADER";
    case ROLE::MEMBER:
        return "MEMBER";
    }
    return "";
}

const char* brain::name(MANEUVER value)
{
    switch (value)
    {
    case MANEUVER::SWING:
        return "SWING";
    case MANEUVER::CAST:
        return "CAST";
    case MANEUVER::USE:
        return "USE";
    }
    return "";
}

const char* brain::name(ACTION value)
{
    switch (value)
    {
    case ACTION::TASK:
        return "TASK";
    case ACTION::CONTINUE:
        return "CONTINUE";
    case ACTION::HOLD:
        return "HOLD";
    case ACTION::MOVE:
        return "MOVE";
    case ACTION::ATTACK:
        return "ATTACK";
    case ACTION::TALK:
        return "TALK";
    case ACTION::READ:
        return "READ";
    case ACTION::USE:
        return "USE";
    case ACTION::PICK:
        return "PICK";
    case ACTION::EQUIP:
        return "EQUIP";
    case ACTION::WAIT:
        return "WAIT";
    case ACTION::FORGET:
        return "FORGET";
    case ACTION::CAST:
        return "CAST";
    case ACTION::SAY:
        return "SAY";
    case ACTION::INVITE:
        return "INVITE";
    case ACTION::LEAVE:
        return "LEAVE";
    }
    return "";
}

void brain::bind(lua_State* L)
{
    lua_newtable(L);
    for (auto value : {ACTION::TASK,
                       ACTION::CONTINUE,
                       ACTION::HOLD,
                       ACTION::MOVE,
                       ACTION::ATTACK,
                       ACTION::TALK,
                       ACTION::READ,
                       ACTION::USE,
                       ACTION::PICK,
                       ACTION::EQUIP,
                       ACTION::WAIT,
                       ACTION::FORGET,
                       ACTION::CAST,
                       ACTION::SAY,
                       ACTION::INVITE,
                       ACTION::LEAVE})
    {
        lua_pushinteger(L, static_cast<lua_Integer>(value));
        lua_setfield(L, -2, brain::name(value));
    }
    lua_setglobal(L, "ACTION");

    lua_newtable(L);
    for (auto value : {MANEUVER::SWING, MANEUVER::CAST, MANEUVER::USE})
    {
        lua_pushinteger(L, static_cast<lua_Integer>(value));
        lua_setfield(L, -2, brain::name(value));
    }
    lua_setglobal(L, "MANEUVER");

    lua_pushcfunction(L, builtin::brain::builtin_tree);
    lua_setglobal(L, "run_tree");
}

fb::lua::root& brain::scripts(game_bot& bot)
{
    auto thread = bot.thread();
    auto lock   = std::lock_guard(this->_mutex);
    auto found  = this->_scripts.find(thread);
    if (found != this->_scripts.end())
        return *found->second;

    auto created = std::make_unique<fb::lua::root>(bot.controller.container, *thread);
    brain::prepare(*created);
    return *this->_scripts.insert_or_assign(thread, std::move(created)).first->second;
}

void brain::prepare(fb::lua::root& lua)
{
    lua.build<fb::lua::luable>();
    lua.build<game_bot, fb::lua::luable>();
    lua.build<brain, fb::lua::luable>();
    integration::lua_protocol::register_metatables(static_cast<lua_State*>(lua));
    integration::lua_protocol::register_modules(lua);
    integration::register_model_globals(lua);
    brain::bind(static_cast<lua_State*>(lua));
    lua.build("log", builtin::integration_test::builtin_log);
    lua.build("clock", builtin::brain::builtin_clock);
    lua.package_path("../../scripts/?.lua");
    lua.package_path("../../scripts/?/init.lua");
    lua.package_path("scripts/?.lua");
    lua.package_path("scripts/?/init.lua");
}

std::string brain::module(std::string_view task)
{
    auto result = std::string{"brain.tasks."};
    std::transform(task.begin(), task.end(), std::back_inserter(result), [](unsigned char c) {
        return static_cast<char>(std::tolower(c));
    });
    return result;
}

std::optional<brain::STATE> brain::parse(std::string_view value)
{
    for (auto candidate : {STATE::DEAD, STATE::PREPARE, STATE::TRAVEL, STATE::HUNT, STATE::RETURN, STATE::PROGRESS})
    {
        if (value == brain::name(candidate))
            return candidate;
    }
    return std::nullopt;
}

std::optional<game_bot::sight::entry> brain::npc(const game_bot& bot, std::string_view name)
{
    auto model = fb::model::table::npc->name2npc(name);
    if (model == nullptr)
        return std::nullopt;

    auto spawns = fb::model::table::npc_spawn->find(bot.map());
    if (spawns == nullptr)
        return std::nullopt;

    for (auto& spawn : *spawns)
    {
        if (spawn.npc != model->id)
            continue;

        for (auto& [_, entry] : bot.sight.entries())
        {
            if (entry.position == spawn.position)
                return entry;
        }
    }
    return std::nullopt;
}

double brain::seconds(time_point value)
{
    return std::chrono::duration<double>(value.time_since_epoch()).count();
}

async::task<void> brain::run(std::shared_ptr<game_bot> bot, uint64_t session)
{
    [[maybe_unused]] auto self     = this->shared_from_this_as<brain>();
    auto                  informed = false;
    auto                  counted  = std::optional<clock::time_point>{};
    while (bot->aborted() == false)
    {
        co_await bot->yield();
        if (bot->inited() == false || bot->map() == 0xFFFF)
        {
            informed    = false;
            std::ignore = co_await bot->changed();
            continue;
        }

        if (informed == false || (bot->level() > 0 && bot->class_name().empty()))
        {
            auto asks = informed ? 1 : 2;
            for (auto ask = 0; ask < asks; ask++)
            {
                try
                {
                    std::ignore = co_await bot->request_by_opcode(
                        game_resp::internal_info<fb::protocol::CLIENT_VERSION::v550>::opcode,
                        bot->make<game_reqs::self_info>().get(),
                        [](const fb::protocol::header&) {
                            return true;
                        },
                        OBSERVE_TIMEOUT);
                }
                catch (const std::exception&)
                { }
            }

            informed = true;
        }

        co_await this->enter(bot);
        {
            auto lock  = std::lock_guard(this->_mutex);
            auto found = this->_minds.find(bot->id);
            if (found != this->_minds.end())
                found->second.missed.clear();
        }
        auto next = std::optional<decision>{};
        if (bot->level() > 0 && bot->class_name().empty() == false)
        {
            auto thinking = clock::now();
            auto casted   = std::optional<clock::time_point>{};
            {
                auto lock  = std::lock_guard(this->_mutex);
                auto found = this->_minds.find(bot->id);
                if (found != this->_minds.end())
                    casted = found->second.casted;
            }

            if (casted.has_value() && casted != counted)
            {
                this->measure(bot->id,
                              "turn",
                              std::chrono::duration_cast<std::chrono::milliseconds>(thinking - casted.value()));
                counted = casted;
            }

            next = co_await this->think(bot);
        }

        if (this->update(bot->id, session, next) == false)
            break;

        auto progressed = false;
        if (next.has_value() && next->task.empty() == false && next->kind != ACTION::CONTINUE &&
            next->kind != ACTION::HOLD && this->halted(bot->id, next.value()) == false)
        {
            auto missed = std::vector<std::pair<std::string, uint32_t>>{};
            {
                auto lock  = std::lock_guard(this->_mutex);
                auto found = this->_minds.find(bot->id);
                if (found != this->_minds.end())
                {
                    found->second.performing = next->task;
                    found->second.acting     = next->kind;
                    missed                   = std::exchange(found->second.missed, {});
                }
            }

            bot->interruptible(true);
            for (auto& [kind, oid] : missed)
            {
                this->notice(*bot, kind, oid);
            }
            auto started = clock::now();
            auto result  = co_await this->perform(bot, next.value());
            bot->interruptible(false);
            auto interrupted = false;
            {
                auto lock  = std::lock_guard(this->_mutex);
                auto found = this->_minds.find(bot->id);
                if (found != this->_minds.end())
                {
                    interrupted               = found->second.interrupted;
                    found->second.interrupted = false;
                    found->second.performing.clear();
                    found->second.acting = ACTION::TASK;
                }
            }

            progressed = interrupted || result.succeeded;
            if (interrupted == false)
            {
                this->tally(bot->id, result.succeeded);
                this->settle(*bot,
                             next->task,
                             result,
                             std::chrono::duration_cast<std::chrono::milliseconds>(clock::now() - started));
            }
        }

        if (progressed == false)
        {
            auto lock  = std::lock_guard(this->_mutex);
            auto found = this->_minds.find(bot->id);
            if (found != this->_minds.end())
                counted = found->second.casted;
        }

        if (progressed == false && next.has_value() && next->awaits.empty() == false)
            std::ignore = co_await this->await_change(bot, next->awaits);
        else if (progressed == false)
            std::ignore = co_await bot->changed(next.has_value() ? next->revisit : std::chrono::milliseconds{0});
    }

    auto finished = std::shared_ptr<async::task_completion_source<bool>>{};
    {
        auto lock  = std::lock_guard(this->_mutex);
        auto found = this->_loops.find(session);
        if (found != this->_loops.end())
        {
            finished = found->second;
            this->_loops.erase(found);
        }
    }
    if (finished != nullptr)
    {
        auto builder = bot->thread()->new_builder<void>();
        builder.func = [finished](auto&) -> async::task<void> {
            auto failure = std::exception_ptr{};
            std::ignore  = finished->try_set_value(true, failure);
            co_return;
        };
        builder.enqueue();
    }
}

async::task<bool> brain::synced(std::shared_ptr<game_bot> bot)
{
    try
    {
        std::ignore = co_await bot->request_by_opcode(
            game_resp::internal_info<fb::protocol::CLIENT_VERSION::v550>::opcode,
            bot->make<game_reqs::self_info>().get(),
            [](const fb::protocol::header&) {
                return true;
            },
            OBSERVE_TIMEOUT);
        co_return true;
    }
    catch (const std::exception&)
    {
        co_return false;
    }
}

async::task<void> brain::enter(std::shared_ptr<game_bot> bot)
{
    auto pending = true;
    while (pending)
    {
        auto map = bot->map();
        {
            auto lock  = std::lock_guard(this->_mutex);
            auto found = this->_minds.find(bot->id);
            pending    = found != this->_minds.end() && found->second.entered != map;
        }

        if (pending)
        {
            std::ignore = co_await this->synced(bot);
            auto lock   = std::lock_guard(this->_mutex);
            auto found  = this->_minds.find(bot->id);
            if (found != this->_minds.end() && bot->map() == map)
                found->second.entered = map;
        }
    }
}

void brain::die(const game_bot& bot)
{
    auto lock  = std::lock_guard(this->_mutex);
    auto found = this->_minds.find(bot.id);
    if (found != this->_minds.end())
        found->second.died = bot.last_death();
}

std::optional<std::string> brain::pick(uint32_t bot, const std::vector<std::pair<std::string, double>>& weights)
{
    auto values = std::vector<double>{};
    for (auto& [_, weight] : weights)
    {
        values.push_back(std::max(0.0, weight));
    }
    if (std::none_of(values.begin(), values.end(), [](auto value) {
            return value > 0.0;
        }))
        return std::nullopt;

    auto lock  = std::lock_guard(this->_mutex);
    auto found = this->_minds.find(bot);
    if (found == this->_minds.end())
        return std::nullopt;

    auto index = std::discrete_distribution<size_t>(values.begin(), values.end())(found->second.random);
    return weights.at(index).first;
}

void brain::reserve(const std::string& name, const std::string& value)
{
    auto lock = std::lock_guard(_ledger_mutex);
    _ledger.insert_or_assign(name, value);
}

void brain::release(const std::string& name)
{
    auto lock = std::lock_guard(_ledger_mutex);
    _ledger.erase(name);
}

void brain::evict(const std::string& name)
{
    auto previous = _occupancy.find(name);
    if (previous == _occupancy.end())
        return;

    auto occupants = _occupants.find(previous->second.first);
    if (occupants != _occupants.end())
    {
        occupants->second.erase(name);
        if (occupants->second.empty())
            _occupants.erase(occupants);
    }
    _occupancy.erase(previous);
}

void brain::occupy(const std::string& name, uint16_t map, double rate)
{
    auto lock = std::lock_guard(_ledger_mutex);
    brain::evict(name);
    _occupancy.insert_or_assign(name, std::pair{map, rate});
    _occupants[map].insert_or_assign(name, rate);
}

void brain::vacate(const std::string& name)
{
    auto lock = std::lock_guard(_ledger_mutex);
    brain::evict(name);
    _roster.erase(name);
    _directions.erase(name);
    _presences.erase(name);
}

void brain::post(const std::string& name, uint16_t map, fb::lua::value profile)
{
    auto lock = std::lock_guard(_ledger_mutex);
    _roster.insert_or_assign(name, listing{map, std::move(profile)});
}

void brain::direct(const std::string& name, std::optional<direction> moves, bool told)
{
    auto message = Json::Value{};
    {
        auto lock = std::lock_guard(_ledger_mutex);
        if (moves.has_value())
        {
            auto found   = _directions.find(name);
            auto earlier = found != _directions.end() && found->second.id != moves->id &&
                           (found->second.made < moves->made ||
                            (found->second.made == moves->made && found->second.id < moves->id));
            if (earlier)
                return;

            _directions.insert_or_assign(name, moves.value());
        }
        else
        {
            _directions.erase(name);
        }

        if (told || _publish == nullptr)
            return;

        message["type"] = "traffic";
        message["kind"] = "direct";
        message["name"] = UTF8(name, PLATFORM::WINDOWS);
        if (moves.has_value())
        {
            auto& plan      = message["plan"];
            plan["id"]      = UTF8(moves->id, PLATFORM::WINDOWS);
            plan["map"]     = moves->map;
            plan["done"]    = moves->done;
            plan["made"]    = static_cast<Json::UInt64>(moves->made);
            plan["members"] = Json::arrayValue;
            plan["steps"]   = Json::arrayValue;
            for (auto& member : moves->members)
            {
                plan["members"].append(UTF8(member, PLATFORM::WINDOWS));
            }
            for (auto& step : moves->steps)
            {
                auto at = Json::Value{};
                at["x"] = step.x;
                at["y"] = step.y;
                plan["steps"].append(at);
            }
        }
    }
    _publish(message);
}

std::optional<brain::direction> brain::directed(const std::string& name)
{
    auto lock  = std::lock_guard(_ledger_mutex);
    auto found = _directions.find(name);
    if (found == _directions.end())
        return std::nullopt;

    return found->second;
}

void brain::present(const std::string& name, std::optional<presence> at, bool told)
{
    auto message = Json::Value{};
    {
        auto lock  = std::lock_guard(_ledger_mutex);
        auto found = _presences.find(name);
        auto same  = at.has_value() ? found != _presences.end() && found->second.map == at->map &&
                                         found->second.at == at->at && found->second.going == at->going
                                    : found == _presences.end();
        if (same)
            return;

        if (at.has_value())
            _presences.insert_or_assign(name, at.value());
        else
            _presences.erase(name);

        if (told || _publish == nullptr)
            return;

        message["type"] = "traffic";
        message["kind"] = "presence";
        message["name"] = UTF8(name, PLATFORM::WINDOWS);
        if (at.has_value())
        {
            message["map"] = at->map;
            message["x"]   = at->at.x;
            message["y"]   = at->at.y;
            if (at->going.has_value())
            {
                message["gx"] = at->going->x;
                message["gy"] = at->going->y;
            }
        }
    }
    _publish(message);
}

std::vector<std::pair<std::string, brain::presence>> brain::presences(const std::string& except)
{
    auto lock   = std::lock_guard(_ledger_mutex);
    auto result = std::vector<std::pair<std::string, presence>>{};
    for (auto& [name, entry] : _presences)
    {
        if (name != except)
            result.emplace_back(name, entry);
    }
    return result;
}

void brain::publish(std::function<void(const Json::Value&)> send)
{
    auto lock = std::lock_guard(_ledger_mutex);
    _publish  = std::move(send);
}

void brain::hear(const Json::Value& message)
{
    auto name = CP949(message["name"].asString(), PLATFORM::WINDOWS);
    if (message["kind"].asString() == "direct")
    {
        if (message.isMember("plan") == false)
        {
            brain::direct(name, std::nullopt, true);
            return;
        }

        auto& plan  = message["plan"];
        auto  moves = direction{};
        moves.id    = CP949(plan["id"].asString(), PLATFORM::WINDOWS);
        moves.map   = static_cast<uint16_t>(plan["map"].asUInt());
        moves.done  = plan["done"].asUInt();
        moves.made  = plan["made"].asUInt64();
        for (auto& member : plan["members"])
        {
            moves.members.push_back(CP949(member.asString(), PLATFORM::WINDOWS));
        }
        for (auto& step : plan["steps"])
        {
            moves.steps.emplace_back(static_cast<uint16_t>(step["x"].asUInt()),
                                     static_cast<uint16_t>(step["y"].asUInt()));
        }
        brain::direct(name, std::move(moves), true);
    }
    else if (message["kind"].asString() == "presence")
    {
        if (message.isMember("map") == false)
        {
            brain::present(name, std::nullopt, true);
            return;
        }

        auto at = presence{
            static_cast<uint16_t>(message["map"].asUInt()),
            atlas::position(static_cast<uint16_t>(message["x"].asUInt()), static_cast<uint16_t>(message["y"].asUInt())),
            std::nullopt};
        if (message.isMember("gx"))
            at.going = atlas::position(static_cast<uint16_t>(message["gx"].asUInt()),
                                       static_cast<uint16_t>(message["gy"].asUInt()));
        brain::present(name, at, true);
    }
}

std::vector<std::pair<std::string, brain::listing>> brain::roster(const std::string& except)
{
    auto lock   = std::lock_guard(_ledger_mutex);
    auto result = std::vector<std::pair<std::string, listing>>{};
    for (auto& [name, entry] : _roster)
    {
        if (name != except)
            result.emplace_back(name, entry);
    }
    return result;
}

double brain::demand(uint16_t map, const std::unordered_set<std::string>& except)
{
    auto lock  = std::lock_guard(_ledger_mutex);
    auto total = 0.0;
    auto found = _occupants.find(map);
    if (found != _occupants.end())
    {
        for (auto& [name, rate] : found->second)
        {
            if (except.contains(name) == false)
                total += rate;
        }
    }

    for (auto& [source, maps] : _foreign_occupants)
    {
        auto foreign = maps.find(map);
        if (foreign != maps.end())
            total += foreign->second;
    }
    return total;
}

std::unordered_map<uint16_t, double> brain::demands(const std::unordered_set<std::string>& except)
{
    auto lock   = std::lock_guard(_ledger_mutex);
    auto result = std::unordered_map<uint16_t, double>{};
    for (auto& [map, occupants] : _occupants)
    {
        auto total = 0.0;
        for (auto& [name, rate] : occupants)
        {
            if (except.contains(name) == false)
                total += rate;
        }

        result.insert({map, total});
    }

    for (auto& [source, maps] : _foreign_occupants)
    {
        for (auto& [map, rate] : maps)
        {
            result[map] += rate;
        }
    }

    return result;
}

std::unordered_map<uint16_t, double> brain::occupied()
{
    auto lock   = std::lock_guard(_ledger_mutex);
    auto result = std::unordered_map<uint16_t, double>{};
    for (auto& [map, occupants] : _occupants)
    {
        for (auto& [name, rate] : occupants)
        {
            result[map] += rate;
        }
    }
    return result;
}

void brain::occupied_elsewhere(uint32_t source, std::unordered_map<uint16_t, double> maps)
{
    auto lock = std::lock_guard(_ledger_mutex);
    if (maps.empty())
        _foreign_occupants.erase(source);
    else
        _foreign_occupants.insert_or_assign(source, std::move(maps));
}

std::unordered_map<std::string, uint32_t> brain::reservations(const std::string& except)
{
    auto lock   = std::lock_guard(_ledger_mutex);
    auto result = std::unordered_map<std::string, uint32_t>{};
    for (auto& [name, value] : _ledger)
    {
        if (name != except)
            result[value]++;
    }
    return result;
}

void brain::jumping(uint32_t bot, const std::string& means)
{
    auto lock  = std::lock_guard(this->_mutex);
    auto found = this->_minds.find(bot);
    if (found != this->_minds.end())
        found->second.jumped = means;
}

void brain::watch(uint32_t bot, const concern& value)
{
    auto lock  = std::lock_guard(this->_mutex);
    auto found = this->_minds.find(bot);
    if (found != this->_minds.end())
        found->second.concern = value;
}

void brain::notice(game_bot& bot, std::string_view kind, uint32_t oid)
{
    auto attack = std::string{};
    if (kind == "sight")
    {
        auto entry = bot.sight.entries().find(oid);
        auto mob   = entry != bot.sight.entries().end()
                         ? atlas::get().mob(bot.map(), entry->second.look, entry->second.color)
                         : std::nullopt;
        auto model = mob.has_value() ? fb::model::table::mob->find(mob.value()) : nullptr;
        if (model == nullptr)
            return;
        attack = fb::model::enum_value::enum_tostring(model->attack_type);
    }

    auto task = std::string{};
    {
        auto lock  = std::lock_guard(this->_mutex);
        auto found = this->_minds.find(bot.id);
        if (found == this->_minds.end() || found->second.interrupted)
            return;

        auto& mind = found->second;
        if (kind == "hurt")
        {
            auto entry = bot.sight.entries().find(oid);
            if (entry == bot.sight.entries().end())
                return;

            auto floor = mind.concern.crew.find(entry->second.name);
            if (floor == mind.concern.crew.end() || entry->second.percent > floor->second)
                return;
        }

        if (mind.performing.empty() || mind.alarming)
        {
            auto event = std::pair{std::string(kind), oid};
            if (std::ranges::find(mind.missed, event) == mind.missed.end())
                mind.missed.push_back(std::move(event));
            return;
        }

        if (kind == "hit" && bot.hp() > mind.concern.hp)
            return;

        if (kind == "dialog" && mind.acting != ACTION::MOVE && mind.acting != ACTION::ATTACK &&
            mind.acting != ACTION::PICK && mind.acting != ACTION::CAST && mind.acting != ACTION::WAIT)
            return;

        if (kind == "sight")
        {
            std::erase_if(mind.noticed, [&bot](uint32_t seen) {
                return bot.sight.entries().contains(seen) == false;
            });
            if (mind.concern.attacks.contains(attack) == false || mind.noticed.insert(oid).second == false)
                return;
        }

        mind.alarming = true;
        task          = mind.performing;
    }

    async::awaitable_then(this->alarm(bot.shared_from_this_as<game_bot>(), task, std::string(kind)), [](auto result) {
        try
        {
            result();
        }
        catch (const std::exception& e)
        {
            fb::logger::fatal("brain: alarm failed: {}", e.what());
        }
    });
}

async::task<void> brain::alarm(std::shared_ptr<game_bot> bot, std::string task, std::string kind)
{
    co_await this->enter(bot);
    auto  reason = std::string{};
    auto* raw    = this->scripts(*bot).pop();
    if (raw != nullptr)
    {
        auto ctx = fb::lua::context::guard{raw};
        auto L   = static_cast<lua_State*>(*ctx);
        lua_getglobal(L, "require");
        lua_pushstring(L, ALERT_MODULE);
        if (lua_pcall(L, 1, 1, 0) == LUA_OK)
        {
            lua_getfield(L, -1, "reason");
            ctx->pushobject(this->shared_from_this_as<brain>());
            ctx->pushobject(bot);
            lua_pushstring(L, task.c_str());
            lua_pushstring(L, kind.c_str());
            try
            {
                auto base = lua_gettop(L) - 5;
                if (co_await ctx->call(4) && lua_gettop(L) > base && lua_isstring(L, base + 1))
                    reason = lua_tostring(L, base + 1);
            }
            catch (const std::exception& e)
            {
                fb::logger::fatal("brain: bot={} alert failed: {}", bot->name(), e.what());
            }
        }
        else
        {
            fb::logger::fatal("brain: bot={} cannot load {}: {}", bot->name(), ALERT_MODULE, lua_tostring(L, -1));
        }
    }

    auto interrupt = false;
    auto missed    = std::vector<std::pair<std::string, uint32_t>>{};
    {
        auto lock  = std::lock_guard(this->_mutex);
        auto found = this->_minds.find(bot->id);
        if (found != this->_minds.end())
        {
            found->second.alarming = false;
            interrupt              = reason.empty() == false && found->second.performing == task;
            if (interrupt)
                found->second.interrupted = true;
            else if (found->second.performing.empty() == false)
                missed = std::exchange(found->second.missed, {});
        }
    }

    if (interrupt)
    {
        fb::logger::debug("brain: bot_id={} interrupt {} by {} ({})", bot->id, task, reason, kind);
        bot->interrupt_hooks();
    }
    for (auto& [event, oid] : missed)
    {
        this->notice(*bot, event, oid);
    }
}

void brain::plan(game_bot& bot, const std::string& key, fb::lua::value request)
{
    auto name  = bot.name();
    auto start = false;
    {
        auto lock    = std::lock_guard(this->_plan_mutex);
        auto planned = this->_plans.find(name);
        auto pending = this->_requests.find(name);
        if ((planned != this->_plans.end() && planned->second.key == key) ||
            (pending != this->_requests.end() && pending->second.key == key))
            return;

        if (pending == this->_requests.end())
            this->_queued.push_back(name);

        this->_requests.insert_or_assign(name, planning{key, std::move(request)});
        start           = this->_planning == false;
        this->_planning = true;
        if (this->_planner == nullptr)
            this->_planner = std::make_unique<fb::thread>(std::numeric_limits<uint8_t>::max());
    }

    if (start)
    {
        auto& executor = bot.controller.container;
        auto  builder  = this->_planner->new_builder<void>();
        builder.func   = [this, &executor](auto&) -> async::task<void> {
            co_await this->plan_queued(executor);
        };
        builder.enqueue();
    }
}

async::task<void> brain::plan_queued(fb::async_executor& executor)
{
    if (this->_planner_lua == nullptr)
    {
        this->_planner_lua = std::make_unique<fb::lua::root>(executor, *this->_planner);
        brain::prepare(*this->_planner_lua);
    }

    while (true)
    {
        auto name = std::string{};
        auto job  = std::optional<planning>{};
        {
            auto lock = std::lock_guard(this->_plan_mutex);
            if (this->_queued.empty())
            {
                this->_planning = false;
                co_return;
            }

            name = std::move(this->_queued.front());
            this->_queued.pop_front();
            auto found = this->_requests.find(name);
            if (found != this->_requests.end())
            {
                job = std::move(found->second);
                this->_requests.erase(found);
                this->_computing = name;
            }
        }

        if (job.has_value() == false)
            continue;

        auto result  = std::optional<fb::lua::value>{};
        auto started = clock::now();
        auto raw     = this->_planner_lua->pop();
        if (raw != nullptr)
        {
            auto ctx = fb::lua::context::guard{raw};
            auto L   = static_cast<lua_State*>(*ctx);
            lua_getglobal(L, "require");
            lua_pushstring(L, PLANNER_MODULE);
            if (lua_pcall(L, 1, 1, 0) == LUA_OK)
            {
                lua_getfield(L, -1, "run");
                ctx->pushuserdata(*this, true);
                job->request.push(*ctx);
                try
                {
                    auto base = lua_gettop(L) - 3;
                    if (co_await ctx->call(2) && lua_gettop(L) > base && lua_istable(L, base + 1))
                        result = fb::lua::value::copy_data(L, base + 1);
                }
                catch (const std::exception& e)
                {
                    fb::logger::fatal("brain: plan for {} failed: {}", name, e.what());
                }
            }
            else
            {
                fb::logger::fatal("brain: cannot load {}: {}", PLANNER_MODULE, lua_tostring(L, -1));
            }
        }

        auto waiting = std::vector<std::shared_ptr<async::task_completion_source<bool>>>{};
        auto queued  = size_t{0};
        {
            auto lock = std::lock_guard(this->_plan_mutex);
            this->_computing.clear();
            if (result.has_value())
                this->_plans.insert_or_assign(name, planned{job->key, ++this->_versions, std::move(result.value())});

            auto found = this->_awaiting.find(name);
            if (found != this->_awaiting.end())
            {
                waiting = std::move(found->second);
                this->_awaiting.erase(found);
            }
            queued = this->_queued.size();
        }

        fb::logger::debug("brain: planned bot={} took={}ms queued={} made={}",
                          name,
                          std::chrono::duration_cast<std::chrono::milliseconds>(clock::now() - started).count(),
                          queued,
                          result.has_value());

        for (auto& waiter : waiting)
        {
            auto failure = std::exception_ptr{};
            std::ignore  = waiter->try_set_value(result.has_value(), failure);
        }
    }
}

std::optional<brain::planned> brain::plan_of(const std::string& name, uint64_t known) const
{
    auto lock  = std::lock_guard(this->_plan_mutex);
    auto found = this->_plans.find(name);
    if (found == this->_plans.end())
        return std::nullopt;

    if (found->second.version == known)
        return planned{found->second.key, found->second.version, fb::lua::value{}};
    else
        return found->second;
}

async::task<bool> brain::await_plan(std::shared_ptr<game_bot> bot, std::string key)
{
    auto name    = bot->name();
    auto ready   = false;
    auto waiting = true;
    while (waiting)
    {
        auto waiter = std::make_shared<async::task_completion_source<bool>>();
        auto coming = false;
        {
            auto lock  = std::lock_guard(this->_plan_mutex);
            auto found = this->_plans.find(name);
            ready      = found != this->_plans.end() && found->second.key == key;
            coming     = this->_requests.contains(name) || this->_computing == name;
            if (ready == false && coming)
                this->_awaiting[name].push_back(waiter);
        }

        if (ready || coming == false)
        {
            waiting = false;
        }
        else
        {
            waiting = co_await waiter->task();
        }
    }
    co_return ready;
}

async::task<bool> brain::await_change(std::shared_ptr<game_bot> bot, std::string key)
{
    auto name   = bot->name();
    auto change = std::make_shared<async::task_completion_source<bool>>();
    auto ready  = false;
    {
        auto lock  = std::lock_guard(this->_plan_mutex);
        auto found = this->_plans.find(name);
        ready      = found != this->_plans.end() && found->second.key == key;
        if (ready == false && (this->_requests.contains(name) || this->_computing == name))
            this->_awaiting[name].push_back(change);
    }

    if (ready)
        co_return true;

    co_return co_await bot->changed(change);
}

void brain::tally(uint32_t bot, bool succeeded)
{
    auto lock  = std::lock_guard(this->_mutex);
    auto found = this->_minds.find(bot);
    if (found == this->_minds.end())
        return;

    found->second.failures = succeeded ? 0 : found->second.failures + 1;
}

void brain::measure(uint32_t bot, const std::string& action, std::chrono::milliseconds elapsed)
{
    auto lock  = std::lock_guard(this->_mutex);
    auto found = this->_minds.find(bot);
    if (found == this->_minds.end())
        return;

    auto& pace = found->second.paces[action];
    pace.count++;
    pace.total += elapsed;
}

void brain::bury(game_bot& bot, const std::string& task)
{
    bot.forget_death();
    auto lock  = std::lock_guard(this->_mutex);
    auto found = this->_minds.find(bot.id);
    if (found == this->_minds.end())
        return;

    found->second.died.reset();
    found->second.records.erase(task);
}

void brain::remember(uint32_t bot, const std::string& key, const std::optional<fb::lua::value>& value)
{
    auto lock  = std::lock_guard(this->_mutex);
    auto found = this->_minds.find(bot);
    if (found == this->_minds.end())
        return;

    if (value.has_value())
        found->second.memory.insert_or_assign(key, value.value());
    else
        found->second.memory.erase(key);
}

std::optional<fb::lua::value> brain::recall(uint32_t bot, const std::string& key) const
{
    auto lock  = std::lock_guard(this->_mutex);
    auto found = this->_minds.find(bot);
    if (found == this->_minds.end())
        return std::nullopt;

    auto entry = found->second.memory.find(key);
    if (entry == found->second.memory.end())
        return std::nullopt;
    return entry->second;
}

async::task<std::optional<brain::decision>> brain::think(std::shared_ptr<game_bot> bot)
{
    auto* raw = this->scripts(*bot).pop();
    if (raw == nullptr)
        co_return std::nullopt;

    auto ctx = fb::lua::context::guard{raw};
    auto L   = static_cast<lua_State*>(*ctx);
    lua_getglobal(L, "require");
    lua_pushstring(L, DECIDE_MODULE);
    if (lua_pcall(L, 1, 1, 0) != LUA_OK)
    {
        fb::logger::fatal("brain: bot={} cannot load {}: {}", bot->name(), DECIDE_MODULE, lua_tostring(L, -1));
        this->tally(bot->id, false);
        co_return std::nullopt;
    }

    lua_getfield(L, -1, "decide");
    ctx->pushobject(this->shared_from_this_as<brain>());
    ctx->pushobject(bot);

    auto result  = std::optional<decision>{};
    auto started = clock::now();
    try
    {
        auto base = lua_gettop(L) - 3;
        if (co_await ctx->call(2) && lua_gettop(L) > base && lua_istable(L, base + 1))
        {
            lua_pushvalue(L, base + 1);
            auto next = decision{};
            lua_getfield(L, -1, "state");
            auto state = brain::parse(ctx->tostring(-1));
            lua_pop(L, 1);

            lua_getfield(L, -1, "task");
            next.task = ctx->tostring(-1);
            lua_pop(L, 1);

            lua_getfield(L, -1, "step");
            next.step = static_cast<uint8_t>(lua_tointeger(L, -1));
            lua_pop(L, 1);

            lua_getfield(L, -1, "reason");
            next.reason = ctx->tostring(-1);
            lua_pop(L, 1);

            lua_getfield(L, -1, "kind");
            next.kind = static_cast<ACTION>(lua_tointeger(L, -1));
            lua_pop(L, 1);

            lua_getfield(L, -1, "revisit");
            next.revisit = std::chrono::milliseconds(static_cast<int64_t>(std::ceil(lua_tonumber(L, -1))));
            lua_pop(L, 1);

            lua_getfield(L, -1, "awaits");
            next.awaits = lua_type(L, -1) == LUA_TSTRING ? std::string(lua_tostring(L, -1)) : std::string{};
            lua_pop(L, 1);
            next.action = fb::lua::value::copy_data(L, -1);

            if (state.has_value())
            {
                next.state = state.value();
                result     = next;
            }
            else
            {
                fb::logger::fatal("brain: bot={} decide returned an unknown state", bot->name());
                this->tally(bot->id, false);
            }
        }
        else
        {
            fb::logger::fatal("brain: bot={} decide returned no decision", bot->name());
            this->tally(bot->id, false);
        }
    }
    catch (const std::exception& e)
    {
        fb::logger::fatal("brain: bot={} decide failed: {}", bot->name(), e.what());
        this->tally(bot->id, false);
    }
    bot->controller.container.stats.add("brain:decide",
                                        std::chrono::duration<double, std::milli>(clock::now() - started).count(),
                                        false);
    co_return result;
}

void brain::settle(const game_bot&           bot,
                   const std::string&        task,
                   const outcome&            result,
                   std::chrono::milliseconds elapsed)
{
    auto lock  = std::lock_guard(this->_mutex);
    auto found = this->_minds.find(bot.id);
    if (found == this->_minds.end())
        return;

    auto& records = found->second.records;
    if (result.succeeded)
    {
        records.erase(task);
        return;
    }

    auto& entry    = records[task];
    auto  fresh    = entry.failures > 0 && (entry.level != bot.level() || entry.map != bot.map());
    entry.failures = fresh ? 1 : entry.failures + 1;
    fb::logger::debug("brain: bot_id={} {} failed ({}) x{}", bot.id, task, result.reason, entry.failures);
    entry.reason   = result.reason;
    entry.at       = clock::now();
    entry.duration = std::max(elapsed, std::chrono::duration_cast<std::chrono::milliseconds>(RETRY_FLOOR));
    entry.map      = bot.map();
    entry.level    = bot.level();
}

void brain::expect(uint32_t bot, std::chrono::milliseconds duration)
{
    auto lock  = std::lock_guard(this->_mutex);
    auto found = this->_minds.find(bot);
    if (found == this->_minds.end())
        return;

    found->second.budget = duration;
    found->second.waited = std::chrono::milliseconds{0};
}

void brain::wait(uint32_t bot, std::chrono::milliseconds duration)
{
    auto lock  = std::lock_guard(this->_mutex);
    auto found = this->_minds.find(bot);
    if (found != this->_minds.end())
        found->second.waited += duration;
}

void brain::progress(uint32_t bot)
{
    auto lock  = std::lock_guard(this->_mutex);
    auto found = this->_minds.find(bot);
    if (found != this->_minds.end())
        found->second.waited = std::chrono::milliseconds{0};
}

bool brain::stalled(uint32_t bot) const
{
    auto lock  = std::lock_guard(this->_mutex);
    auto found = this->_minds.find(bot);
    if (found == this->_minds.end() || found->second.budget <= std::chrono::milliseconds{0})
        return false;

    auto  budget = found->second.budget;
    auto& paces  = found->second.paces;
    auto  hop    = paces.find("hop");
    if (hop != paces.end() && hop->second.count > 0)
        budget = std::max(budget, hop->second.total / hop->second.count);
    return found->second.waited > budget * STALL_FACTOR;
}

async::task<brain::outcome> brain::perform(std::shared_ptr<game_bot> bot, const decision& decision)
{
    auto* raw = this->scripts(*bot).pop();
    if (raw == nullptr)
        co_return outcome{false, "NO_CONTEXT"};

    {
        auto lock  = std::lock_guard(this->_mutex);
        auto found = this->_minds.find(bot->id);
        if (found != this->_minds.end())
            found->second.budget = std::chrono::milliseconds{0};
    }

    auto ctx    = fb::lua::context::guard{raw};
    auto L      = static_cast<lua_State*>(*ctx);
    auto module = decision.kind == ACTION::TASK ? brain::module(decision.task) : std::string{SKILLS_MODULE};
    lua_getglobal(L, "require");
    lua_pushstring(L, module.c_str());
    if (lua_pcall(L, 1, 1, 0) != LUA_OK)
    {
        fb::logger::fatal("brain: bot={} cannot load {}: {}", bot->name(), module, lua_tostring(L, -1));
        co_return outcome{false, "NO_MODULE"};
    }

    lua_getfield(L, -1, "run");
    ctx->pushobject(this->shared_from_this_as<brain>());
    ctx->pushobject(bot);
    if (decision.kind == ACTION::TASK)
        lua_pushinteger(L, decision.step);
    else
        decision.action.push(*ctx);

    auto result = outcome{};
    try
    {
        auto base = lua_gettop(L) - 4;
        if (co_await ctx->call(3) && lua_gettop(L) > base)
        {
            result.succeeded = lua_toboolean(L, base + 1) != 0;
            result.reason    = lua_gettop(L) > base + 1 && lua_isstring(L, base + 2) ? lua_tostring(L, base + 2) : "";
        }
    }
    catch (const std::exception& e)
    {
        result.reason = "ERROR";
        fb::logger::fatal("brain: bot={} task {} step {} failed: {}",
                          bot->name(),
                          decision.task,
                          decision.step,
                          e.what());
    }
    co_return result;
}

bool brain::update(uint32_t bot, uint64_t session, const std::optional<decision>& next)
{
    auto lock  = std::lock_guard(this->_mutex);
    auto found = this->_minds.find(bot);
    if (found == this->_minds.end() || found->second.session != session)
        return false;

    if (next.has_value())
    {
        auto& mind    = found->second;
        auto  changed = mind.transitions == 0 || mind.current.state != next->state || mind.current.task != next->task ||
                       mind.current.step != next->step || mind.current.kind != next->kind;
        if (changed)
        {
            auto now     = clock::now();
            mind.current = next.value();
            mind.since   = now;
            mind.transitions++;
            if (this->_recording)
                mind.history.push_back(transition{next.value(), now});
            fb::logger::debug("brain: bot_id={} {}/{}/{} {} ({})",
                              bot,
                              brain::name(next->state),
                              next->task,
                              next->step,
                              brain::name(next->kind),
                              next->reason);
        }
    }
    return true;
}

bool brain::halted(uint32_t bot, const decision& decision) const
{
    auto lock  = std::lock_guard(this->_mutex);
    auto found = this->_minds.find(bot);
    if (found == this->_minds.end())
        return true;

    auto& halt = found->second.traits.halt;
    return halt.has_value() && halt->task == decision.task && decision.step >= halt->step;
}
