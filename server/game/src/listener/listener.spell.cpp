#include <fb/game/server.h>
#include <fb/game/spell.h>

#include <chrono>
#include <cstdint>

using namespace fb::game;

namespace game_resp = fb::protocol::game::response;

void listener_impl::on_spell_update(life& me, uint8_t index)
{
    if (me.is(OBJECT_TYPE::CHARACTER) == false)
        return;

    auto& ch = static_cast<character&>(me);
    fb::protocol::visit_client_version(ch.client_version, [&]<fb::protocol::CLIENT_VERSION V> {
        ch.send(game_resp::spell_update<V>(me, index));
    });

    auto spell = me.spells.at(index);
    if (spell != nullptr && spell->delay() > 0)
        this->on_spell_delay(me, *spell);
}

void listener_impl::on_spell_delay(life& me, spell& spell)
{
    if (client_version_is(me, fb::protocol::CLIENT_VERSION::v651) == false)
        return;

    for (uint8_t i = 0; i < CONTAINER_CAPACITY; i++)
    {
        if (me.spells.at(i).get() == &spell)
        {
            me.send(game_resp::spell_cooldown<fb::protocol::CLIENT_VERSION::v651>(i, spell.delay()));
            break;
        }
    }
}

void listener_impl::on_spell_remove(life& me, uint8_t index)
{
    me.send(game_resp::spell_remove(me, index));
}