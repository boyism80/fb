#ifndef __CLONE_AI_H__
#define __CLONE_AI_H__

#include <fb/game/ai.h>
#include <fb/game/mob.h>

namespace fb::game {

class clone_ai : public ai
{
private:
    using datetime = fb::model::datetime;

public:
    // clang-format off
    [[nodiscard]] async::task<bool> execute(mob& mob_obj, const datetime& now) override;
    MOB_ATTACK_TYPE                 get_type() const override;
    // clang-format on
};

} // namespace fb::game

#endif // !__CLONE_AI_H__
