#include <fb/game/life.h>

#include <fb/encoding.h>
#include <fb/game/character.h>
#include <fb/game/map.h>
#include <fb/game/mob.h>
#include <fb/game/server.h>
#include <fb/model/model.h>
#include <random.h>

#include <json/json.h>

#include <cstdint>
#include <cstdlib>
#include <exception>
#include <format>
#include <memory>
#include <string_view>
#include <tuple>
#include <unordered_map>
#include <utility>
#include <vector>

using namespace fb::game;

life::life(fb::game::server& server, const fb::model::life& model, fb::game::stat& stat, const initial_params& params) :
    object(server, model, params),
    listener(server.listener),
    stat(stat)
{ }

life::~life()
{ }

const fb::model::life& life::model() const
{
    return fb::model::table::life[this->_model_id];
}

void life::on_init()
{
    this->spells.owner(this->shared_from_this_as<life>());
}

void life::update(UPDATE_STATE_LEVEL value)
{ }

void life::update_hp(uint64_t diff, bool critical, bool notify)
{
    if (!notify)
        return;

    this->listener.on_update_hp(*this, diff, critical);
}

life::batch_update_guard life::batch_update()
{
    return batch_update_guard(*this);
}

life::batch_update_guard::batch_update_guard(life& owner) :
    _owner(owner)
{
    this->_owner._batch_mode     = true;
    this->_owner._pending_update = UPDATE_STATE_LEVEL::MINIMUM;
}

life::batch_update_guard::~batch_update_guard()
{
    this->_owner._batch_mode = false;
    if (this->_owner._pending_update != UPDATE_STATE_LEVEL::MINIMUM)
    {
        auto pending                 = this->_owner._pending_update;
        this->_owner._pending_update = UPDATE_STATE_LEVEL::MINIMUM;
        this->_owner.update(pending);
    }
}

void life::kill(DESTROY_TYPE destroy_type)
{
    this->stat.hp(0, false);
}

void life::handle_death(std::shared_ptr<fb::game::object> killer)
{ }

life::damage_settle life::damage_targets(const damage_list& targets, const damage_opts& opts, std::shared_ptr<life> attacker)
{
    auto settle = damage_settle{};

    for (auto& [target, value] : targets)
    {
        if (target == nullptr)
            continue;

        target->hit(value, attacker, opts, settle);
    }

    return settle;
}

void life::hit(uint64_t value, const std::shared_ptr<life>& attacker, const damage_opts& opts, damage_settle& settle)
{
    this->stat.damage(value, attacker, opts.critical, opts.rate, opts.physical, opts.fixed, opts.notify);
}

async::task<void> life::settle_deaths(mob_vector dead)
{
    auto groups = std::unordered_map<uint32_t, mob_vector>{};
    for (auto& m : dead)
    {
        if (m == nullptr)
            continue;

        if (m->type() == mob::spawn_type::SUMMONED || m->type() == mob::spawn_type::CLONE)
        {
            co_await m->die();
            continue;
        }

        groups[m->model().id].push_back(m);
    }

    for (auto& [id, mobs] : groups)
    {
        std::ignore = co_await this->server.actors.address(mobs.front()).enter([this, id](mob& front) -> async::task<void> {
            auto path = std::format("scripts/mob/{}.lua", id);
            auto func = "on_mob_die";
            auto lua  = this->server.lua.open(path, func);
            if (!lua)
                co_return;

            lua->pushobject(front);
            try
            {
                std::ignore = co_await fb::lua::call(std::move(lua), front.weak_from_this_as<mob>(), 1);
            }
            catch (std::exception& e)
            {
                fb::logger::fatal("error in ON_MOB_DIE_{}: {}", id, e.what());
            }
            catch (...)
            {
                fb::logger::fatal("unknown error in ON_MOB_DIE_{}", id);
            }
        });

        co_await this->reward_kill(id, mobs);
        for (auto& m : mobs)
        {
            std::ignore = co_await this->server.actors.address(m).enter([](mob& target) {
                return target.die();
            });
        }
    }
}

async::task<void> life::reward_kill(uint32_t, const mob_vector&)
{
    co_return;
}

async::task<void> life::damage_to(const damage_list& targets)
{
    co_await this->damage_to(targets, damage_opts{});
    co_return;
}

async::task<void> life::damage_to(const damage_list& targets, const damage_opts& opts)
{
    auto settle = this->damage_targets(targets, opts, this->shared_from_this_as<life>());
    co_await this->invoke_on_buff_damaged(targets);
    co_await this->invoke_on_mob_damaged(targets);
    co_await this->settle_character_deaths(settle.dead_characters, this->shared_from_this_as<life>());
    if (settle.dead_mobs.empty() == false)
        co_await this->settle_deaths(std::move(settle.dead_mobs));

    co_return;
}

async::task<void> life::damage(uint64_t value, const damage_opts& opts)
{
    auto settle = this->damage_targets(
        {
            {this->shared_from_this_as<life>(), value}
    },
        opts,
        nullptr);
    co_await this->settle_character_deaths(settle.dead_characters, nullptr);
    if (settle.dead_mobs.empty() == false)
        co_await this->settle_deaths(std::move(settle.dead_mobs));

    co_return;
}

async::task<void> life::settle_character_deaths(const character_vector& dead, std::shared_ptr<life> killer)
{
    for (auto& ch : dead)
    {
        if (ch == nullptr)
            continue;

        std::ignore = co_await character::container::address(ch).enter([&killer](character& victim) -> async::task<void> {
            // HP already zero from damage; skip if already settled as ghost.
            if (victim.stat.hp() != 0)
                co_return;

            if (victim.state() == STATE::GHOST || victim.settling_death())
                co_return;

            // settle_death awaits penalty on this map thread, then detaches death_warp.
            // Do not co_await map() here — that would migrate this damage coroutine
            // onto the victim's destination map thread.
            co_await victim.settle_death(killer);
        });
    }
}

async::task<void> life::invoke_on_buff_damaged(const damage_list& targets)
{
    auto attacker = this->shared_from_this_as<life>();
    for (auto& [target, value] : targets)
    {
        if (target == nullptr || target->buffs.size() == 0)
            continue;

        std::ignore = co_await this->server.actors.address(target).enter([attacker](life& damaged) -> async::task<void> {
            auto ids = std::vector<uint32_t>{};
            for (auto& [id, _] : damaged.buffs)
                ids.push_back(id);

            for (auto id : ids)
            {
                auto buff = damaged.buffs.find(id);
                if (buff == nullptr)
                    continue;

                auto lua = damaged.server.lua.open(std::format("scripts/spell/{}.lua", id), "on_damaged");
                if (!lua)
                    continue;

                lua->pushobject(damaged);
                lua->pushobject(attacker);
                lua->pushobject(buff->model());
                try
                {
                    std::ignore = co_await fb::lua::call(std::move(lua), damaged.weak_from_this_as<life>(), 3);
                }
                catch (std::exception& e)
                {
                    fb::logger::warn("error in on_damaged {}: {}", id, e.what());
                }
                catch (...)
                {
                    fb::logger::warn("unknown error in on_damaged {}", id);
                }
            }
        });
    }
}

async::task<void> life::invoke_on_mob_damaged(const damage_list& targets)
{
    auto attacker = this->shared_from_this_as<life>();
    for (auto& [target, value] : targets)
    {
        if (target == nullptr || target->is(OBJECT_TYPE::MOB) == false)
            continue;

        auto m      = std::static_pointer_cast<mob>(target);
        std::ignore = co_await this->server.actors.address(m).enter([this, &attacker](mob& damaged) -> async::task<void> {
            auto lua = this->server.lua.open(std::format("scripts/mob/{}.lua", damaged.model().id), "on_mob_damaged");
            if (!lua)
                co_return;

            lua->pushobject(damaged);
            lua->pushobject(attacker);
            try
            {
                std::ignore = co_await fb::lua::call(std::move(lua), damaged.weak_from_this_as<mob>(), 2);
            }
            catch (std::exception& e)
            {
                fb::logger::warn("error in on_mob_damaged {}: {}", damaged.model().id, e.what());
            }
            catch (...)
            {
                fb::logger::warn("unknown error in on_mob_damaged {}", damaged.model().id);
            }
        });
    }
}

async::task<void> life::attack(DURATION duration, std::shared_ptr<life> victim)
{
    if (this->_map == nullptr)
        co_return;

    if (this->alive() == false)
        co_return;

    // Execute attack interaction script and get attack count
    uint32_t attack_count = 0;
    auto     lua          = this->server.lua.open("scripts/interaction.lua", "on_attack");
    if (lua)
    {
        lua->pushobject(*this);
        lua->pushboolean(false);
        if (victim != nullptr)
            lua->pushobject(victim);
        else
            lua->pushnil();

        auto results = co_await fb::lua::call(std::move(lua), this->weak_from_this_as<life>(), 3);
        if (results.empty() == false)
            attack_count = static_cast<uint32_t>(results.front().integer());
    }

    // Call listener for packet response
    this->listener.on_attack(*this, duration);
    this->on_swing(attack_count);
    co_return;
}

void life::on_swing(uint32_t attack_count)
{ }

uint64_t life::exp() const
{
    return this->model().exp;
}

bool life::alive() const
{
    return this->stat.hp() != 0;
}

bool life::active(fb::game::spell& spell, std::string_view message)
{
    auto& model = spell.model();
    auto  path  = std::format("scripts/spell/{}.lua", model.id);
    auto  func  = "on_cast";

    auto lua = this->server.lua.open(path, func);
    if (!lua)
        return false;

    if (spell.model().type != SPELL_TYPE::INPUT)
        return false;

    lua->pushobject(this);
    lua->pushobject(spell.model());
    lua->pushstring(message);
    fb::lua::run_async(std::move(lua), 3);
    return true;
}

bool life::active(fb::game::spell& spell, uint32_t oid)
{
    if (this->_map == nullptr)
        return false;

    auto to = this->_map->objects[oid];
    if (to == nullptr)
        return false;

    return this->active(spell, *to);
}

bool life::active(fb::game::spell& spell, fb::game::object& to)
{
    auto& model = spell.model();
    auto  path  = std::format("scripts/spell/{}.lua", model.id);
    auto  func  = "on_cast";

    auto lua = this->server.lua.open(path, func);
    if (!lua)
        return false;

    if (spell.model().type != SPELL_TYPE::TARGET)
        return false;

    auto map = this->map();
    if (map == nullptr)
        return false;

    if (to.map() != this->map())
        return false;

    if (this->sight(to) == false || to.hidden(*this))
        return true;

    lua->pushobject(this);
    lua->pushobject(&to);
    lua->pushobject(spell.model());
    fb::lua::run_async(std::move(lua), 3);
    return true;
}

bool life::active(fb::game::spell& spell)
{
    auto& model = spell.model();
    auto  path  = std::format("scripts/spell/{}.lua", model.id);
    auto  func  = "on_cast";

    auto lua = this->server.lua.open(path, func);
    if (!lua)
        return false;

    if (spell.model().type != SPELL_TYPE::NORMAL)
        return false;

    lua->pushobject(this);
    lua->pushobject(spell.model());
    fb::lua::run_async(std::move(lua), 2);
    return true;
}

bool life::active(const fb::model::spell& model)
{
    auto path = std::format("scripts/spell/{}.lua", model.id);
    auto func = "on_cast";

    auto lua = this->server.lua.open(path, func);
    if (!lua)
        return false;

    if (model.type != SPELL_TYPE::NORMAL)
        return false;

    lua->pushobject(this);
    lua->pushobject(model);
    fb::lua::run_async(std::move(lua), 2);
    return true;
}

bool life::active(const fb::model::spell& model, fb::game::object& to)
{
    auto path = std::format("scripts/spell/{}.lua", model.id);
    auto func = "on_cast";

    auto lua = this->server.lua.open(path, func);
    if (!lua)
        return false;

    if (model.type != SPELL_TYPE::TARGET)
        return false;

    auto map = this->map();
    if (map == nullptr)
        return false;

    if (to.map() != this->map())
        return false;

    if (this->sight(to) == false || to.hidden(*this))
        return true;

    lua->pushobject(this);
    lua->pushobject(&to);
    lua->pushobject(model);
    fb::lua::run_async(std::move(lua), 3);
    return true;
}

void life::action(ACTION action, DURATION duration, uint8_t sound)
{
    this->listener.on_action(*this, action, duration, sound);
}

bool life::calculate_critical(life& you) const
{
    return random(0, 99) < 20;
}

bool life::calculate_miss(life& you) const
{
#if defined DEBUG || defined _DEBUG
    return false;
#else
    return random(0, 2) == 0;
#endif
}

uint64_t life::calculate_damage(uint64_t value, const life& target, bool critical, float rate, bool physical) const
{
    auto def               = physical ? static_cast<int>(target.stat.phydef()) : -static_cast<int>(target.stat.magdef());
    auto n                 = (100 - def) / 10;
    auto defensive_percent = -125 + (n * (2 * 14.75f - (n - 1) / 2.0f)) / 2.0f;
    auto damage            = value - static_cast<uint64_t>(defensive_percent * (value / 100.0f));

    auto resist = physical ? target.stat.resist(fb::model::enum_value::RESIST::PHYSICAL) : target.stat.resist(fb::model::enum_value::RESIST::MAGIC);
    damage      = static_cast<uint64_t>(damage * (1.0f - resist));

    if (physical && target.direction() == this->direction())
        rate *= 2.0f;

    if (critical)
        rate *= 2.0f;

    rate /= (target.damage_derate() / 1000.0f);
    return static_cast<uint64_t>(damage * rate);
}

uint32_t life::damage_rate() const
{
    return this->_damage_rate;
}

void life::damage_rate(uint32_t value)
{
    this->_damage_rate = value;
}

uint32_t life::skill_damage_rate() const
{
    return this->_skill_damage_rate;
}

void life::skill_damage_rate(uint32_t value)
{
    this->_skill_damage_rate = value;
}

uint32_t life::damage_derate() const
{
    return this->_damage_derate;
}

void life::damage_derate(uint32_t value)
{
    this->_damage_derate = value;
}

void life::paralysis(bool value)
{
    this->_paralysis = value;
}

bool life::paralysis() const
{
    return this->_paralysis;
}

void life::invincible(bool value)
{
    this->_invincible = value;
}

bool life::invincible() const
{
    return this->_invincible;
}

void life::cover(bool value)
{
    this->_cover = value;
}

bool life::cover() const
{
    return this->_cover;
}

void life::delirious(bool value)
{
    this->_delirious = value;
}

bool life::delirious() const
{
    return this->_delirious;
}

void life::confused(bool value)
{
    this->_confused = value;
}

bool life::confused() const
{
    return this->_confused;
}

void life::chat(std::string_view message, CHAT_TYPE chat_type, bool decorate)
{
    if (this->_delirious)
        object::chat(fb::delirious(message), chat_type, decorate);
    else
        object::chat(message, chat_type, decorate);
}
