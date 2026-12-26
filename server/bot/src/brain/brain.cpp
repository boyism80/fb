#include <fb/bot/brain/brain.h>

#include <fb/bot/builtin/brain.h>
#include <fb/bot/builtin/integration_test.h>
#include <fb/bot/crew/herd.h>
#include <fb/bot/crew/hoard.h>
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
constexpr auto ALERT_MODULE    = "brain.policies.alert";
constexpr auto DECIDE_MODULE   = "brain.decide";
constexpr auto OBSERVE_TIMEOUT = 5s;

brain::brain(bool recording) :
    _recording(recording)
{ }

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
        if (bot.last_death().has_value() && (found.died.empty() || found.died.back().when != bot.last_death()->when))
            found.died.push_back(*bot.last_death());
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
    if (bot.attached().get() == this)
        bot.attached(nullptr);
    crew::herd::leave(bot.id);
    crew::hoard::leave(bot.id);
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
    }
    return "";
}

void brain::bind(lua_State* L)
{
    lua_newtable(L);
    for (auto value : {ACTION::TASK, ACTION::CONTINUE, ACTION::HOLD})
    {
        lua_pushinteger(L, static_cast<lua_Integer>(value));
        lua_setfield(L, -2, brain::name(value));
    }
    lua_setglobal(L, "ACTION");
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
                std::ignore = co_await bot->sync(OBSERVE_TIMEOUT);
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
                this->measure(bot->id, "turn", std::chrono::duration_cast<std::chrono::milliseconds>(thinking - casted.value()));
                counted = casted;
            }

            next = co_await this->think(bot);
        }

        if (this->update(bot->id, session, next) == false)
            break;

        auto progressed = false;
        if (next.has_value() && next->task.empty() == false && next->kind != ACTION::CONTINUE && next->kind != ACTION::HOLD && this->halted(bot->id, next.value()) == false)
        {
            auto missed = std::vector<std::pair<std::string, uint32_t>>{};
            {
                auto lock  = std::lock_guard(this->_mutex);
                auto found = this->_minds.find(bot->id);
                if (found != this->_minds.end())
                {
                    found->second.performing = next->task;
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
                }
            }

            progressed = interrupted || result.succeeded;
            if (interrupted == false)
            {
                this->tally(bot->id, result.succeeded);
                this->settle(*bot, next->task, result, std::chrono::duration_cast<std::chrono::milliseconds>(clock::now() - started));
            }
        }

        if (progressed == false)
        {
            auto lock  = std::lock_guard(this->_mutex);
            auto found = this->_minds.find(bot->id);
            if (found != this->_minds.end())
                counted = found->second.casted;
        }

        if (progressed == false)
            this->idle(bot->id, next.has_value() ? std::format("{}/{}", next->task, next->reason) : std::string{}, next.has_value() && next->awaits);

        if (progressed == false)
            std::ignore = co_await bot->changed(next.has_value() ? next->revisit : std::chrono::milliseconds{0});
    }

    if (this->active(bot->id) == false)
    {
        crew::herd::leave(bot->id);
        crew::hoard::leave(bot->id);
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
    co_return co_await bot->sync(OBSERVE_TIMEOUT);
}

async::task<bool> brain::unlatch(std::shared_ptr<game_bot> bot, fb::model::enum_value::DIRECTION direction)
{
    auto target = atlas::forward(bot->position(), direction);
    auto grid   = atlas::get().find_grid(bot->map());
    if (grid == nullptr || target.x >= grid->width || target.y >= grid->height || grid->doors[static_cast<size_t>(target.y) * grid->width + target.x] == false)
        co_return false;

    auto covers = [target](const game_resp::map_update& response) {
        return target.x >= response.begin_x && target.x < response.begin_x + response.width && target.y >= response.begin_y && target.y < response.begin_y + response.height;
    };
    auto shut = [target](const game_resp::map_update& response) {
        auto index  = static_cast<size_t>(target.y - response.begin_y) * response.width + (target.x - response.begin_x);
        auto object = response.tiles.at(index).object;
        auto pairs  = fb::model::table::door_pair;
        return std::any_of(pairs->begin(), pairs->end(), [object](const auto& entry) {
            return entry.second.close == object;
        });
    };

    try
    {
        auto look = bot->make<game_reqs::map_update>(target.x, target.y, uint8_t{1}, uint8_t{1}, uint16_t{0});
        if (shut(co_await bot->request<game_resp::map_update>(*look, covers, OBSERVE_TIMEOUT)) == false)
            co_return false;

        bot->send(*bot->make<game_reqs::direction>(direction));
        bot->set_direction(direction);
        co_return shut(co_await bot->request<game_resp::map_update>(*bot->make<game_reqs::door>(), covers, OBSERVE_TIMEOUT)) == false;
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
    if (found != this->_minds.end() && bot.last_death().has_value())
        found->second.died.push_back(*bot.last_death());
    found->second.falls++;
}

std::chrono::duration<double> brain::lifetime()
{
    return std::chrono::duration<double>(static_cast<std::chrono::microseconds>(fb::model::const_value::time::GROUND_ITEM) +
                                         static_cast<std::chrono::microseconds>(fb::model::const_value::death_penalty::warmth_time));
}

std::deque<brain::death>::const_iterator brain::due(const std::deque<death>& died)
{
    auto now   = clock::now();
    auto kept  = brain::lifetime();
    auto found = std::find_if(died.begin(), died.end(), [&](const death& grave) {
        return std::chrono::duration<double>(now - grave.when) < kept;
    });
    return found != died.end() ? found : died.begin();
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
    auto send = std::function<void(const Json::Value&)>{};
    {
        auto lock = std::lock_guard(_ledger_mutex);
        brain::evict(name);
        _directions.erase(name);
        _presences.erase(name);
        send = _publish;
    }
    brain::unlist(name, std::nullopt);
    if (send != nullptr)
    {
        auto message    = Json::Value{};
        message["type"] = "traffic";
        message["kind"] = "roster";
        message["name"] = name;
        send(message);
    }
    brain::forsake(name);
    brain::seek(name, {}, std::nullopt);
}

void brain::post(const std::string& name, uint16_t map, uint32_t oid, fb::lua::value profile, std::optional<uint32_t> source)
{
    auto listeners = std::vector<std::shared_ptr<game_bot>>{};
    auto shared    = std::shared_ptr<const fb::lua::value>{};
    auto message   = Json::Value{};
    auto send      = std::function<void(const Json::Value&)>{};
    {
        auto lock = std::lock_guard(_ledger_mutex);
        auto kept = _roster.find(name);
        auto same = kept != _roster.end() && kept->second.map == map && kept->second.profile == profile;
        if (source.has_value() == false && same == false && _publish != nullptr)
        {
            send               = _publish;
            message["type"]    = "traffic";
            message["kind"]    = "roster";
            message["name"]    = name;
            message["map"]     = map;
            message["oid"]     = oid;
            message["profile"] = profile.json();
        }

        auto found = _listeners.find(name);
        if (found != _listeners.end())
        {
            std::erase_if(found->second, [&listeners](const std::weak_ptr<game_bot>& weak) {
                auto listener = weak.lock();
                if (listener != nullptr)
                    listeners.push_back(listener);

                return listener == nullptr;
            });
        }

        if (listeners.empty() == false)
            shared = std::make_shared<const fb::lua::value>(profile);

        _roster.insert_or_assign(name, listing{map, oid, std::move(profile), source});
    }

    for (auto& listener : listeners)
    {
        brain::tell(listener, name, map, shared);
    }

    if (send != nullptr)
        send(message);
}

void brain::unlist(const std::string& name, std::optional<uint32_t> source)
{
    auto listeners = std::vector<std::shared_ptr<game_bot>>{};
    {
        auto lock = std::lock_guard(_ledger_mutex);
        auto kept = _roster.find(name);
        if (kept == _roster.end() || kept->second.source != source)
            return;

        _roster.erase(kept);
        auto found = _listeners.find(name);
        if (found != _listeners.end())
        {
            for (auto& weak : found->second)
            {
                auto listener = weak.lock();
                if (listener != nullptr)
                    listeners.push_back(listener);
            }
        }
    }

    for (auto& listener : listeners)
    {
        brain::tell(listener, name, std::nullopt, nullptr);
    }
}

void brain::listen(const std::string& name, const std::shared_ptr<game_bot>& listener)
{
    auto  lock    = std::lock_guard(_ledger_mutex);
    auto& entries = _listeners[name];
    auto  found   = std::find_if(entries.begin(), entries.end(), [&listener](const std::weak_ptr<game_bot>& weak) {
        return weak.lock() == listener;
    });
    if (found == entries.end())
        entries.push_back(listener);
}

void brain::deafen(const game_bot& listener)
{
    auto lock = std::lock_guard(_ledger_mutex);
    for (auto& [_, entries] : _listeners)
    {
        std::erase_if(entries, [&listener](const std::weak_ptr<game_bot>& weak) {
            auto locked = weak.lock();
            return locked == nullptr || locked.get() == &listener;
        });
    }
    std::erase_if(_listeners, [](const auto& pair) {
        return pair.second.empty();
    });
}

void brain::tell(const std::shared_ptr<game_bot>& listener, const std::string& name, std::optional<uint16_t> map, std::shared_ptr<const fb::lua::value> profile)
{
    auto builder = listener->thread()->new_builder<void>();
    builder.func = [listener, name, map, profile](auto&) -> async::task<void> {
        auto now   = std::chrono::steady_clock::now();
        auto value = profile != nullptr ? *profile : fb::lua::value{};
        auto seat  = map.has_value() ? fb::lua::value::of(static_cast<lua_Number>(*map)) : fb::lua::value{};
        auto wake  = listener->watch.notify("seat", name, seat, now);
        wake       = listener->watch.notify("mate", name, value, now) || wake;
        if (wake)
            listener->rouse();

        co_return;
    };
    builder.enqueue();
}

std::optional<uint32_t> brain::posted_oid(const std::string& name)
{
    auto lock  = std::lock_guard(_ledger_mutex);
    auto found = _roster.find(name);
    if (found == _roster.end() || found->second.oid == 0)
        return std::nullopt;

    return found->second.oid;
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
                           (found->second.made < moves->made || (found->second.made == moves->made && found->second.id < moves->id));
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
        message["name"] = name;
        if (moves.has_value())
        {
            auto& plan      = message["plan"];
            plan["id"]      = moves->id;
            plan["map"]     = moves->map;
            plan["done"]    = moves->done;
            plan["made"]    = static_cast<Json::UInt64>(moves->made);
            plan["members"] = Json::arrayValue;
            plan["steps"]   = Json::arrayValue;
            for (auto& member : moves->members)
            {
                plan["members"].append(member);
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
        auto same  = at.has_value() ? found != _presences.end() && found->second.map == at->map && found->second.at == at->at && found->second.going == at->going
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
        message["name"] = name;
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

bool brain::advert::same(const advert& other) const
{
    return this->members == other.members && this->names == other.names && this->ground == other.ground && this->open == other.open && this->barred == other.barred;
}

void brain::seek(const std::string& name, const std::vector<std::string>& crew, std::optional<advert> posted, std::optional<uint32_t> source)
{
    auto message  = Json::Value{};
    auto messages = std::vector<Json::Value>{};
    auto alerted  = std::vector<std::string>{};
    auto send     = std::function<void(const Json::Value&)>{};
    {
        auto lock = std::lock_guard(_ledger_mutex);
        send      = _publish;
        auto held = _reserved.find(name);
        if (source.has_value() == false && held != _reserved.end())
        {
            std::erase_if(held->second, [&crew](const auto& member) {
                return std::find(crew.begin(), crew.end(), member) != crew.end();
            });
            if (held->second.empty())
                _reserved.erase(held);
        }

        auto found = _adverts.find(name);
        auto same  = posted.has_value() ? found != _adverts.end() && found->second.same(posted.value()) : found == _adverts.end();
        if (same)
            return;

        if (posted.has_value())
        {
            auto now       = std::chrono::duration_cast<std::chrono::milliseconds>(std::chrono::system_clock::now().time_since_epoch()).count();
            posted->since  = posted->since != 0 ? posted->since : (found != _adverts.end() ? found->second.since : static_cast<uint64_t>(now));
            posted->source = source;
            _adverts.insert_or_assign(name, posted.value());
        }
        else
        {
            _adverts.erase(found);
            held = _reserved.find(name);
            if (held != _reserved.end())
            {
                for (auto& member : held->second)
                {
                    auto sent      = Json::Value{};
                    sent["type"]   = "traffic";
                    sent["kind"]   = "pact";
                    sent["verb"]   = "cancel";
                    sent["suitor"] = name;
                    sent["to"]     = member;
                    messages.push_back(std::move(sent));
                }
                _reserved.erase(held);
                alerted.push_back(name);
            }
        }

        if (source.has_value() == false && send != nullptr)
        {
            message["type"] = "traffic";
            message["kind"] = "seek";
            message["name"] = name;
            if (posted.has_value())
            {
                message["ground"] = posted->ground;
                message["since"]  = static_cast<Json::UInt64>(posted->since);
                message["open"]   = posted->open;
                message["barred"] = Json::arrayValue;
                for (auto& barred : posted->barred)
                {
                    message["barred"].append(barred);
                }
                message["names"] = Json::arrayValue;
                for (auto& member : posted->names)
                {
                    message["names"].append(member);
                }
                message["members"] = Json::arrayValue;
                for (auto& member : posted->members)
                {
                    auto entry         = Json::Value{};
                    entry["name"]      = member.name;
                    entry["class"]     = member.cls;
                    entry["promotion"] = member.promotion;
                    entry["level"]     = member.level;
                    entry["max_hp"]    = member.max_hp;
                    entry["max_mp"]    = member.max_mp;
                    entry["defense"]   = member.defense;
                    entry["hit"]       = member.hit;
                    entry["dam"]       = member.dam;
                    entry["wit"]       = member.wit;
                    entry["sip"]       = member.sip;
                    entry["passes"]    = member.passes;
                    entry["map"]       = member.map;
                    entry["x"]         = member.x;
                    entry["y"]         = member.y;
                    entry["armed"]     = member.armed;
                    entry["weapon"]    = member.weapon;
                    entry["spells"]    = Json::arrayValue;
                    entry["buffs"]     = Json::arrayValue;
                    for (auto& [spell, slot] : member.spells)
                    {
                        auto learned    = Json::Value{};
                        learned["name"] = spell;
                        learned["slot"] = slot;
                        entry["spells"].append(learned);
                    }
                    for (auto& buff : member.buffs)
                    {
                        entry["buffs"].append(buff);
                    }
                    message["members"].append(entry);
                }
            }
        }
    }

    for (auto& sent : messages)
    {
        brain::parley(std::move(sent));
    }

    brain::alert(alerted);
    if (message.isNull() == false && send != nullptr)
        send(message);
}

std::vector<std::pair<std::string, brain::advert>> brain::seekers()
{
    auto lock = std::lock_guard(_ledger_mutex);
    return {_adverts.begin(), _adverts.end()};
}

bool brain::local(const std::string& name)
{
    auto posted = _adverts.find(name);
    return (posted != _adverts.end() && posted->second.source.has_value() == false) || _pacts.contains(name) || _reserved.contains(name);
}

void brain::bargain(const Json::Value& message, std::vector<Json::Value>& replies, std::vector<std::string>& alerted)
{
    auto verb  = message["verb"].asString();
    auto from  = message["suitor"].asString();
    auto to    = message["to"].asString();
    auto reply = [&](const char* word) {
        auto sent      = Json::Value{};
        sent["type"]   = "traffic";
        sent["kind"]   = "pact";
        sent["verb"]   = word;
        sent["suitor"] = to;
        sent["to"]     = from;
        replies.push_back(std::move(sent));
    };

    if (verb == "join")
    {
        auto  posted = _adverts.find(to);
        auto& held   = _reserved[to];
        auto  taken  = std::find(held.begin(), held.end(), from) != held.end();
        auto  barred = posted != _adverts.end() && std::find(posted->second.barred.begin(), posted->second.barred.end(), from) != posted->second.barred.end();
        auto  listed = std::vector<std::string>{};
        for (auto& member : message["seen"])
        {
            listed.push_back(member.asString());
        }
        auto names = posted != _adverts.end() ? posted->second.names : std::vector<std::string>{};
        std::sort(listed.begin(), listed.end());
        std::sort(names.begin(), names.end());
        auto stale = posted == _adverts.end() || listed != names;
        if (taken)
        {
            reply("held");
        }
        else if (stale || barred || held.empty() == false || held.size() >= posted->second.open)
        {
            reply("full");
        }
        else
        {
            held.push_back(from);
            alerted.push_back(to);
            reply("held");
        }

        if (held.empty())
            _reserved.erase(to);
    }
    else if (verb == "held")
    {
        auto mine = _pacts.find(to);
        if (mine == _pacts.end() || mine->second.name != from)
        {
            reply("cancel");
        }
        else
        {
            mine->second.held  = true;
            mine->second.since = std::chrono::steady_clock::now();
            alerted.push_back(to);
        }
    }
    else if (verb == "full" || verb == "cancel")
    {
        auto mine = _pacts.find(to);
        if (mine != _pacts.end() && mine->second.name == from)
        {
            _pacts.erase(mine);
            alerted.push_back(to);
        }

        auto held = _reserved.find(to);
        if (held != _reserved.end() && std::erase(held->second, from) > 0)
        {
            alerted.push_back(to);
            if (held->second.empty())
                _reserved.erase(held);
        }
    }
}

void brain::parley(Json::Value message)
{
    auto pending = std::vector<Json::Value>{std::move(message)};
    auto distant = std::vector<Json::Value>{};
    auto alerted = std::vector<std::string>{};
    auto send    = std::function<void(const Json::Value&)>{};
    {
        auto lock = std::lock_guard(_ledger_mutex);
        send      = _publish;
        while (pending.empty() == false)
        {
            auto next = std::move(pending.back());
            pending.pop_back();

            if (brain::local(next["to"].asString()))
                brain::bargain(next, pending, alerted);
            else
                distant.push_back(std::move(next));
        }
    }

    brain::alert(alerted);
    if (send == nullptr)
        return;

    for (auto& next : distant)
    {
        send(next);
    }
}

void brain::alert(const std::vector<std::string>& names)
{
    auto listeners = std::vector<std::pair<std::string, std::shared_ptr<game_bot>>>{};
    auto revision  = uint64_t{0};
    {
        auto lock = std::lock_guard(_ledger_mutex);
        revision  = ++_alerts;
        for (auto& name : names)
        {
            auto found = _listeners.find(name);
            for (auto& weak : found != _listeners.end() ? found->second : std::vector<std::weak_ptr<game_bot>>{})
            {
                auto listener = weak.lock();
                if (listener != nullptr && listener->name() == name)
                    listeners.emplace_back(name, listener);
            }
        }
    }

    for (auto& [name, listener] : listeners)
    {
        auto builder = listener->thread()->new_builder<void>();
        builder.func = [listener, name, revision](auto&) -> async::task<void> {
            if (listener->watch.notify("pact", name, fb::lua::value::of(static_cast<lua_Number>(revision)), std::chrono::steady_clock::now()))
                listener->rouse();

            co_return;
        };
        builder.enqueue();
    }
}

bool brain::join(const std::string& name, const std::string& leader, const std::vector<std::string>& seen)
{
    auto withdrawn = Json::Value{};
    auto send      = std::function<void(const Json::Value&)>{};
    {
        auto lock = std::lock_guard(_ledger_mutex);
        if (_reserved.contains(name))
            return false;

        send = _publish;
        if (_adverts.erase(name) > 0)
        {
            withdrawn["type"] = "traffic";
            withdrawn["kind"] = "seek";
            withdrawn["name"] = name;
        }
        _pacts.insert_or_assign(name, pact{leader, false, std::chrono::steady_clock::now()});
    }

    if (withdrawn.isNull() == false && send != nullptr)
        send(withdrawn);

    auto message      = Json::Value{};
    message["type"]   = "traffic";
    message["kind"]   = "pact";
    message["verb"]   = "join";
    message["suitor"] = name;
    message["to"]     = leader;
    message["seen"]   = Json::arrayValue;
    for (auto& member : seen)
    {
        message["seen"].append(member);
    }
    brain::parley(std::move(message));
    return true;
}

void brain::settle(const std::string& name)
{
    auto lock = std::lock_guard(_ledger_mutex);
    _pacts.erase(name);
}

void brain::forsake(const std::string& name)
{
    auto messages = std::vector<Json::Value>{};
    {
        auto lock    = std::lock_guard(_ledger_mutex);
        auto targets = std::vector<std::string>{};
        auto mine    = _pacts.find(name);
        if (mine != _pacts.end())
        {
            targets.push_back(mine->second.name);
            _pacts.erase(mine);
        }

        auto held = _reserved.find(name);
        if (held != _reserved.end())
        {
            targets.insert(targets.end(), held->second.begin(), held->second.end());
            _reserved.erase(held);
        }

        for (auto& target : targets)
        {
            auto sent      = Json::Value{};
            sent["type"]   = "traffic";
            sent["kind"]   = "pact";
            sent["verb"]   = "cancel";
            sent["suitor"] = name;
            sent["to"]     = target;
            messages.push_back(std::move(sent));
        }
    }

    for (auto& message : messages)
    {
        brain::parley(std::move(message));
    }
}

std::optional<brain::pact> brain::bound(const std::string& name)
{
    auto lock  = std::lock_guard(_ledger_mutex);
    auto found = _pacts.find(name);
    if (found == _pacts.end())
        return std::nullopt;

    return found->second;
}

std::vector<std::string> brain::reserved(const std::string& name)
{
    auto lock  = std::lock_guard(_ledger_mutex);
    auto found = _reserved.find(name);
    if (found == _reserved.end())
        return {};

    return found->second;
}

void brain::publish(std::function<void(const Json::Value&)> send)
{
    auto lock = std::lock_guard(_ledger_mutex);
    _publish  = std::move(send);
}

void brain::hear(const Json::Value& message)
{
    auto name = message["name"].asString();
    if (message["kind"].asString() == "direct")
    {
        if (message.isMember("plan") == false)
        {
            brain::direct(name, std::nullopt, true);
            return;
        }

        auto& plan  = message["plan"];
        auto  moves = direction{};
        moves.id    = plan["id"].asString();
        moves.map   = static_cast<uint16_t>(plan["map"].asUInt());
        moves.done  = plan["done"].asUInt();
        moves.made  = plan["made"].asUInt64();
        for (auto& member : plan["members"])
        {
            moves.members.push_back(member.asString());
        }
        for (auto& step : plan["steps"])
        {
            moves.steps.emplace_back(static_cast<uint16_t>(step["x"].asUInt()), static_cast<uint16_t>(step["y"].asUInt()));
        }
        brain::direct(name, std::move(moves), true);
    }
    else if (message["kind"].asString() == "seek")
    {
        if (message.isMember("members") == false)
        {
            brain::seek(name, {}, std::nullopt, message["from"].asUInt());
            return;
        }

        auto posted   = advert{};
        posted.ground = message["ground"].asString();
        posted.open   = message["open"].asUInt();
        posted.since  = message["since"].asUInt64();
        for (auto& barred : message["barred"])
        {
            posted.barred.push_back(barred.asString());
        }
        for (auto& member : message["names"])
        {
            posted.names.push_back(member.asString());
        }
        auto& members = posted.members;
        for (auto& entry : message["members"])
        {
            auto& member   = members.emplace_back(seeker{entry["name"].asString(),
                                                       entry["class"].asString(),
                                                       static_cast<uint8_t>(entry["promotion"].asUInt()),
                                                       entry["level"].asUInt(),
                                                       entry["max_hp"].asUInt(),
                                                       entry["max_mp"].asUInt()});
            member.defense = entry["defense"].asInt();
            member.hit     = entry["hit"].asInt();
            member.dam     = entry["dam"].asInt();
            member.wit     = entry["wit"].asInt();
            member.sip     = entry["sip"].asDouble();
            member.passes  = entry["passes"].asBool();
            member.map     = static_cast<uint16_t>(entry["map"].asUInt());
            member.x       = static_cast<uint16_t>(entry["x"].asUInt());
            member.y       = static_cast<uint16_t>(entry["y"].asUInt());
            member.armed   = entry["armed"].asBool();
            member.weapon  = entry["weapon"].asString();
            for (auto& learned : entry["spells"])
                member.spells.emplace_back(learned["name"].asString(), static_cast<uint8_t>(learned["slot"].asUInt()));
            for (auto& buff : entry["buffs"])
                member.buffs.push_back(buff.asString());
        }
        auto crew = posted.names;
        brain::seek(name, crew, std::move(posted), message["from"].asUInt());
    }
    else if (message["kind"].asString() == "pact")
    {
        auto replies = std::vector<Json::Value>{};
        auto alerted = std::vector<std::string>{};
        {
            auto lock = std::lock_guard(_ledger_mutex);
            if (brain::local(message["to"].asString()))
                brain::bargain(message, replies, alerted);
        }
        brain::alert(alerted);
        for (auto& reply : replies)
        {
            brain::parley(std::move(reply));
        }
    }
    else if (message["kind"].asString() == "roster")
    {
        if (message.isMember("profile"))
            brain::post(name, static_cast<uint16_t>(message["map"].asUInt()), message["oid"].asUInt(), fb::lua::value::of(message["profile"]), message["from"].asUInt());
        else
            brain::unlist(name, message["from"].asUInt());
    }
    else if (message["kind"].asString() == "gone")
    {
        auto alerted  = std::vector<std::string>{};
        auto unlisted = std::vector<std::string>{};
        {
            auto lock = std::lock_guard(_ledger_mutex);
            for (auto& [listed, entry] : _roster)
            {
                if (entry.source == message["from"].asUInt())
                    unlisted.push_back(listed);
            }
            for (auto& [name, entry] : _pacts)
            {
                auto posted = _adverts.find(entry.name);
                if (posted != _adverts.end() && posted->second.source == message["from"].asUInt())
                    alerted.push_back(name);
            }
            for (auto& name : alerted)
            {
                _pacts.erase(name);
            }
            std::erase_if(_adverts, [&message](const auto& pair) {
                return pair.second.source == message["from"].asUInt();
            });
        }
        for (auto& listed : unlisted)
        {
            brain::unlist(listed, message["from"].asUInt());
        }
        brain::alert(alerted);
    }
    else if (message["kind"].asString() == "presence")
    {
        if (message.isMember("map") == false)
        {
            brain::present(name, std::nullopt, true);
            return;
        }

        auto at = presence{static_cast<uint16_t>(message["map"].asUInt()),
                           atlas::position(static_cast<uint16_t>(message["x"].asUInt()), static_cast<uint16_t>(message["y"].asUInt())),
                           std::nullopt};
        if (message.isMember("gx"))
            at.going = atlas::position(static_cast<uint16_t>(message["gx"].asUInt()), static_cast<uint16_t>(message["gy"].asUInt()));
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

std::vector<std::pair<std::string, brain::listing>> brain::roster(const std::vector<std::string>& names)
{
    auto lock   = std::lock_guard(_ledger_mutex);
    auto result = std::vector<std::pair<std::string, listing>>{};
    for (auto& name : names)
    {
        auto found = _roster.find(name);
        if (found != _roster.end())
            result.emplace_back(name, found->second);
    }
    return result;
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
        auto mob   = entry != bot.sight.entries().end() ? atlas::get().mob(bot.map(), entry->second.look, entry->second.color) : std::nullopt;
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

        if (kind == "dialog")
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

    auto& died = found->second.died;
    if (died.empty() == false)
        died.erase(died.begin(), std::next(brain::due(died)));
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
            next.awaits = lua_toboolean(L, -1) != 0;
            lua_pop(L, 1);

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
    bot->controller.container.stats.add("brain:decide", std::chrono::duration<double, std::milli>(clock::now() - started).count(), false);
    co_return result;
}

void brain::settle(const game_bot& bot, const std::string& task, const outcome& result, std::chrono::milliseconds elapsed)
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

async::task<brain::outcome> brain::perform(std::shared_ptr<game_bot> bot, const decision& decision)
{
    auto* raw = this->scripts(*bot).pop();
    if (raw == nullptr)
        co_return outcome{false, "NO_CONTEXT"};

    auto ctx    = fb::lua::context::guard{raw};
    auto L      = static_cast<lua_State*>(*ctx);
    auto module = brain::module(decision.task);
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
    lua_pushinteger(L, decision.step);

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
        fb::logger::fatal("brain: bot={} task {} step {} failed: {}", bot->name(), decision.task, decision.step, e.what());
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
        auto& mind = found->second;
        auto  changed =
            mind.transitions == 0 || mind.current.state != next->state || mind.current.task != next->task || mind.current.step != next->step || mind.current.kind != next->kind;
        if (changed)
        {
            auto now     = clock::now();
            mind.current = next.value();
            mind.since   = now;
            mind.transitions++;
            if (this->_recording)
                mind.history.push_back(transition{next.value(), now});
            fb::logger::debug("brain: bot_id={} {}/{}/{} {} ({})", bot, brain::name(next->state), next->task, next->step, brain::name(next->kind), next->reason);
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
