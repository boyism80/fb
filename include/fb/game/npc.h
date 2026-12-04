#ifndef __NPC_H__
#define __NPC_H__

#include <fb/game/appearance.h>
#include <fb/game/item.h>

#include <cstdint>
#include <memory>

namespace fb::game {

class character;

class npc : public object
{
public:
    using model_type     = fb::model::npc;
    using appearance_ptr = std::shared_ptr<fb::game::appearance>;

    LUA_PROTOTYPE

private:
    uint16_t _soliloquy_time;

public:
    npc(fb::game::server& server, const fb::model::npc& model);
    npc(const npc& right);
    ~npc();

    const fb::model::npc& model() const override;
    void                  soliloquy();
    void                  assert_thread() const override final;
    appearance_ptr        appearance() const override;
    bool                  portrait() const override;
};

} // namespace fb::game

#endif // !__NPC_H__
