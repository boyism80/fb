#include <fb/bot/brain/brain.h>

#include <fb/bot/game_controller.h>
#include <fb/logger.h>

#include <chrono>
#include <cstdlib>
#include <algorithm>
#include <exception>
#include <optional>
#include <string>
#include <unordered_set>
#include <utility>

using namespace fb::bot;
using namespace std::chrono_literals;

namespace game_reqs = fb::protocol::game::request;
namespace game_resp = fb::protocol::game::response;

constexpr auto STEP_TIMEOUT = 5s;

void brain::act(uint32_t bot, std::string_view activity)
{
    auto lock  = std::lock_guard(this->_mutex);
    auto found = this->_minds.find(bot);
    if (found == this->_minds.end())
        return;

    found->second.acted = clock::now();
    found->second.paused.reset();
    if (this->_recording == false)
        return;

    auto& activities = found->second.activities;
    if (activities.empty() || activities.back() != activity)
        activities.emplace_back(activity);
}

void brain::idle(uint32_t bot, const std::string& reason, bool awaits)
{
    auto lock  = std::lock_guard(this->_mutex);
    auto found = this->_minds.find(bot);
    if (found == this->_minds.end())
        return;

    auto  now     = clock::now();
    auto& paused  = found->second.paused;
    auto  awaited = paused.has_value() && paused->awaits;
    if (awaits || awaited)
        found->second.acted = now;

    paused = pause{reason, awaits, awaits && awaited ? paused->since : now};
}

void brain::casting(uint32_t bot)
{
    auto lock  = std::lock_guard(this->_mutex);
    auto found = this->_minds.find(bot);
    if (found != this->_minds.end())
        found->second.casted = clock::now();
}

void brain::swinging(uint32_t bot)
{
    auto lock  = std::lock_guard(this->_mutex);
    auto found = this->_minds.find(bot);
    if (found != this->_minds.end())
        found->second.swung = clock::now();
}

async::task<brain::event> brain::leap(std::shared_ptr<game_bot> bot, const detour& detour)
{
    constexpr auto POSITION = game_resp::position::opcode;
    constexpr auto MAP      = game_resp::map_config<fb::protocol::CLIENT_VERSION::v550>::opcode;

    auto  map    = bot->map();
    auto  here   = bot->position();
    auto& jump   = detour.jumps[detour.leap.value()];
    auto  means  = jump.spell.empty() ? jump.item : jump.spell;
    auto  input  = jump.inputs.contains(detour.side) ? jump.inputs.at(detour.side) : std::string{};
    auto  spell  = bot->get_spell(bot->get_spell_slot_by_name(jump.spell));
    auto  slot   = jump.spell.empty() ? bot->get_item_slot_by_name(jump.item) : bot->get_spell_slot_by_name(jump.spell);
    auto  usable = jump.spell.empty() ? bot->has_item(slot) : spell.has_value();
    auto  landed = std::pair<uint8_t, std::shared_ptr<fb::protocol::header>>{};
    if (usable)
    {
        this->jumping(bot->id, means);
        this->act(bot->id, "cast");
        try
        {
            if (jump.spell.empty())
                landed = co_await bot->first_of({MAP, POSITION}, *bot->make<game_reqs::item_active>(slot), STEP_TIMEOUT);
            else
                landed = co_await bot->first_of({MAP, POSITION},
                                                *bot->make<game_reqs::spell_cast>(static_cast<fb::model::enum_value::SPELL_TYPE>(spell->type), slot, input, 0u, here),
                                                STEP_TIMEOUT);
        }
        catch (const std::exception&)
        {
            if (bot->aborted())
                co_return event{"TRANSFERRED", map, here, means};
        }
    }

    if (landed.first == MAP)
    {
        try
        {
            std::ignore = co_await bot->request_by_opcode(
                POSITION,
                nullptr,
                [](const fb::protocol::header&) {
                    return true;
                },
                STEP_TIMEOUT);
        }
        catch (const std::exception&)
        {
            if (bot->aborted())
                co_return event{"TRANSFERRED", map, here, means};
        }
    }

    if (landed.first != 0 && (bot->map() != map || bot->position() != here))
        co_return event{"JUMPED", bot->map(), bot->position(), means};

    co_return event{"LEAP_FAILED", map, here, means};
}

async::task<brain::event> brain::walk(std::shared_ptr<game_bot> bot, const destination& destination, const detour& detour)
{
    constexpr auto CONFIRM  = game_resp::move_confirm<fb::protocol::CLIENT_VERSION::v550>::opcode;
    constexpr auto POSITION = game_resp::position::opcode;
    constexpr auto MAP      = game_resp::map_config<fb::protocol::CLIENT_VERSION::v550>::opcode;
    constexpr auto OPTIONS  = game_resp::option<fb::protocol::CLIENT_VERSION::v550>::opcode;
    constexpr auto WORLDS   = game_resp::map_worlds::opcode;

    auto& atlas     = atlas::get();
    auto  visited   = std::unordered_set<uint16_t>{};
    auto  corrected = std::unordered_set<uint64_t>{};
    auto  checked   = std::optional<uint16_t>{};
    auto  walked    = uint16_t{0};
    auto  stages    = std::vector<atlas::position>{};
    auto  aimed     = std::optional<std::pair<uint16_t, atlas::position>>{};
    auto  reached   = size_t{0};
    auto  glimpsed  = std::optional<size_t>{};
    auto  straight  = false;
    auto  refused   = false;
    auto  fallen    = [&bot]() {
        return bot->state() == fb::model::enum_value::STATE::GHOST;
    };
    auto ghost = fallen();
    if (bot->fast_move().has_value() == false)
        std::ignore = co_await this->synced(bot);
    if (bot->fast_move().value_or(0) != 0)
    {
        try
        {
            std::ignore = co_await bot->first_of({OPTIONS}, *bot->make<game_reqs::update_option>(fb::model::enum_value::OPTION::FAST_MOVE, false), 0s);
        }
        catch (const std::exception&)
        { }
    }
    if (bot->fast_move().value_or(1) != 0)
        co_return event{"FAST_MOVE", bot->map(), bot->position()};

    auto occupant = [&bot, &atlas](uint16_t map, const atlas::position& at, const atlas::position& target) {
        auto result = std::optional<event>{};
        for (auto& [oid, entry] : bot->sight.entries())
        {
            if (entry.position != at || entry.look >= game_bot::sight::ITEM_LOOK)
                continue;

            auto spawns = fb::model::table::npc_spawn->find(map);
            auto npc    = spawns != nullptr && std::any_of(spawns->begin(), spawns->end(), [&at](const auto& spawn) {
                           return spawn.position == at;
                       });
            auto kind   = atlas.mob(map, entry.look, entry.color).has_value() ? "MOB" : npc ? "NPC"
                                                                                            : "CHARACTER";
            result      = event{"OCCUPIED", map, at, kind, oid, target};
            break;
        }
        return result;
    };

    auto wounded = [&bot, &detour]() {
        if (detour.wound > 0 && bot->hp() <= detour.wound)
            return true;

        return detour.wards.empty() == false && std::ranges::any_of(bot->sight.entries(), [&detour](const auto& pair) {
                   auto found = detour.wards.find(pair.second.name);
                   return found != detour.wards.end() && pair.second.percent > 0 && pair.second.percent <= found->second;
               });
    };

    auto threatened = [&bot, &atlas, &detour](uint16_t map) {
        auto result = std::unordered_map<uint64_t, uint32_t>{};
        for (auto& [oid, entry] : bot->sight.entries())
        {
            if (entry.look >= game_bot::sight::ITEM_LOOK)
                continue;

            auto kind = atlas.mob(map, entry.look, entry.color);
            if (kind.has_value() == false || detour.threats.contains(kind.value()) == false || detour.braved.contains(oid))
                continue;

            for (auto direction : {atlas::DIRECTION::TOP, atlas::DIRECTION::RIGHT, atlas::DIRECTION::BOTTOM, atlas::DIRECTION::LEFT})
            {
                result.emplace(atlas::gate(map, atlas::forward(entry.position, direction)), oid);
            }
        }
        return result;
    };

    auto menaced = [&bot, &atlas, &detour](uint16_t map) {
        auto result = std::vector<std::pair<atlas::position, menace>>{};
        for (auto& [oid, entry] : bot->sight.entries())
        {
            if (entry.look >= game_bot::sight::ITEM_LOOK)
                continue;

            auto kind = atlas.mob(map, entry.look, entry.color);
            if (kind.has_value() == false)
                continue;

            auto found = detour.menaces.find(kind.value());
            if (found != detour.menaces.end() && detour.braved.contains(oid) == false)
                result.emplace_back(entry.position, found->second);
        }
        return result;
    };

    auto wooed = [&bot]() {
        auto pact = brain::bound(bot->name());
        return brain::reserved(bot->name()).empty() == false || (pact.has_value() && pact->held);
    };

    while (true)
    {
        auto map  = bot->map();
        auto here = bot->position();
        if (this->active(bot->id) == false)
            co_return event{"INTERRUPTED", map, here};

        if (ghost == false && fallen())
            co_return event{"FELL", map, here};

        if (walked > 0 && wounded())
            co_return event{"HURT", map, here};

        if (wooed())
            co_return event{"COURTED", map, here};

        auto level = bot->level();
        auto plan  = atlas.route(map, here, destination.maps, level, detour.closed, detour.perilous, detour.shunned);
        auto first = checked.has_value() == false;
        if (plan.has_value() == false)
        {
            if (first && detour.leap.has_value())
                co_return co_await this->leap(bot, detour);

            co_return event{"NO_ROUTE", map, here};
        }

        auto final = plan->hops.empty();
        if (final && destination.at.has_value() == false)
            co_return event{"ARRIVED", map, here};

        auto target   = final ? destination.at.value() : plan->hops.front().before;
        auto passage  = final == false && plan->hops.front().passage;
        auto range    = final ? destination.range : passage && detour.sight.has_value() ? static_cast<uint16_t>(std::min(detour.sight->x, detour.sight->y) - 1)
                                                                                        : uint16_t{0};
        auto distance = std::abs(here.x - target.x) + std::abs(here.y - target.y);
        if (final && distance <= range)
            co_return event{"ARRIVED", map, here};

        if (passage && distance <= range)
            co_return event{"PASSAGE", map, target};

        if (checked.has_value() && checked != map)
            co_return event{"HOPPED", map, here};
        checked = map;
        if (first && detour.leap.has_value())
            co_return co_await this->leap(bot, detour);

        auto occupied = std::unordered_set<uint64_t>{};
        for (auto& [_, entry] : bot->sight.entries())
        {
            if (entry.look < game_bot::sight::ITEM_LOOK)
                occupied.insert(atlas::gate(map, entry.position));
        }
        auto zone    = threatened(map);
        auto menaces = menaced(map);
        if (aimed != std::pair{map, target})
        {
            aimed    = std::pair{map, target};
            stages   = atlas.stages(map, here, target);
            reached  = 0;
            glimpsed = std::nullopt;
            straight = false;
        }
        else if (auto found = atlas.staged(map, here, stages, reached); found.has_value())
        {
            reached = found.value();
        }
        auto staging = straight == false && reached + 2 < stages.size();
        if (staging && detour.sight.has_value() && glimpsed != reached && std::abs(here.x - target.x) <= detour.sight->x && std::abs(here.y - target.y) <= detour.sight->y)
        {
            glimpsed  = reached;
            auto seen = atlas.path(map, here, target, range, [&](const atlas::position& at) {
                auto key = atlas::gate(map, at);
                return std::abs(here.x - at.x) > detour.sight->x || std::abs(here.y - at.y) > detour.sight->y || occupied.contains(key) || corrected.contains(key) || detour.avoid.contains(key) ||
                       zone.contains(key);
            });
            straight  = seen.has_value() && seen->empty() == false;
            staging   = straight == false;
        }
        auto goal       = staging ? stages[reached + 1] : target;
        auto reach      = staging ? uint16_t{0} : range;
        auto directions = atlas.path(
            map,
            here,
            goal,
            reach,
            [&](const atlas::position& at) {
                auto key = atlas::gate(map, at);
                return occupied.contains(key) || corrected.contains(key) || detour.avoid.contains(key) || zone.contains(key);
            },
            [&](const atlas::position& at, uint32_t steps) {
                auto toll = 0.0;
                for (auto& [spot, threat] : menaces)
                {
                    auto gap = std::abs(at.x - spot.x) + std::abs(at.y - spot.y);
                    if (gap > 0 && (gap - 1) * threat.lag <= steps)
                        toll += threat.cost;
                }
                return toll;
            });
        if (destination.leeway.has_value() && directions.has_value() && directions->empty() == false)
        {
            auto bare = atlas.path(map, here, goal, reach, [&](const atlas::position& at) {
                return corrected.contains(atlas::gate(map, at));
            });

            if (bare.has_value() && directions->size() > bare->size() + destination.leeway.value())
                directions.reset();
        }

        if (directions.has_value() == false || directions->empty())
        {
            auto open = atlas.path(map, here, goal, reach, [&](const atlas::position& at) {
                auto key = atlas::gate(map, at);
                return corrected.contains(key) || detour.avoid.contains(key) || zone.contains(key);
            });
            auto at   = here;
            for (auto direction : open.value_or(std::vector<atlas::DIRECTION>{}))
            {
                at = atlas::forward(at, direction);
                if (occupied.contains(atlas::gate(map, at)))
                    break;
            }

            auto blocker = at != here ? occupant(map, at, target) : std::nullopt;
            if (blocker.has_value())
                co_return blocker.value();

            auto free = atlas.path(map, here, goal, reach, [&](const atlas::position& at) {
                return corrected.contains(atlas::gate(map, at));
            });
            auto step = here;
            for (auto direction : free.value_or(std::vector<atlas::DIRECTION>{}))
            {
                step       = atlas::forward(step, direction);
                auto key   = atlas::gate(map, step);
                auto found = zone.find(key);
                if (found != zone.end())
                {
                    auto beside = uint32_t{0};
                    auto at     = here;
                    for (auto next : free.value())
                    {
                        at          = atlas::forward(at, next);
                        auto passed = zone.find(atlas::gate(map, at));
                        if (passed != zone.end() && passed->second == found->second)
                            beside++;
                    }
                    co_return event{"THREATENED", map, here, "MOB", found->second, target, beside};
                }

                if (occupied.contains(key))
                {
                    auto standing = occupant(map, step, target);
                    if (standing.has_value())
                        co_return standing.value();
                }
            }
            co_return event{"BLOCKED", map, target};
        }

        auto route = std::vector<atlas::position>{};
        auto at    = here;
        for (auto direction : directions.value())
        {
            at = atlas::forward(at, direction);
            route.push_back(at);
        }
        auto gate = staging == false && final == false && route.back() == target;
        if (route.back() == target && occupied.contains(atlas::gate(map, target)))
        {
            auto blocker = occupant(map, target, target);
            if (blocker.has_value())
                co_return blocker.value();
        }

        auto replan = false;
        for (auto index = size_t{0}; index < route.size() && replan == false; index++)
        {
            if (this->active(bot->id) == false)
                co_return event{"INTERRUPTED", map, bot->position()};

            if (ghost == false && fallen())
                co_return event{"FELL", map, bot->position()};

            if (walked > 0 && wounded())
                co_return event{"HURT", map, bot->position()};

            if (wooed())
                co_return event{"COURTED", map, bot->position()};

            auto from  = bot->position();
            auto next  = route[index];
            auto hop   = gate && index + 1 == route.size();
            auto ahead = threatened(map);
            if (std::any_of(route.begin() + static_cast<std::ptrdiff_t>(index), route.end(), [&map, &ahead](const atlas::position& at) {
                    return ahead.contains(atlas::gate(map, at));
                }))
            {
                replan = true;
                break;
            }
            if (walked == 0 && hop == false && detour.fatal.contains(atlas::gate(map, next)))
                co_return event{"DOOMED", map, next};

            auto step          = std::pair<uint8_t, std::shared_ptr<fb::protocol::header>>{};
            auto failure       = std::string{};
            auto started       = clock::now();
            auto interruptible = bot->interruptible();
            bot->interruptible(false);
            this->act(bot->id, "walk");
            try
            {
                step = co_await bot->first_of({CONFIRM, POSITION, MAP, WORLDS}, *bot->make<game_reqs::move>(directions->at(index), 0, from), STEP_TIMEOUT);
                if (step.first == WORLDS && hop && plan->hops.front().world != atlas::NO_WORLD)
                {
                    auto& world = plan->hops.front();
                    step        = co_await bot->first_of({MAP}, *bot->make<game_reqs::map_world>(world.world, world.world_from, world.world_to), STEP_TIMEOUT);
                }
                else if (step.first == WORLDS)
                {
                    failure = "OFF_ROUTE";
                }
            }
            catch (const std::exception&)
            {
                failure = bot->aborted() ? "TRANSFERRED" : this->active(bot->id) ? "TIMEOUT"
                                                                                 : "INTERRUPTED";
            }
            bot->interruptible(interruptible);

            if (failure == "TIMEOUT" && hop == false)
            {
                std::ignore = co_await this->synced(bot);
                if (corrected.insert(atlas::gate(map, next)).second == false)
                    co_return event{"BLOCKED", map, next};
                replan = true;
            }
            else if (failure.empty() == false)
            {
                co_return event{failure, map, next};
            }
            else if (step.first == CONFIRM)
            {
                bot->set_position(next);
                this->measure(bot->id, "step", std::chrono::duration_cast<std::chrono::milliseconds>(clock::now() - started));
                auto waited = std::chrono::duration_cast<std::chrono::milliseconds>(clock::now() - started);
                if (waited < destination.pace)
                {
                    co_await bot->sleep(destination.pace - waited);
                }
                walked++;
                if (destination.steps != 0 && walked >= destination.steps)
                    co_return event{"ARRIVED", map, next};

                if (staging && atlas.staged(map, next, stages, reached + 1).has_value())
                    replan = true;
            }
            else if (step.first == POSITION)
            {
                if (hop)
                {
                    if (co_await this->unlatch(bot, directions->at(index)) == false && std::exchange(refused, true))
                        co_return event{"DENIED", map, next};
                }
                else if (corrected.insert(atlas::gate(map, next)).second == false)
                {
                    co_return event{"BLOCKED", map, next};
                }

                replan = true;
            }
            else
            {
                try
                {
                    std::ignore = co_await bot->request_by_opcode(
                        POSITION,
                        nullptr,
                        [](const fb::protocol::header&) {
                            return true;
                        },
                        STEP_TIMEOUT);
                }
                catch (const std::exception&)
                {
                    if (bot->aborted())
                        co_return event{"TRANSFERRED", map, next};
                }

                if (hop && bot->map() == map && bot->position() == from)
                    co_return event{"BOUNCED", map, from, "", 0, {}, 0, plan->hops.front().dest};
                else if (visited.insert(map).second == false)
                    co_return event{"LOOP", bot->map(), bot->position()};

                corrected.clear();
                this->measure(bot->id, "hop", std::chrono::duration_cast<std::chrono::milliseconds>(clock::now() - started));
                replan = true;
            }
        }
    }
}
