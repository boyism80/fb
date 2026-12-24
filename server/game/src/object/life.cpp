#include <fb/game/life.h>

#include <fb/encoding.h>
#include <fb/game/character.h>
#include <fb/game/clan.h>
#include <fb/game/map.h>
#include <fb/game/mob.h>
#include <fb/game/server.h>
#include <fb/model/model.h>
#include <random.h>

#include <json/json.h>

#include <array>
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

async::task<void> life::settle_deaths(fb::actor::ref<life> killer, mob_vector dead)
{
    auto groups = std::unordered_map<uint32_t, mob_vector>{};
    for (auto& m : dead)
    {
        if (m == nullptr)
            continue;

        if (m->type() == mob::spawn_type::SUMMONED || m->type() == mob::spawn_type::CLONE)
        {
            std::ignore = co_await this->server.actors.address(m).enter([](mob& target) {
                return target.die();
            });
            continue;
        }

        groups[m->model().id].push_back(m);
    }

    for (auto& [id, mobs] : groups)
    {
        auto hooks = this->server.hooks.mob(id);
        if (hooks != nullptr && hooks->dies.empty() == false)
        {
            std::ignore = co_await this->server.actors.address(mobs.front()).enter([this, id, hooks](mob& front) -> async::task<void> {
                for (auto& func : hooks->dies)
                {
                    auto lua = this->server.lua.open(hooks->path, func);
                    if (!lua)
                        continue;

                    lua->pushobject(front);
                    try
                    {
                        std::ignore = co_await fb::lua::call(std::move(lua), 1);
                    }
                    catch (std::exception& e)
                    {
                        fb::logger::fatal("error in {} of mob {}: {}", func, id, e.what());
                    }
                    catch (...)
                    {
                        fb::logger::fatal("unknown error in {} of mob {}", func, id);
                    }
                }
            });
        }

        try
        {
            std::ignore = co_await killer.enter([id, &mobs](life& rewarded) {
                return rewarded.reward_kill(id, mobs);
            });
        }
        catch (std::exception& e)
        {
            fb::logger::fatal("error in the kill reward of mob {}: {}", id, e.what());
        }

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
    co_await this->settle_wear(settle.worn_characters);
    co_await this->invoke_on_buff_damaged(targets);
    co_await this->invoke_on_mob_damaged(targets);
    co_await this->settle_character_deaths(settle.dead_characters, this->shared_from_this_as<life>());
    if (settle.dead_mobs.empty() == false)
        co_await this->settle_deaths(this->server.actors.address(this->shared_from_this_as<life>()), std::move(settle.dead_mobs));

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
        co_await this->settle_deaths(this->server.actors.address(this->shared_from_this_as<life>()), std::move(settle.dead_mobs));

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

async::task<void> life::settle_wear(const character_vector& worn)
{
    for (auto& ch : worn)
    {
        if (ch == nullptr)
            continue;

        std::ignore = co_await character::container::address(ch).enter([](character& wearer) -> async::task<void> {
            if (wearer.alive() == false)
                co_return;

            for (auto& [parts, equipment] : wearer.items.equipments())
            {
                std::ignore = co_await wearer.items.wear_down(parts, 1);
            }
        });
    }
}

async::task<void> life::invoke_on_buff_damaged(const damage_list& targets)
{
    auto attacker = this->shared_from_this_as<life>();
    for (auto& [target, value] : targets)
    {
        if (target == nullptr)
            continue;

        std::ignore = co_await this->server.actors.address(target).enter([attacker](life& damaged) -> async::task<void> {
            auto hooked = std::vector<std::pair<uint32_t, script_hooks::ptr>>{};
            for (auto& [id, _] : damaged.buffs)
            {
                auto hooks = damaged.server.hooks.spell(id);
                if (hooks != nullptr && hooks->damaged.empty() == false)
                    hooked.push_back({id, hooks});
            }

            for (auto& [id, hooks] : hooked)
            {
                for (auto& func : hooks->damaged)
                {
                    auto buff = damaged.buffs.find(id);
                    if (buff == nullptr)
                        break;

                    auto lua = damaged.server.lua.open(hooks->path, func);
                    if (!lua)
                        continue;

                    lua->pushobject(damaged);
                    lua->pushobject(attacker);
                    lua->pushobject(buff->model());
                    try
                    {
                        std::ignore = co_await fb::lua::call(std::move(lua), 3);
                    }
                    catch (std::exception& e)
                    {
                        fb::logger::warn("error in {} of spell {}: {}", func, id, e.what());
                    }
                    catch (...)
                    {
                        fb::logger::warn("unknown error in {} of spell {}", func, id);
                    }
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

        auto m     = std::static_pointer_cast<mob>(target);
        auto hooks = this->server.hooks.mob(m->model().id);
        if (hooks == nullptr || hooks->damaged.empty())
            continue;

        std::ignore = co_await this->server.actors.address(m).enter([this, &attacker, hooks](mob& damaged) -> async::task<void> {
            for (auto& func : hooks->damaged)
            {
                auto lua = this->server.lua.open(hooks->path, func);
                if (!lua)
                    continue;

                lua->pushobject(damaged);
                lua->pushobject(attacker);
                try
                {
                    std::ignore = co_await fb::lua::call(std::move(lua), 2);
                }
                catch (std::exception& e)
                {
                    fb::logger::warn("error in {} {}: {}", func, damaged.model().id, e.what());
                }
                catch (...)
                {
                    fb::logger::warn("unknown error in {} {}", func, damaged.model().id);
                }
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

    this->action(ACTION::ATTACK, DURATION::ATTACK);
    this->swing_sound();
    co_await this->swing(duration, [this, &victim](const strike_effect& effect) {
        return this->strike_targets(victim, effect);
    });
}

async::task<void> life::swing(DURATION duration, strike_finder finder, float rate)
{
    auto swings = this->buffs.strike().swings;
    auto hits   = uint32_t{0};
    for (auto swing = 0; swing <= swings && this->_map != nullptr; swing++)
    {
        auto effect = this->buffs.strike();
        auto landed = uint32_t{0};
        for (auto& target : finder(effect))
        {
            auto hit = co_await this->strike(target, effect.rate * rate);
            if (hit > 0 && target.facing == FACING::FRONT)
                this->on_hit(target.target);

            landed += hit;
        }

        co_await this->buffs.fade(landed > 0);
        hits += landed;
    }

    this->listener.on_attack(*this, duration);
    co_await this->on_swing(hits);
    co_return;
}

async::task<void> life::on_swing(uint32_t attack_count)
{
    co_return;
}

script_hooks::ptr life::strike_hooks() const
{
    return nullptr;
}

void life::on_hit(const std::shared_ptr<life>& you)
{
    auto hooks = this->strike_hooks();
    if (hooks == nullptr)
        return;

    for (auto& strike : hooks->strikes)
    {
        if (bernoulli(strike.chance) == false)
            continue;

        auto lua = this->server.lua.open(hooks->path, strike.func);
        if (!lua)
            continue;

        lua->pushobject(this);
        lua->pushobject(you);
        fb::lua::run_async(std::move(lua), 2);
    }
}

OBJECT_TYPE life::strike_type() const
{
    if (this->_map != nullptr && this->_map->pk_enabled())
        return OBJECT_TYPE::LIFE;
    else
        return OBJECT_TYPE::MOB;
}

std::vector<life::strike_target> life::strike_targets(const std::shared_ptr<life>& victim, const strike_effect& effect) const
{
    auto type   = this->strike_type();
    auto result = std::vector<strike_target>{};
    auto front  = victim != nullptr ? victim : std::static_pointer_cast<life>(this->forward(type));
    if (front != nullptr)
        result.push_back({front, FACING::FRONT});

    auto direction  = this->direction();
    auto horizontal = direction == DIRECTION::LEFT || direction == DIRECTION::RIGHT;
    if (effect.side)
    {
        auto sides = horizontal ? std::array{DIRECTION::TOP, DIRECTION::BOTTOM} : std::array{DIRECTION::LEFT, DIRECTION::RIGHT};
        for (auto turn : sides)
        {
            auto found = this->side(turn, type);
            if (found != nullptr)
                result.push_back({std::static_pointer_cast<life>(found), FACING::SIDE});
        }
    }

    if (effect.back)
    {
        auto back = DIRECTION::TOP;
        switch (direction)
        {
        case DIRECTION::LEFT:
            back = DIRECTION::RIGHT;
            break;

        case DIRECTION::TOP:
            back = DIRECTION::BOTTOM;
            break;

        case DIRECTION::RIGHT:
            back = DIRECTION::LEFT;
            break;

        default:
            back = DIRECTION::TOP;
            break;
        }

        auto found = this->side(back, type);
        if (found != nullptr)
            result.push_back({std::static_pointer_cast<life>(found), FACING::BACK});
    }

    return result;
}

void life::swing_sound()
{ }

float life::enchant_rate() const
{
    return 1.0f;
}

const character* life::controller() const
{
    return nullptr;
}

async::task<uint32_t> life::strike(const strike_target& target, float rate)
{
    auto& you = *target.target;
    if (this->harmable(you) == false || this->calculate_miss(you, target.facing))
        co_return 0;

    auto size     = you.is(OBJECT_TYPE::MOB) ? static_cast<const mob&>(you).model().size : MOB_SIZE::SMALL;
    auto bonus    = this->damage_rate() / 1000.0 * this->enchant_rate() + this->stat.dam() * fb::model::const_value::attack::DAM_RATE;
    auto critical = this->calculate_critical(you);
    if (target.sound.has_value())
        you.sound(static_cast<SOUND>(target.sound.value()));

    auto opts     = damage_opts{};
    opts.critical = critical;
    opts.rate     = static_cast<float>(rate * bonus);
    co_await this->damage_to({damage_target(target.target, this->normal_attack_damage(size))}, opts);
    co_return 1;
}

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

bool life::active(fb::game::spell& spell, const std::vector<uint16_t>& numbers)
{
    auto& model = spell.model();
    auto  path  = std::format("scripts/spell/{}.lua", model.id);
    auto  func  = "on_cast";

    auto lua = this->server.lua.open(path, func);
    if (!lua)
        return false;

    lua->pushobject(this);
    lua->pushobject(model);
    lua->new_table();
    for (size_t i = 0; i < numbers.size(); i++)
    {
        lua->pushinteger(numbers[i]);
        lua_rawseti(*lua, -2, i + 1);
    }

    fb::lua::run_async(std::move(lua), 3);
    return true;
}

bool life::active(fb::game::spell& spell, fb::game::item& item)
{
    auto& model = spell.model();
    auto  path  = std::format("scripts/spell/{}.lua", model.id);
    auto  func  = "on_cast";

    auto lua = this->server.lua.open(path, func);
    if (!lua)
        return false;

    lua->pushobject(this);
    lua->pushobject(model);
    lua->pushobject(item);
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
    return random(1, 100) <= static_cast<int>(fb::model::const_value::attack::CRITICAL_CHANCE * 100);
}

bool life::calculate_miss(life& you, FACING facing) const
{
    return false;
}

bool life::harmable(const life& you) const
{
    if (you.is(OBJECT_TYPE::MOB))
    {
        auto& target = static_cast<const mob&>(you);
        auto  origin = target.type() == mob::spawn_type::CLONE ? target.owner.here() : nullptr;
        if (origin == nullptr)
            return true;
        else if (origin.get() == this->controller())
            return false;
        else
            return this->harmable(*origin);
    }
    else if (you.is(OBJECT_TYPE::CHARACTER))
    {
        return this->harmable(static_cast<const character&>(you));
    }
    else
    {
        return false;
    }
}

bool life::harmable(const character& you) const
{
    auto source = this->controller();
    if (source == nullptr)
        return true;

    auto map = source->map();
    if (map == nullptr || map->pk_enabled() == false)
        return false;

    if (source->options.enabled(OPTION::PK_PROTECT))
        return false;

    if (this->_map == nullptr || ENUM_IN(this->_map->model().option, MAP_OPTION::SIEGE_CASTLE) == false)
        return true;

    auto& source_clan = source->clan.id();
    auto& target_clan = you.clan.id();
    if (source_clan.has_value() == false || target_clan.has_value() == false)
        return true;

    if (source_clan.value() == target_clan.value())
        return false;

    auto guard = this->server.clans.try_enter_read(source_clan.value());
    return (guard.has_value() && guard->value() != nullptr && guard->value()->is_allied(target_clan.value())) == false;
}

uint64_t life::calculate_damage(uint64_t value, const life& target, bool critical, float rate, bool physical) const
{
    auto def               = static_cast<int>(target.stat.defense());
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
