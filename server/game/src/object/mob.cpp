#include <fb/game/mob.h>

#include <fb/game/ai.h>
#include <fb/game/ai/clone.h>
#include <fb/game/character.h>
#include <fb/game/map.h>
#include <fb/game/server.h>
#include <fb/thread.h>
#include <random.h>

#include <algorithm>
#include <cmath>
#include <cstdint>
#include <cstdlib>
#include <exception>
#include <format>
#include <limits>
#include <memory>
#include <random>
#include <thread>
#include <tuple>
#include <utility>
#include <vector>

using namespace fb::game;
using table = fb::model::table;

rezen::rezen(server& server, const table_ptr& table, uint32_t parent, uint32_t index, const std::shared_ptr<fb::game::map>& map) :
    _server(server),
    _map(map),
    _table(table),
    _parent(parent),
    _index(index)
{
    this->_respawn_time = this->_server.now();
}

const fb::model::mob_spawn& rezen::model() const
{
    return (*this->_table)[this->_parent][this->_index];
}

const rezen::table_ptr& rezen::table() const
{
    return this->_table;
}

void rezen::table(const table_ptr& value)
{
    this->_table = value;
}

uint32_t rezen::map_id() const
{
    auto map = this->_map.lock();
    return map != nullptr ? map->id : 0;
}

fb::model::timespan rezen::interval() const
{
    auto multiplier = this->_server.rezen_multiplier();
    auto base       = std::chrono::duration<double, std::micro>(std::chrono::microseconds(this->model().rezen));
    return std::chrono::duration_cast<std::chrono::microseconds>(base / (multiplier > 0.0 ? multiplier : 1.0));
}

void rezen::decrease()
{
    auto now = this->_server.now();

    if (!this->_respawn_time.has_value())
        this->_respawn_time = now + this->interval();

    this->_count = std::max(0, this->_count - 1);
}

void rezen::shift(const fb::model::timespan& delta)
{
    if (this->_respawn_time.has_value())
        this->_respawn_time = this->_respawn_time.value() + delta;
}

async::task<void> rezen::spawn(std::thread::id thread_id)
{
    auto map = this->_map.lock();
    if (map == nullptr)
        co_return;

    if (map->active == false)
        co_return;

    if (map->is_active() == false)
        co_return;

    auto thread = this->_server.threads.at(thread_id);
    if (thread == nullptr || thread->id() != thread_id)
        co_return;

    auto now = this->_server.now();
    if (this->model().conditions_met(now) == false)
    {
        co_await this->despawn_all();
        co_return;
    }

    if (!this->_respawn_time.has_value())
        co_return;

    if (now < this->_respawn_time)
        co_return;

    auto& model       = this->model();
    auto  spawn_count = model.count - this->_count;
    if (spawn_count < 1)
    {
        this->_respawn_time.reset();
        co_return;
    }

    // Reservoir-sample up to spawn_count tiles in one pass over the area (end is exclusive):
    // unoccupied tiles are placed first, then mobs overlap on tiles that were walkable before this spawn.
    static thread_local auto random        = std::mt19937(std::random_device{}());
    auto                     width         = std::max(model.end.x - model.begin.x, 1);
    auto                     height        = std::max(model.end.y - model.begin.y, 1);
    auto                     limit         = static_cast<size_t>(spawn_count);
    auto                     vacant        = std::vector<fb::model::point16_t>{};
    auto                     walkable      = std::vector<fb::model::point16_t>{};
    auto                     vacant_seen   = size_t{0};
    auto                     walkable_seen = size_t{0};
    for (int y = 0; y < height; y++)
    {
        for (int x = 0; x < width; x++)
        {
            auto position = fb::model::point16_t(model.begin.x + x, model.begin.y + y);
            if (map->movable(position, [](const auto&) {
                    return false;
                }) == false)
                continue;

            walkable_seen++;
            if (walkable.size() < limit)
                walkable.push_back(position);
            else if (auto i = std::uniform_int_distribution<size_t>(0, walkable_seen - 1)(random); i < limit)
                walkable[i] = position;

            if (map->movable(position, [](const auto&) {
                    return true;
                }) == false)
                continue;

            vacant_seen++;
            if (vacant.size() < limit)
                vacant.push_back(position);
            else if (auto i = std::uniform_int_distribution<size_t>(0, vacant_seen - 1)(random); i < limit)
                vacant[i] = position;
        }
    }

    if (walkable.empty())
    {
        fb::logger::warn("rezen: no walkable tile in spawn area (map={}, mob={})", map->id, model.mob);
        this->_respawn_time = now + this->interval();
        co_return;
    }

    auto mobs = std::vector<std::shared_ptr<fb::game::mob>>();
    for (size_t i = 0; i < limit; i++)
    {
        auto mob = this->_server.make<fb::game::mob>(table::mob[model.mob], mob::initial_params{.alive = true, .rezen = this->weak_from_this()});
        // Paired with decrease() in ~mob.
        this->_count++;

        mob->direction(DIRECTION(std::uniform_int_distribution<int>(0, 3)(random)));
        mob->stat.heal(mob->stat.base_hp());

        auto position = fb::model::point16_t{};
        if (i < vacant.size())
            position = vacant[i];
        else
            position = walkable[std::uniform_int_distribution<size_t>(0, walkable.size() - 1)(random)];

        mob->position(position, true);
        std::ignore = co_await mob->map(map, position, {.notify = false});
        mobs.push_back(mob);
    }

    for (auto& mob : mobs)
    {
        mob->action_time(now);
        mob->hidden(false);
    }

    auto oids = std::vector<uint32_t>();
    for (auto& mob : mobs)
    {
        oids.push_back(mob->oid());
    }

    map->bulk_update(oids);

    this->_respawn_time.reset();
}

async::task<void> rezen::despawn_all()
{
    auto map = this->_map.lock();
    if (map == nullptr)
        co_return;

    auto victims = std::vector<std::shared_ptr<fb::game::mob>>{};
    for (const auto& [_, obj] : map->objects)
    {
        if (obj == nullptr || obj->is(OBJECT_TYPE::MOB) == false)
            continue;

        auto mob = std::static_pointer_cast<fb::game::mob>(obj.shared());
        if (mob->spawn_rezen() != this)
            continue;

        victims.push_back(mob);
    }

    for (auto& mob : victims)
    {
        co_await mob->destroy(DESTROY_TYPE::DEFAULT);
    }
}

void rezen::force_spawn(std::thread::id thread_id)
{
    this->_respawn_time = this->_server.now();
}

mob::mob(fb::game::server& server, const fb::model::mob& model, const initial_params& params) :
    stat(*this),
    life(server, model, stat, params),
    listener(server.listener),
    _action_time(server.now()),
    _rezen(params.rezen),
    _spawn_type(params.spawn),
    owner(params.owner != nullptr ? character::container::address(params.owner->shared_from_this_as<character>()) : fb::actor::ref<character>())
{
    if (this->_spawn_type == spawn_type::CLONE)
        this->_ai_strategy = ai::create_clone();
    else
        this->_ai_strategy = ai::create(model.attack_type);

    this->_hidden = !params.alive;
    if (model.invincible)
        this->invincible(true);

    if (params.alive)
    {
        // Do not notify during construction: server::send uses weak_from_this
        // which throws bad_weak_ptr before make_shared finishes.
        this->stat.hp(this->stat.base_hp(), false);
        this->stat.mp_up(this->stat.base_mp(), nullptr, false);
    }
}

mob::~mob()
{
    if (auto rezen = this->_rezen.lock(); rezen != nullptr)
        rezen->decrease();
}

fb::game::rezen* mob::spawn_rezen() const
{
    return this->_rezen.lock().get();
}

const fb::model::mob& mob::model() const
{
    return fb::model::table::mob[this->_model_id];
}

mob::spawn_type mob::type() const
{
    return this->_spawn_type;
}

void mob::detach_owner()
{
    if (this->owner.expired())
        return;

    auto weak_mob = this->weak_from_this_as<mob>();
    this->owner.post([weak_mob](character& owner) {
        auto mob = weak_mob.lock();
        if (mob != nullptr)
            owner.companions.detach(*mob);
    });
}

bool mob::ready(const fb::model::datetime& now) const
{
    if (this->_action_busy)
        return false;

    if (ENUM_IN(static_cast<CROWD_CONTROL>(this->cc), CROWD_CONTROL::SIGHT))
        return false;

    return now >= this->_action_time + this->model().speed;
}

async::task<void> mob::action(fb::model::datetime now)
{
    if (this->_action_busy)
        co_return;

    if (this->_spawn_type == spawn_type::SUMMONED)
    {
        auto current_owner = this->owner.here();
        if (current_owner == nullptr || !this->sight(*current_owner))
        {
            this->target(nullptr);
            co_return;
        }
    }

    if (ENUM_IN(static_cast<CROWD_CONTROL>(this->cc), CROWD_CONTROL::SIGHT))
        co_return;

    auto& model = this->model();
    if (now < this->_action_time + model.speed)
        co_return;

    // Claim this speed interval before script/AI so idle hooks match model.speed.
    this->_action_time = now;

    auto target = this->target();
    if (target == nullptr)
        this->_target = {};

    auto hooks = this->server.hooks.mob(model.id);
    if (hooks != nullptr)
    {
        auto& path = hooks->path;
        for (auto& idle : hooks->idles)
        {
            if (bernoulli(idle.chance) == false)
                continue;

            auto lua = this->server.lua.open(path, idle.func);
            if (!lua)
                continue;

            lua->pushobject(this);
            if (target != nullptr)
                lua->pushobject(target);
            else
                lua->pushnil();

            if (co_await this->act(std::move(lua), 2) == false)
                co_return;

            now = this->_action_time;
        }
    }

    if (co_await this->cast_skill() == false)
        co_return;

    now = this->_action_time;
    co_await this->AI(now);
}

async::task<bool> mob::act(fb::lua::context::guard lua, int argc)
{
    auto weak          = this->weak_from_this();
    auto path          = std::string(lua->script_path());
    this->_action_busy = true;
    try
    {
        std::ignore = co_await fb::lua::call(std::move(lua), argc);
    }
    catch (std::exception& e)
    {
        fb::logger::warn(e.what());
    }
    catch (...)
    {
        fb::logger::warn("unknown error in {}", path);
    }

    auto shared = weak.lock();
    if (shared == nullptr)
        co_return false;

    this->_action_busy = false;
    this->_action_time = this->server.now();
    auto blinded       = ENUM_IN(static_cast<CROWD_CONTROL>(this->cc), CROWD_CONTROL::SIGHT);
    co_return this->alive() && this->map() != nullptr && this->paralysis() == false && blinded == false;
}

async::task<bool> mob::cast_skill()
{
    auto links  = table::mob_skill.get();
    auto skills = links->find(this->model().id);
    if (skills == nullptr)
        co_return true;

    auto rest   = 100.0;
    auto picked = static_cast<const fb::model::mob_skill*>(nullptr);
    for (auto& skill : *skills)
    {
        if (bernoulli(std::min(1.0, skill.chance / rest)))
        {
            picked = &skill;
            break;
        }

        rest -= skill.chance;
    }

    if (picked == nullptr)
        co_return true;

    auto  models = table::spell;
    auto& spell  = models[picked->spell];
    auto  target = this->target();
    if (spell.type == SPELL_TYPE::TARGET && target == nullptr)
        co_return true;

    auto learned = this->spells.find(spell);
    if (learned == nullptr)
        this->spells.add(spell);
    else if (learned->delay() > 0)
        co_return true;

    auto lua = this->server.lua.open(std::format("scripts/spell/{}.lua", spell.id), "on_cast");
    if (!lua)
        co_return true;

    lua->pushobject(this);
    if (spell.type == SPELL_TYPE::TARGET)
    {
        lua->pushobject(target);
        lua->pushobject(spell);
        co_return co_await this->act(std::move(lua), 3);
    }
    else
    {
        lua->pushobject(spell);
        co_return co_await this->act(std::move(lua), 2);
    }
}

script_hooks::ptr mob::strike_hooks() const
{
    return this->server.hooks.mob(this->model().id);
}

const fb::model::datetime& mob::action_time() const
{
    return this->_action_time;
}

void mob::action_time(const fb::model::datetime& dt)
{
    this->_action_time = dt;
}

std::shared_ptr<life> mob::target() const
{
    auto shared = this->_target.here();
    if (shared == nullptr || this->targetable(*shared) == false)
        return nullptr;

    return shared;
}

void mob::target(std::shared_ptr<life> value)
{
    this->_target = this->server.actors.address(value);
}

std::shared_ptr<life> mob::oblivion() const
{
    return this->_oblivion.here();
}

void mob::oblivion(std::shared_ptr<life> value)
{
    this->_oblivion = this->server.actors.address(value);
}

bool mob::targetable(const life& target) const
{
    if (target.map() != this->map() || target.alive() == false)
        return false;

    if (this->sight(target) == false || target.hidden(*this))
        return false;

    return &target != this->oblivion().get();
}

bool mob::near_target(const std::shared_ptr<fb::game::life>& target, DIRECTION& out) const
{
    if (target == nullptr)
        return false;

    for (int i = 0; i < 4; i++)
    {
        auto direction = DIRECTION(i);
        if (this->side_position(direction) != target->position())
            continue;

        out = direction;
        return true;
    }

    return false;
}

async::task<bool> mob::move_step(const fb::model::point16_t& position)
{
    auto x_axis = random(0, 1) == 1;
    if (x_axis)
    {
        if (this->_position.x > position.x && co_await this->move(DIRECTION::LEFT))
            co_return true;

        if (this->_position.x < position.x && co_await this->move(DIRECTION::RIGHT))
            co_return true;

        if (this->_position.y > position.y && co_await this->move(DIRECTION::TOP))
            co_return true;

        if (this->_position.y < position.y && co_await this->move(DIRECTION::BOTTOM))
            co_return true;
    }
    else
    {
        if (this->_position.y > position.y && co_await this->move(DIRECTION::TOP))
            co_return true;

        if (this->_position.y < position.y && co_await this->move(DIRECTION::BOTTOM))
            co_return true;

        if (this->_position.x > position.x && co_await this->move(DIRECTION::LEFT))
            co_return true;

        if (this->_position.x < position.x && co_await this->move(DIRECTION::RIGHT))
            co_return true;
    }

    co_return false;
}

async::task<void> mob::AI(const fb::model::datetime& now)
{
    if (this->_action_busy)
        co_return;

    // Speed / sight gates are applied in action(); AI only executes the strategy.
    if (this->_ai_strategy)
        co_await this->_ai_strategy->execute(*this, now);
}

bool mob::available() const
{
    return this->alive() && this->_hidden == false;
}

const character* mob::controller() const
{
    return this->owner.here().get();
}

uint64_t mob::normal_attack_damage(MOB_SIZE size) const
{
    auto& model = this->model();
    if (model.damage.max <= model.damage.min)
        return model.damage.max;

    auto difference = model.damage.max - model.damage.min;
    return model.damage.min + random<uint64_t>(0, difference);
}

void mob::kill(DESTROY_TYPE destroy_type)
{
    // Destroy must be awaited by the caller (die / ride).
    life::kill(destroy_type);
}

async::task<void> mob::damage_to(const damage_list& targets)
{
    co_await this->damage_to(targets, damage_opts{});
    co_return;
}

async::task<void> mob::damage_to(const damage_list& targets, const damage_opts& opts)
{
    // Damage is always applied as this mob (not redirected to owner).
    auto settle = this->damage_targets(targets, opts, this->shared_from_this_as<life>());
    co_await this->settle_wear(settle.worn_characters);
    co_await this->settle_character_deaths(settle.dead_characters, this->shared_from_this_as<life>());
    if (settle.dead_mobs.empty())
        co_return;

    auto killer = this->shared_from_this_as<life>();
    if (this->_spawn_type == spawn_type::SUMMONED || this->_spawn_type == spawn_type::CLONE)
    {
        if (auto owner = this->owner.here(); owner != nullptr)
            killer = owner;
    }

    co_await this->settle_deaths(this->server.actors.address(killer), std::move(settle.dead_mobs));
}

async::task<void> mob::drop_model_items(const fb::model::mob& model, const fb::model::point16_t& position, std::vector<uint32_t>& oids)
{
    auto map = this->map();
    if (map == nullptr || model.drop.empty())
        co_return;

    auto  drop_table = table::drop;
    auto& drop       = drop_table[model.drop];
    for (auto& dsl : drop.dsl)
    {
        switch (dsl.header)
        {
        case DSL::item:
        {
            static thread_local auto random           = std::mt19937(std::random_device{}());
            auto                     params           = fb::model::dsl::item(dsl.params);
            auto                     multiplier       = this->server.drop_rate_multiplier();
            auto                     adjusted_percent = std::min(100.0, params.percent * multiplier);
            auto                     rolls            = this->server.drop_count_multiplier();
            auto                     dropped          = std::binomial_distribution<uint32_t>(rolls, std::max(0.0, adjusted_percent) / 100.0)(random);
            if (dropped == 0)
                continue;

            auto& goods = table::item[params.id];
            auto  total = static_cast<uint64_t>(dropped) * std::max<uint64_t>(params.count, 1);
            if (goods.attr(ITEM_ATTRIBUTE::CASH))
            {
                auto item   = this->server.make<fb::game::cash>(total);
                std::ignore = co_await item->map(map, position, {.notify = false});
                oids.push_back(item->oid());
            }
            else
            {
                auto capacity = goods.attr(ITEM_ATTRIBUTE::BUNDLE) ? std::max<uint64_t>(goods.capacity, 1) : 1;
                while (total > 0)
                {
                    auto count  = std::min<uint64_t>({total, capacity, std::numeric_limits<uint16_t>::max()});
                    auto item   = goods.make(this->server, static_cast<uint16_t>(count));
                    std::ignore = co_await item->map(map, position, {.notify = false});
                    oids.push_back(item->oid());
                    total -= count;
                }
            }
        }

        break;
        }
    }
}

async::task<void> mob::drop_held_items(std::vector<uint32_t>& oids)
{
    auto map = this->map();
    if (map == nullptr)
    {
        if (this->_items.empty() == false)
            fb::logger::warn("mob {} lost {} held items: no map to drop them on", this->model().id, this->_items.size());

        this->_items.clear();
        co_return;
    }

    auto& position = this->position();
    for (auto& item : this->_items)
    {
        std::ignore = co_await item->map(map, position, {.notify = false});
        oids.push_back(item->oid());
    }

    this->_items.clear();
}

async::task<void> mob::drop_items()
{
    auto  oids     = std::vector<uint32_t>{};
    auto& model    = this->model();
    auto& position = this->position();
    co_await this->drop_held_items(oids);

    if (this->_spawn_type == spawn_type::NATURAL)
        co_await this->drop_model_items(model, position, oids);

    if (!oids.empty() && this->map() != nullptr)
        this->map()->bulk_update(oids);
}

async::task<void> mob::die()
{
    if (this->_spawn_type == spawn_type::SUMMONED || this->_spawn_type == spawn_type::CLONE)
    {
        this->detach_owner();
    }
    else
    {
        this->listener.on_dead(*this, nullptr);
        co_await this->drop_items();
    }

    this->kill(DESTROY_TYPE::DEAD);
    co_await this->destroy(DESTROY_TYPE::DEAD);
}

async::task<void> mob::teardown(DESTROY_TYPE destroy_type)
{
    // Death settlement drops these first; every other way out (despawn, script destroy, a summon's end) lands here.
    if (this->_items.empty() == false)
    {
        try
        {
            auto oids = std::vector<uint32_t>{};
            co_await this->drop_held_items(oids);
            if (!oids.empty() && this->map() != nullptr)
                this->map()->bulk_update(oids);
        }
        catch (std::exception& e)
        {
            fb::logger::fatal("mob {} lost its items while leaving: {}", this->model().id, e.what());
        }
    }

    if (this->_parts.empty() == false)
    {
        auto linked = this->parts();
        this->_parts.clear();
        for (auto& part : linked)
        {
            if (part == nullptr)
                continue;

            // Parts already in settle (invincible) destroy themselves with their own exp/drop.
            if (part->invincible())
                continue;

            part->kill(destroy_type);
            try
            {
                co_await part->destroy(destroy_type);
            }
            catch (std::exception& e)
            {
                fb::logger::fatal("a part of mob {} failed to leave: {}", this->model().id, e.what());
            }
        }
    }

    if (auto body = this->_body.lock())
        body->unlink_part(*this);

    co_await object::teardown(destroy_type);
}

void mob::assert_thread() const
{
    if (this->_map != nullptr)
        object::assert_thread();
    else
        return;
}

bool mob::is_cardinally_adjacent(const fb::model::point16_t& a, const fb::model::point16_t& b)
{
    auto dx = static_cast<int>(a.x) - static_cast<int>(b.x);
    auto dy = static_cast<int>(a.y) - static_cast<int>(b.y);

    if (dx == 0 && (dy == 1 || dy == -1))
        return true;

    if (dy == 0 && (dx == 1 || dx == -1))
        return true;

    return false;
}

bool mob::is_cover_barrier_cell(const fb::model::point16_t& cell, const fb::model::point16_t& cover_center)
{
    if (cell == cover_center)
        return true;

    return mob::is_cardinally_adjacent(cell, cover_center);
}

bool mob::cover_blocks_move(const fb::game::map& map, const fb::model::point16_t& from, const fb::model::point16_t& to) const
{
    if (map.sectors.loaded() == false)
        return false;

    auto sectors = map.sectors.nears(from);
    for (const auto* sector_ptr : map.sectors.nears(to))
    {
        if (std::find(sectors.begin(), sectors.end(), sector_ptr) == sectors.end())
            sectors.push_back(sector_ptr);
    }

    for (const auto* sector_ptr : sectors)
    {
        for (auto& obj : *sector_ptr)
        {
            if (obj.get() == this || obj->available() == false || obj->is(OBJECT_TYPE::LIFE) == false)
                continue;

            auto life = std::static_pointer_cast<fb::game::life>(obj);
            if (life->cover() == false)
                continue;

            const auto& cover_center = life->position();

            if (mob::is_cardinally_adjacent(from, cover_center))
                return true;

            if (mob::is_cover_barrier_cell(to, cover_center))
                return true;
        }
    }

    return false;
}

async::task<bool> mob::move(DIRECTION direction)
{
    auto map = this->map();
    if (map == nullptr)
        co_return false;

    const auto& from     = this->position();
    const auto  position = this->side_position(direction);

    if (this->cover_blocks_move(*map, from, position))
        co_return false;

    if (co_await fb::game::object::move(direction) == false)
        co_return false;

    co_return true;
}

const std::vector<std::shared_ptr<fb::game::item>>& mob::items() const
{
    return this->_items;
}

bool mob::push_item(std::shared_ptr<fb::game::item> item)
{
    if (this->_items.size() >= CONTAINER_CAPACITY)
        return false;

    this->_items.push_back(item);
    return true;
}

bool mob::hidden() const
{
    return this->_hidden || this->hitbox();
}

bool mob::hidden(const fb::game::object& target) const
{
    return this->hidden();
}

void mob::hidden(bool enabled)
{
    if (this->_hidden == enabled)
        return;

    this->_hidden = enabled;
    if (this->map() == nullptr)
        return;

    if (enabled)
    {
        for (auto& obj : this->nears(OBJECT_TYPE::CHARACTER))
        {
            this->object::hide(*obj);
        }
    }
    else
    {
        for (auto& obj : this->nears(OBJECT_TYPE::CHARACTER))
        {
            this->show(*obj);
        }
    }
}

bool mob::blocks(const fb::game::object& mover) const
{
    return this->hitbox() || object::blocks(mover);
}

bool mob::blocks(ROLE role) const
{
    return this->hitbox() || object::blocks(role);
}

mob::object_ptr mob::hit_target()
{
    if (this->hitbox())
        return this->body();
    else
        return object::hit_target();
}

std::shared_ptr<fb::game::appearance> mob::appearance() const
{
    if (this->_mimicry.has_value())
        return std::make_shared<character_appearance<>>(this->_mimicry.value());

    return this->model().create_appearance();
}

bool mob::portrait() const
{
    return this->_mimicry.has_value() || this->model().appearance.has_value();
}

std::string mob::name() const
{
    if (this->_custom_name.empty() == false)
        return this->_custom_name;

    return object::name();
}

void mob::custom_name(std::string_view value)
{
    this->_custom_name = std::string{value};
}

const std::optional<character_appearance<>>& mob::mimicry() const
{
    return this->_mimicry;
}

void mob::mimicry(std::optional<character_appearance<>> value)
{
    this->_mimicry = std::move(value);
    if (this->map() != nullptr)
        this->update_external();
}

void mob::override_vitals(uint64_t hp, uint64_t mp)
{
    this->_override_hp = hp;
    this->_override_mp = mp;
}

std::optional<uint64_t> mob::override_hp() const
{
    return this->_override_hp;
}

std::optional<uint64_t> mob::override_mp() const
{
    return this->_override_mp;
}

bool mob::add_part(const std::shared_ptr<mob>& part)
{
    if (part == nullptr || part.get() == this)
        return false;

    if (part->body() != nullptr)
        return false;

    if (part->has_parts())
        return false;

    if (this->body() != nullptr)
        return false;

    if (this->_parts_mode == MOB_PARTS_MODE::BODY)
        part->hide();

    part->_body = this->weak_from_this_as<mob>();
    this->_parts.push_back(part);
    return true;
}

mob::parts_vector_t mob::parts() const
{
    auto result = parts_vector_t{};
    result.reserve(this->_parts.size());
    for (auto& weak : this->_parts)
    {
        auto part = weak.lock();
        if (part != nullptr)
            result.push_back(part);
    }

    return result;
}

std::shared_ptr<mob> mob::body() const
{
    return this->_body.lock();
}

bool mob::has_parts() const
{
    return this->_parts.empty() == false;
}

bool mob::hitbox() const
{
    auto body = this->body();
    return body != nullptr && body->parts_mode() == MOB_PARTS_MODE::BODY;
}

bool mob::sums_parts_hp() const
{
    return this->_parts_mode == MOB_PARTS_MODE::PARTS && this->has_parts();
}

void mob::parts_mode(MOB_PARTS_MODE mode)
{
    if (this->_parts_mode == mode)
        return;

    auto parts = this->parts();
    if (mode == MOB_PARTS_MODE::BODY)
    {
        for (auto& part : parts)
        {
            part->hide();
        }
    }

    this->_parts_mode = mode;
    if (mode == MOB_PARTS_MODE::PARTS)
    {
        for (auto& part : parts)
        {
            part->show();
        }
    }
}

MOB_PARTS_MODE mob::parts_mode() const
{
    return this->_parts_mode;
}

uint64_t mob::total_exp() const
{
    return this->model().exp;
}

void mob::unlink_part(mob& part)
{
    auto remaining = this->stat.hp();
    for (auto it = this->_parts.begin(); it != this->_parts.end();)
    {
        auto locked = it->lock();
        if (locked == nullptr || locked.get() == &part)
            it = this->_parts.erase(it);
        else
            ++it;
    }

    if (this->_parts_mode == MOB_PARTS_MODE::PARTS && this->has_parts() == false)
        this->stat.hp(remaining, false);
}

void mob::hit(uint64_t value, const std::shared_ptr<life>& attacker, const damage_opts& opts, damage_settle& settle)
{
    if (opts.shared == false && this->_spawn_type == spawn_type::CLONE)
    {
        auto owner = this->owner.here();
        if (owner != nullptr && owner->companions.share_hit(*this, value, attacker, opts, settle))
            return;
    }

    // Assembly part: PARTS mode settles the part on its own death;
    // BODY mode treats the part as a hitbox (damage already went to body).
    auto body = this->body();
    if (body != nullptr)
    {
        if (body->parts_mode() == MOB_PARTS_MODE::PARTS)
        {
            auto dealt = this->stat.damage(value, attacker, opts.critical, opts.rate, opts.physical, opts.fixed, opts.notify);
            this->notify_damage(attacker, dealt);
            if (dealt > 0)
            {
                body->update_hp(dealt, opts.critical, opts.notify);
                body->notify_damage(attacker, dealt);
            }

            if (this->stat.hp() == 0 && this->invincible() == false)
            {
                this->invincible(true);
                settle.dead_mobs.push_back(this->shared_from_this_as<mob>());
            }
        }
        else
        {
            auto dealt = body->stat.damage(value, attacker, opts.critical, opts.rate, opts.physical, opts.fixed, opts.notify);
            body->notify_damage(attacker, dealt);
        }

        if (body->stat.hp() == 0 && body->invincible() == false)
        {
            body->invincible(true);
            settle.dead_mobs.push_back(body);
        }
    }

    else if (this->sums_parts_hp() == false)
    {
        auto dealt = this->stat.damage(value, attacker, opts.critical, opts.rate, opts.physical, opts.fixed, opts.notify);
        this->notify_damage(attacker, dealt);

        // character::alive() means "not ghost", so death must be detected by HP.
        // Already settling on_mob_kill / on_mob_die — do not re-enter kill flow.
        if (this->stat.hp() == 0 && this->invincible() == false)
        {
            this->invincible(true);
            settle.dead_mobs.push_back(this->shared_from_this_as<mob>());
        }
    }
}

void mob::on_map_entered(fb::game::map& map)
{
    if (this->_spawn_type == spawn_type::SUMMONED)
        map.on_summon_enter();
}

void mob::on_map_left(fb::game::map& map)
{
    if (this->_spawn_type == spawn_type::SUMMONED)
        map.on_summon_leave();
}

void mob::notify_damage(const std::shared_ptr<life>& attacker, uint64_t amount)
{
    if (attacker == nullptr || this->_ai_strategy == nullptr || this->alive() == false)
        return;

    this->_ai_strategy->on_damage(*this, attacker, amount, this->server.now());
}

void mob::provoke(std::shared_ptr<life> target)
{
    if (this->_ai_strategy == nullptr)
    {
        this->target(target);
        return;
    }

    this->_ai_strategy->provoke(*this, target, this->server.now());
}
