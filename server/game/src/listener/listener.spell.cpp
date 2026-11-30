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
}

void listener_impl::on_spell_remove(life& me, uint8_t index)
{
    me.send(game_resp::spell_remove(me, index));
}

void listener_impl::on_spell_delay(life& me, const spell& spell, uint32_t delay)
{
    auto buff = me.buffs.find(spell.model().id);
    if (buff != nullptr && buff->remaining() >= std::chrono::seconds(1))
        me.send(game_resp::spell_buff(*buff));
    else
        me.send(game_resp::spell_buff(spell.model().name, fb::model::timespan{std::chrono::seconds(delay)}));
}