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
    if (found != this->_minds.end() && bot.last_death().has_value())
        found->second.died.push_back(*bot.last_death());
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
    {
        auto lock = std::lock_guard(_ledger_mutex);
        brain::evict(name);
        _roster.erase(name);
        _directions.erase(name);
        _presences.erase(name);
    }
    brain::forsake(name);
    brain::seek(name, std::nullopt);
}

void brain::post(const std::string& name, uint16_t map, uint32_t oid, fb::lua::value profile)
{
    auto lock = std::lock_guard(_ledger_mutex);
    _roster.insert_or_assign(name, listing{map, oid, std::move(profile)});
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

void brain::seek(const std::string& name, std::optional<std::vector<seeker>> members, std::optional<uint32_t> source)
{
    auto message = Json::Value{};
    {
        auto lock  = std::lock_guard(_ledger_mutex);
        auto found = _adverts.find(name);
        auto same  = members.has_value() ? found != _adverts.end() && found->second.members == members.value() : found == _adverts.end();
        if (same)
            return;

        if (members.has_value())
            _adverts.insert_or_assign(name, advert{members.value(), ++_advertised, source});
        else
            _adverts.erase(found);

        if (source.has_value() || _publish == nullptr)
            return;

        message["type"] = "traffic";
        message["kind"] = "seek";
        message["name"] = UTF8(name, PLATFORM::WINDOWS);
        if (members.has_value())
        {
            message["members"] = Json::arrayValue;
            for (auto& member : members.value())
            {
                auto entry         = Json::Value{};
                entry["name"]      = UTF8(member.name, PLATFORM::WINDOWS);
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
                entry["map"]       = member.map;
                entry["x"]         = member.x;
                entry["y"]         = member.y;
                entry["armed"]     = member.armed;
                entry["weapon"]    = UTF8(member.weapon, PLATFORM::WINDOWS);
                entry["spells"]    = Json::arrayValue;
                entry["buffs"]     = Json::arrayValue;
                for (auto& [spell, slot] : member.spells)
                {
                    auto learned    = Json::Value{};
                    learned["name"] = UTF8(spell, PLATFORM::WINDOWS);
                    learned["slot"] = slot;
                    entry["spells"].append(learned);
                }
                for (auto& buff : member.buffs)
                    entry["buffs"].append(UTF8(buff, PLATFORM::WINDOWS));
                message["members"].append(entry);
            }
        }
    }
    _publish(message);
}

std::vector<std::pair<std::string, brain::advert>> brain::seekers(const std::string& except)
{
    auto lock   = std::lock_guard(_ledger_mutex);
    auto result = std::vector<std::pair<std::string, advert>>{};
    for (auto& [name, entry] : _adverts)
    {
        if (name != except)
            result.emplace_back(name, entry);
    }
    return result;
}

void brain::bargain(const Json::Value& message, std::vector<Json::Value>& replies)
{
    auto verb  = message["verb"].asString();
    auto from  = CP949(message["suitor"].asString(), PLATFORM::WINDOWS);
    auto to    = CP949(message["to"].asString(), PLATFORM::WINDOWS);
    auto size  = message["size"].asUInt();
    auto reply = [&](const char* word, const std::string& target) {
        auto sent      = Json::Value{};
        sent["type"]   = "traffic";
        sent["kind"]   = "pact";
        sent["verb"]   = word;
        sent["suitor"] = UTF8(to, PLATFORM::WINDOWS);
        sent["to"]     = UTF8(target, PLATFORM::WINDOWS);
        sent["size"]   = 1;
        replies.push_back(std::move(sent));
    };

    auto mine = _pacts.find(to);
    if (verb == "propose")
    {
        auto posted = _adverts.find(to);
        if (posted == _adverts.end() || posted->second.source.has_value())
        {
            reply("decline", from);
            return;
        }

        if (mine != _pacts.end())
        {
            if (mine->second.state == PACT::AGREED)
            {
                reply("busy", from);
                return;
            }

            if (mine->second.name == from)
            {
                if (from < to)
                {
                    _pacts.erase(mine);
                    _suitors.insert_or_assign(to, suitor{from, size});
                }
                return;
            }

            if (to < from)
            {
                reply("busy", from);
                return;
            }

            reply("cancel", mine->second.name);
            _pacts.erase(mine);
        }

        auto waiting = _suitors.find(to);
        if (waiting != _suitors.end() && waiting->second.name != from)
        {
            reply("busy", from);
            return;
        }

        _suitors.insert_or_assign(to, suitor{from, size});
    }
    else if (verb == "accept")
    {
        if (mine == _pacts.end() || mine->second.state != PACT::PROPOSED || mine->second.name != from)
        {
            reply("cancel", from);
            return;
        }

        mine->second.state   = PACT::AGREED;
        mine->second.invites = (size > 1 && mine->second.size == 1) == false;
        mine->second.since   = std::chrono::steady_clock::now();
    }
    else if (verb == "decline" || verb == "busy")
    {
        if (mine == _pacts.end() || mine->second.state != PACT::PROPOSED || mine->second.name != from)
            return;

        _pacts.erase(mine);
        _rebuffs.insert_or_assign(to, rebuff{from, verb});
    }
    else if (verb == "cancel")
    {
        auto waiting = _suitors.find(to);
        if (waiting != _suitors.end() && waiting->second.name == from)
            _suitors.erase(waiting);
        if (mine != _pacts.end() && mine->second.name == from)
            _pacts.erase(mine);
    }
}

void brain::parley(Json::Value message)
{
    auto pending = std::vector<Json::Value>{std::move(message)};
    auto distant = std::vector<Json::Value>{};
    auto send    = std::function<void(const Json::Value&)>{};
    {
        auto lock = std::lock_guard(_ledger_mutex);
        send      = _publish;
        while (pending.empty() == false)
        {
            auto next = std::move(pending.back());
            pending.pop_back();

            auto found = _adverts.find(CP949(next["to"].asString(), PLATFORM::WINDOWS));
            if (found != _adverts.end() && found->second.source.has_value())
                distant.push_back(std::move(next));
            else
                brain::bargain(next, pending);
        }
    }

    if (send == nullptr)
        return;

    for (auto& next : distant)
    {
        send(next);
    }
}

void brain::court(const std::string& name, const std::string& target, uint32_t size)
{
    auto wooed = false;
    {
        auto lock    = std::lock_guard(_ledger_mutex);
        auto waiting = _suitors.find(name);
        wooed        = waiting != _suitors.end() && waiting->second.name == target;
        if (wooed == false)
            _pacts.insert_or_assign(name, pact{target, PACT::PROPOSED, size, false, std::chrono::steady_clock::now()});
    }

    if (wooed)
    {
        brain::respond(name, target, "accept", size);
    }
    else
    {
        auto message      = Json::Value{};
        message["type"]   = "traffic";
        message["kind"]   = "pact";
        message["verb"]   = "propose";
        message["suitor"] = UTF8(name, PLATFORM::WINDOWS);
        message["to"]     = UTF8(target, PLATFORM::WINDOWS);
        message["size"]   = size;
        brain::parley(std::move(message));
    }
}

void brain::respond(const std::string& name, const std::string& target, const std::string& verb, uint32_t size)
{
    {
        auto lock  = std::lock_guard(_ledger_mutex);
        auto found = _suitors.find(name);
        if (found == _suitors.end() || found->second.name != target)
            return;

        if (verb == "accept")
            _pacts.insert_or_assign(name, pact{target, PACT::AGREED, size, size > 1 && found->second.size == 1, std::chrono::steady_clock::now()});
        _suitors.erase(found);
    }

    auto message      = Json::Value{};
    message["type"]   = "traffic";
    message["kind"]   = "pact";
    message["verb"]   = verb;
    message["suitor"] = UTF8(name, PLATFORM::WINDOWS);
    message["to"]     = UTF8(target, PLATFORM::WINDOWS);
    message["size"]   = size;
    brain::parley(std::move(message));
}

void brain::settle(const std::string& name)
{
    auto lock = std::lock_guard(_ledger_mutex);
    _pacts.erase(name);
}

void brain::forsake(const std::string& name)
{
    auto targets = std::vector<std::pair<std::string, const char*>>{};
    {
        auto lock = std::lock_guard(_ledger_mutex);
        auto mine = _pacts.find(name);
        if (mine != _pacts.end())
        {
            targets.emplace_back(mine->second.name, "cancel");
            _pacts.erase(mine);
        }

        auto waiting = _suitors.find(name);
        if (waiting != _suitors.end())
        {
            targets.emplace_back(waiting->second.name, "decline");
            _suitors.erase(waiting);
        }
        _rebuffs.erase(name);
    }

    for (auto& [target, verb] : targets)
    {
        auto message      = Json::Value{};
        message["type"]   = "traffic";
        message["kind"]   = "pact";
        message["verb"]   = verb;
        message["suitor"] = UTF8(name, PLATFORM::WINDOWS);
        message["to"]     = UTF8(target, PLATFORM::WINDOWS);
        message["size"]   = 1;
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

std::optional<brain::suitor> brain::courted(const std::string& name)
{
    auto lock  = std::lock_guard(_ledger_mutex);
    auto found = _suitors.find(name);
    if (found == _suitors.end())
        return std::nullopt;

    return found->second;
}

std::optional<brain::rebuff> brain::rebuffed(const std::string& name)
{
    auto lock  = std::lock_guard(_ledger_mutex);
    auto found = _rebuffs.find(name);
    if (found == _rebuffs.end())
        return std::nullopt;

    auto result = found->second;
    _rebuffs.erase(found);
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
            moves.steps.emplace_back(static_cast<uint16_t>(step["x"].asUInt()), static_cast<uint16_t>(step["y"].asUInt()));
        }
        brain::direct(name, std::move(moves), true);
    }
    else if (message["kind"].asString() == "seek")
    {
        if (message.isMember("members") == false)
        {
            brain::seek(name, std::nullopt, message["from"].asUInt());
            return;
        }

        auto members = std::vector<seeker>{};
        for (auto& entry : message["members"])
        {
            auto& member   = members.emplace_back(seeker{CP949(entry["name"].asString(), PLATFORM::WINDOWS),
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
            member.map     = static_cast<uint16_t>(entry["map"].asUInt());
            member.x       = static_cast<uint16_t>(entry["x"].asUInt());
            member.y       = static_cast<uint16_t>(entry["y"].asUInt());
            member.armed   = entry["armed"].asBool();
            member.weapon  = CP949(entry["weapon"].asString(), PLATFORM::WINDOWS);
            for (auto& learned : entry["spells"])
                member.spells.emplace_back(CP949(learned["name"].asString(), PLATFORM::WINDOWS), static_cast<uint8_t>(learned["slot"].asUInt()));
            for (auto& buff : entry["buffs"])
                member.buffs.push_back(CP949(buff.asString(), PLATFORM::WINDOWS));
        }
        brain::seek(name, std::move(members), message["from"].asUInt());
    }
    else if (message["kind"].asString() == "pact")
    {
        auto replies = std::vector<Json::Value>{};
        {
            auto lock = std::lock_guard(_ledger_mutex);
            brain::bargain(message, replies);
        }
        for (auto& reply : replies)
        {
            brain::parley(std::move(reply));
        }
    }
    else if (message["kind"].asString() == "gone")
    {
        auto lock = std::lock_guard(_ledger_mutex);
        std::erase_if(_adverts, [&message](const auto& pair) {
            return pair.second.source == message["from"].asUInt();
        });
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
