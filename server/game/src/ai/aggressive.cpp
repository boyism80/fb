#include <fb/game/ai/aggressive.h>

#include <fb/game/mob.h>
#include <random.h>

#include <cstdlib>
#include <tuple>

using namespace fb::game;

async::task<bool> aggressive_ai::execute(mob& mob_obj, const datetime& now)
{
    if (co_await super::execute(mob_obj, now))
        co_return true;

    auto target = super::select_target(mob_obj, now);
    if (target == nullptr)
    {
        std::ignore = co_await mob_obj.move(DIRECTION(random(0, 3)));
        co_return true;
    }

    co_await super::chase(mob_obj, target, now);
    co_return true;
}

std::shared_ptr<life> aggressive_ai::find_target(mob& mob_obj, const datetime& now)
{
    return super::find_target_in_sight(mob_obj, now);
}

std::shared_ptr<life> aggressive_ai::find_adjacent_target(mob& mob_obj, const datetime& now)
{
    return super::find_target_in_range(mob_obj, now);
}

MOB_ATTACK_TYPE aggressive_ai::get_type() const
{
    return MOB_ATTACK_TYPE::AGGRESSIVE;
}
