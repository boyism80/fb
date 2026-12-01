#include <fb/game/character.h>

#include <fb/game/map.h>
#include <fb/model/model.h>

#include <cstddef>
#include <format>
#include <memory>
#include <optional>
#include <stdexcept>
#include <utility>
#include <vector>

using namespace fb::game;
using namespace fb::model::enum_value;

character::companions::companions(character& owner) :
    _owner(owner)
{ }

size_t character::companions::index(type value)
{
    auto i = static_cast<size_t>(value);
    if (i >= _count)
        throw std::invalid_argument(std::format("unsupported companion type {}", i));

    return i;
}

character::companions::type character::companions::of(mob::spawn_type value)
{
    switch (value)
    {
    case mob::spawn_type::SUMMONED:
        return type::SUMMON;

    case mob::spawn_type::CLONE:
        return type::CLONE;

    default:
        throw std::invalid_argument("companion type requires SUMMONED or CLONE spawn");
    }
}

mob::spawn_type character::companions::spawn_of(type value)
{
    switch (value)
    {
    case type::SUMMON:
        return mob::spawn_type::SUMMONED;

    case type::CLONE:
        return mob::spawn_type::CLONE;

    default:
        throw std::invalid_argument(std::format("unsupported companion type {}", static_cast<size_t>(value)));
    }
}

character::mob_vector_t& character::companions::at(type value)
{
    return this->_mobs[this->index(value)];
}

const character::mob_vector_t& character::companions::at(type value) const
{
    return this->_mobs[this->index(value)];
}

async::task<std::shared_ptr<fb::game::mob>> character::companions::spawn(const fb::model::mob& model, const fb::model::point16_t& position, std::optional<type> kind, bool notify)
{
    auto map = this->_owner.map();
    if (map == nullptr)
        co_return nullptr;

    if (kind.has_value())
    {
        if (kind.value() == type::SUMMON && map->spawnable_summon() == false)
            co_return nullptr;
    }

    auto spawn_type = kind.has_value() ? this->spawn_of(kind.value()) : mob::spawn_type::NATURAL;
    auto params     = fb::game::mob::initial_params{.alive = true,
                                                    .owner = kind.has_value() ? &this->_owner : nullptr,
                                                    .spawn = spawn_type};
    auto mob        = std::make_shared<fb::game::mob>(this->_owner.server, model, params);

    if (kind == type::CLONE)
    {
        auto hp = this->_owner.stat.hp();
        auto mp = this->_owner.stat.mp();
        mob->override_vitals(hp, mp);
        mob->stat.hp(hp, false);
        mob->stat.mp(mp, false);
        mob->custom_name(this->_owner.name());

        if (this->_owner.mimicry().has_value())
            mob->mimicry(this->_owner.mimicry());
        else
            mob->mimicry(character_appearance<>::from(this->_owner));
    }

    if (co_await mob->map(map, position, {.notify = notify}) == false)
        co_return nullptr;

    if (kind.has_value())
        this->at(kind.value()).push_back(mob);

    co_return mob;
}

const character::mob_vector_t& character::companions::get(type value) const
{
    return this->at(value);
}

bool character::companions::detach(fb::game::mob& mob)
{
    if ((mob.owner == this->_owner) == false)
        return false;

    if (mob.type() != mob::spawn_type::SUMMONED && mob.type() != mob::spawn_type::CLONE)
        return false;

    auto& list = this->at(this->of(mob.type()));
    for (auto it = list.begin(); it != list.end(); ++it)
    {
        if (it->get() == &mob)
        {
            list.erase(it);
            return true;
        }
    }

    return false;
}

async::task<void> character::companions::clear(type value, const fb::game::map* only_map)
{
    auto& list = this->at(value);
    if (list.empty())
        co_return;

    auto pending = std::move(list);
    list.clear();
    for (auto& mob : pending)
    {
        if (mob == nullptr)
            continue;

        if (mob->invincible() || (only_map != nullptr && mob->map().get() != only_map))
        {
            list.push_back(mob);
            continue;
        }

        co_await mob->destroy(DESTROY_TYPE::DEFAULT);
    }
}

async::task<void> character::companions::clear()
{
    for (auto i = size_t{0}; i < _count; ++i)
    {
        co_await this->clear(static_cast<type>(i));
    }
}

void character::companions::echo(type value, const fb::model::spell& model)
{
    if (value != type::CLONE)
        throw std::invalid_argument("echo requires CLONE companions");

    if (model.name == "지옥무영")
        return;

    if (model.type == SPELL_TYPE::INPUT)
        return;

    for (auto& clone : this->at(value))
    {
        if (clone == nullptr || clone->alive() == false)
            continue;

        if (model.type == SPELL_TYPE::TARGET)
        {
            auto front = clone->forward(OBJECT_TYPE::LIFE);
            if (front != nullptr)
                clone->active(model, *front);
        }
        else if (model.type == SPELL_TYPE::NORMAL)
        {
            clone->active(model);
        }
    }
}

bool character::companions::share_hit(life& hit_target, uint64_t value, const std::shared_ptr<life>& attacker, const damage_opts& opts, damage_settle& settle)
{
    auto& clones = this->at(type::CLONE);
    if (clones.empty())
        return false;

    auto members = std::vector<std::shared_ptr<life>>{this->_owner.shared_from_this_as<life>()};
    for (auto& clone : clones)
    {
        if (clone == nullptr || clone->alive() == false || clone->invincible())
            continue;

        members.push_back(clone);
    }

    if (members.size() <= 1)
        return false;

    auto each          = value / members.size();
    auto rem           = value % members.size();
    auto shared_opts   = opts;
    shared_opts.shared = true;
    for (auto& member : members)
    {
        auto portion = each;
        if (member.get() == &hit_target)
            portion += rem;

        if (portion == 0)
            continue;

        member->hit(portion, attacker, shared_opts, settle);
    }

    return true;
}
