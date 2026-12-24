#include <fb/game/server.h>

#include <cstdint>
#include <memory>

using namespace fb::game;

namespace game_resp = fb::protocol::game::response;

void listener_impl::on_action(life& me, ACTION action, DURATION duration, uint8_t sound)
{
    using cv = fb::protocol::CLIENT_VERSION;
    switch (action)
    {
    case ACTION::DRAW:
    case ACTION::RELEASE:
        this->server.send(me, game_resp::action(me, action, duration), scope::PIVOT, {.with_me = client_version_is(me, cv::v651), .condition = [](object& o) {
                                                                                          return client_version_is(o, cv::v651);
                                                                                      }});
        break;

    default:
        this->server.send(me, game_resp::action(me, action, duration), scope::PIVOT);
        break;
    }
}

void listener_impl::on_shoot(character& me)
{
    using cv = fb::protocol::CLIENT_VERSION;
    this->on_action(me, ACTION::RELEASE, DURATION::ATTACK, 0);
    this->server.send(me, game_resp::action(me, ACTION::ATTACK, DURATION::ATTACK), scope::PIVOT, {.with_me = client_version_is(me, cv::v651) == false, .condition = [](object& o) {
                                                                                                      return client_version_is(o, cv::v651) == false;
                                                                                                  }});
}

void listener_impl::on_attack(life& me, DURATION duration)
{
    // Listener only handles packet response - no game logic
}

void listener_impl::on_dead(life& me, std::shared_ptr<object> you)
{
    // Listener only handles packet response - no game logic
}

void listener_impl::on_update_hp(life& me, uint64_t diff, bool critical)
{
    using cv  = fb::protocol::CLIENT_VERSION;
    using HIT = game_resp::update_hp::HIT;
    if (critical)
    {
        this->server.send(me, game_resp::update_hp(me, diff, HIT::CRITICAL_EFFECT), scope::PIVOT, {.with_me = client_version_is(me, cv::v651), .condition = [](object& o) {
                                                                                                       return client_version_is(o, cv::v651);
                                                                                                   }});
        this->server.send(me, game_resp::update_hp(me, diff, HIT::CRITICAL), scope::PIVOT, {.with_me = client_version_is(me, cv::v651) == false, .condition = [](object& o) {
                                                                                                return client_version_is(o, cv::v651) == false;
                                                                                            }});
    }
    else
    {
        this->server.send(me, game_resp::update_hp(me, diff, HIT::NORMAL), scope::PIVOT);
    }
}