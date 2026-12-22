#include <fb/game/ai/clone.h>

#include <fb/game/character.h>
#include <fb/game/mob.h>
#include <random.h>

#include <cstdlib>
#include <tuple>

using namespace fb::game;

async::task<bool> clone_ai::execute(mob& mob_obj, const datetime& now)
{
    auto owner = mob_obj.owner.here();
    if (owner == nullptr)
        co_return true;

    if (mob_obj.sight(*owner) == false)
        co_return true;

    auto direction = DIRECTION{};
    if (mob_obj.near_target(owner, direction) == false)
    {
        if (co_await mob_obj.move_step(owner->position()) == false)
            std::ignore = co_await mob_obj.move(DIRECTION(random(0, 3)));
    }
    else
    {
        std::ignore = co_await mob_obj.move(DIRECTION(random(0, 3)));
    }

    co_return true;
}

MOB_ATTACK_TYPE clone_ai::get_type() const
{
    return MOB_ATTACK_TYPE::NONE;
}
