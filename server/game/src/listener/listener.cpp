#include <fb/game/listener.h>

#include <fb/game/server.h>
#include <fb/protocol/client_version.h>
#include <macro.h>

#include <chrono>
#include <cstdint>
#include <limits>
#include <memory>
#include <optional>
#include <stdexcept>
#include <string_view>

using namespace fb::game;
using namespace fb::model::enum_value;
using table = fb::model::table;

namespace game_resp = fb::protocol::game::response;

listener_impl::listener_impl(fb::game::server& server) :
    server(server),
    _user_lists(server, USER_LIST_TTL)
{ }

bool listener_impl::client_version_is(object& o, fb::protocol::CLIENT_VERSION ver)
{
    if (o.is(OBJECT_TYPE::CHARACTER) == false)
        return false;

    return static_cast<character&>(o).client_version == ver;
}

bool listener_impl::client_match(object& o, fb::protocol::CLIENT_VERSION ver, fb::protocol::CLIENT_UI_MODE ui_mode)
{
    if (o.is(OBJECT_TYPE::CHARACTER) == false)
        return false;

    auto& ch = static_cast<character&>(o);
    if (ch.client_version != ver)
        return false;

    if (ver != fb::protocol::CLIENT_VERSION::v651)
        return true;

    return ch.ui_mode == ui_mode;
}

template <fb::protocol::CLIENT_VERSION Ver>
void listener_impl::send_appearance_pivot(object& obj, const character_appearance<>& app, fb::protocol::CLIENT_UI_MODE ui_mode)
{
    this->server.send(obj,
                      game_resp::show<Ver>(obj.oid(), obj.position(), obj.direction(), HEAD_MARKER::NONE, obj.name(), fb::game::character_appearance<Ver>(app), ui_mode),
                      scope::PIVOT,
                      {.with_me = client_match(obj, Ver, ui_mode), .condition = [ui_mode](object& o) {
                           return client_match(o, Ver, ui_mode);
                       }});
}

void listener_impl::send_object_update_pivot(object& me)
{
    using cv = fb::protocol::CLIENT_VERSION;
    this->server.send(me, game_resp::update_v550(me), scope::PIVOT, {.with_me = client_version_is(me, cv::v550), .condition = [](object& o) {
                                                                         return client_version_is(o, cv::v550);
                                                                     }});
    this->server.send(me, game_resp::update_v565(me), scope::PIVOT, {.with_me = client_version_is(me, cv::v565), .condition = [](object& o) {
                                                                         return client_version_is(o, cv::v565);
                                                                     }});
    this->server.send(me, game_resp::update_v651(me), scope::PIVOT, {.with_me = client_version_is(me, cv::v651), .condition = [](object& o) {
                                                                         return client_version_is(o, cv::v651);
                                                                     }});
}

void listener_impl::send_update_appearance(object& obj, const character_appearance<>& appearance)
{
    using cv = fb::protocol::CLIENT_VERSION;
    using um = fb::protocol::CLIENT_UI_MODE;
    this->send_appearance_pivot<cv::v550>(obj, appearance, um::OLD);
    this->send_appearance_pivot<cv::v565>(obj, appearance, um::OLD);
    this->send_appearance_pivot<cv::v651>(obj, appearance, um::OLD);
    this->send_appearance_pivot<cv::v651>(obj, appearance, um::NEW);
}

void listener_impl::send_update_appearance(object& obj, character& to, const character_appearance<>& appearance)
{
    fb::protocol::visit_client_version(to.client_version, [&]<fb::protocol::CLIENT_VERSION Ver> {
        to.send(game_resp::show<Ver>(obj.oid(), obj.position(), obj.direction(), HEAD_MARKER::NONE, obj.name(), fb::game::character_appearance<Ver>(appearance), to.ui_mode));
    });
}

void listener_impl::send_update_appearance(object& obj, const fb::model::appearance& appearance)
{
    auto armor = appearance.armor.has_value() ? std::optional<uint8_t>(static_cast<uint8_t>(appearance.armor.value())) : std::nullopt;
    auto app   = character_appearance<>(appearance.gender,
                                      std::optional<STATE>(appearance.state),
                                      appearance.hair,
                                      appearance.hair_color,
                                      appearance.weapon,
                                      appearance.weapon_color,
                                      armor,
                                      appearance.armor_color,
                                      appearance.shield,
                                      appearance.shield_color,
                                      appearance.disguise);
    this->send_update_appearance(obj, app);
}

void listener_impl::send_update_appearance(object& obj, character& to, const fb::model::appearance& appearance)
{
    auto armor = appearance.armor.has_value() ? std::optional<uint8_t>(static_cast<uint8_t>(appearance.armor.value())) : std::nullopt;
    auto app   = character_appearance<>(appearance.gender,
                                      std::optional<STATE>(appearance.state),
                                      appearance.hair,
                                      appearance.hair_color,
                                      appearance.weapon,
                                      appearance.weapon_color,
                                      armor,
                                      appearance.armor_color,
                                      appearance.shield,
                                      appearance.shield_color,
                                      appearance.disguise);
    this->send_update_appearance(obj, to, app);
}

void listener_impl::on_create(object& me)
{
    return;
}

void listener_impl::on_destroy(object& me)
{
    return;
}

void listener_impl::on_chat(object& me, std::string_view message, CHAT_TYPE chat_type)
{
    if (me.is(OBJECT_TYPE::ITEM))
        return;

    if (chat_type == CHAT_TYPE::SHOUT)
    {
        this->server.send(me, game_resp::chat(me, message, chat_type), scope::MAP, {.condition = [&me](object& to) {
                              if (to.is(OBJECT_TYPE::CHARACTER) == false)
                                  return false;

                              auto& ch = static_cast<character&>(to);
                              if (ch.sight(me) && me.hidden(ch) == false)
                                  return true;

                              return ch.options.enabled(OPTION::ROAR);
                          }});
    }
    else
    {
        this->server.send(me, game_resp::chat(me, message, chat_type), scope::PIVOT);
    }
}

void listener_impl::on_direction(object& me)
{
    this->server.send(me, game_resp::direction(me), scope::PIVOT);
}

void listener_impl::send_non_character_external(object& me)
{
    switch (me.what())
    {
    case OBJECT_TYPE::NPC:
    {
        auto& npc   = static_cast<fb::game::npc&>(me);
        auto& model = npc.model();
        if (model.appearance.has_value())
        {
            auto  appearance_table = table::appearance;
            auto& app              = appearance_table[model.appearance.value()];
            this->send_update_appearance(npc, app);
        }
        else
        {
            this->send_object_update_pivot(me);
        }
    }

    break;

    case OBJECT_TYPE::MOB:
    {
        auto& mob = static_cast<fb::game::mob&>(me);
        if (mob.mimicry().has_value())
        {
            this->send_update_appearance(mob, mob.mimicry().value());
        }
        else
        {
            auto& model = mob.model();
            if (model.appearance.has_value())
            {
                auto  appearance_table2 = table::appearance;
                auto& app               = appearance_table2[model.appearance.value()];
                this->send_update_appearance(mob, app);
            }
            else
            {
                this->send_object_update_pivot(me);
            }
        }
    }

    break;

    default:
    {
        this->send_object_update_pivot(me);
    }

    break;
    }
}

void listener_impl::send_non_character_external(const std::vector<object*>& objects, character& you)
{
    auto plain = std::vector<object*>();
    for (auto obj : objects)
    {
        if (obj->what() == OBJECT_TYPE::MOB)
        {
            auto& mob = *static_cast<fb::game::mob*>(obj);
            if (mob.mimicry().has_value())
            {
                this->send_update_appearance(mob, you, mob.mimicry().value());
                continue;
            }
        }

        auto appearance = std::optional<uint32_t>();
        if (obj->what() == OBJECT_TYPE::NPC)
            appearance = static_cast<fb::game::npc*>(obj)->model().appearance;
        else if (obj->what() == OBJECT_TYPE::MOB)
            appearance = static_cast<fb::game::mob*>(obj)->model().appearance;

        if (appearance.has_value())
        {
            auto  appearance_table = table::appearance;
            auto& app              = appearance_table[appearance.value()];
            this->send_update_appearance(*obj, you, app);
        }
        else
        {
            plain.push_back(obj);
        }
    }

    if (plain.empty() == false)
    {
        fb::protocol::visit_client_version(you.client_version, [&]<fb::protocol::CLIENT_VERSION Ver> {
            you.send(game_resp::update<Ver>(plain));
        });
    }
}

void listener_impl::on_show(object& me)
{
    if (me.what() == OBJECT_TYPE::CHARACTER)
    {
        auto map = me.map();
        if (map == nullptr)
            return;

        for (auto& obj : map->nears(me.position(), OBJECT_TYPE::CHARACTER))
        {
            if (me.visible(*obj) == false)
                continue;

            auto you = obj.cast<character>();
            fb::protocol::visit_client_version(you->client_version, [&]<fb::protocol::CLIENT_VERSION Ver> {
                you->send(game_resp::show<Ver>(static_cast<character&>(me), *you));
            });
            if (&*you == &me)
                this->send_portrait(*you);
        }
    }
    else
    {
        this->send_non_character_external(me);
    }
}

void listener_impl::on_show(object& me, object& you)
{
    if (you.is(OBJECT_TYPE::CHARACTER) == false)
        return;

    auto& ch = static_cast<character&>(you);
    if (me.what() == OBJECT_TYPE::CHARACTER)
    {
        fb::protocol::visit_client_version(ch.client_version, [&]<fb::protocol::CLIENT_VERSION Ver> {
            ch.send(game_resp::show<Ver>(static_cast<character&>(me), ch));
        });
        if (&ch == &me)
            this->send_portrait(ch);
    }
    else
    {
        this->send_non_character_external({&me}, ch);
    }
}

void listener_impl::on_show(const std::vector<object*>& objects, object& you)
{
    if (you.is(OBJECT_TYPE::CHARACTER) == false)
        return;

    auto& ch     = static_cast<character&>(you);
    auto  others = std::vector<object*>();
    for (auto obj : objects)
    {
        if (obj->what() == OBJECT_TYPE::CHARACTER)
            this->on_show(*obj, you);
        else
            others.push_back(obj);
    }

    this->send_non_character_external(others, ch);
}

void listener_impl::on_update_external(object& me)
{
    if (me.what() == OBJECT_TYPE::CHARACTER)
    {
        auto map = me.map();
        if (map == nullptr)
            return;

        for (auto& obj : map->nears(me.position(), OBJECT_TYPE::CHARACTER))
        {
            if (me.hidden(*obj))
                continue;

            auto you = obj.cast<character>();
            fb::protocol::visit_client_version(you->client_version, [&]<fb::protocol::CLIENT_VERSION Ver> {
                you->send(game_resp::update_external<Ver>(static_cast<character&>(me), *you));
            });
            if (&*you == &me)
                this->send_portrait(*you);
        }
    }
    else
    {
        this->send_non_character_external(me);
    }
}

void listener_impl::on_update_external(object& me, object& you)
{
    if (me.hidden(you))
        return;

    if (you.is(OBJECT_TYPE::CHARACTER) == false)
        return;

    auto& ch = static_cast<character&>(you);
    if (me.what() == OBJECT_TYPE::CHARACTER)
    {
        fb::protocol::visit_client_version(ch.client_version, [&]<fb::protocol::CLIENT_VERSION Ver> {
            ch.send(game_resp::update_external<Ver>(static_cast<character&>(me), ch));
        });
        if (&ch == &me)
            this->send_portrait(ch);
    }
    else
    {
        this->send_non_character_external({&me}, ch);
    }
}

void listener_impl::on_hide(object& me, DESTROY_TYPE destroy_type)
{
    switch (destroy_type)
    {
    case DESTROY_TYPE::DEFAULT:
        this->server.send(me, game_resp::hide(me), scope::PIVOT, {.with_me = false});
        break;

    case DESTROY_TYPE::DEAD:
        if (me.is(OBJECT_TYPE::LIFE) == false)
            throw std::runtime_error("object must be life type");

        this->server.send(me, game_resp::die(static_cast<life&>(me)), scope::PIVOT, {.with_me = false});
        break;
    }
}

void listener_impl::on_hide(object& me, object& you, DESTROY_TYPE destroy_type)
{
    switch (destroy_type)
    {
    case DESTROY_TYPE::DEFAULT:
        you.send(game_resp::hide(me));
        break;

    case DESTROY_TYPE::DEAD:
        if (me.is(OBJECT_TYPE::LIFE) == false)
            throw std::runtime_error("object must be life type");

        you.send(game_resp::die(static_cast<life&>(me)));
        break;
    }
}

void listener_impl::on_move(object& me, const fb::model::point16_t& before)
{
    this->server.send(me, game_resp::move(me, before), scope::PIVOT, {.with_me = false});
}

void listener_impl::on_buff(object& me, buff& buff)
{
    this->send_buff(me, game_resp::spell_buff(buff));
}

void listener_impl::send_buff(object& me, const game_resp::spell_buff& response)
{
    if (me.is(OBJECT_TYPE::CHARACTER) == false)
    {
        me.send(response);
        return;
    }

    auto& ch = static_cast<character&>(me);
    if (ch.watching.lock() == nullptr)
        ch.send(response);

    if (ch.spectate != nullptr)
        ch.spectate->show();
}

void listener_impl::on_unbuff(object& me, buff& buff)
{
    this->send_buff(me, game_resp::spell_buff(fb::model::text(buff.model().name), fb::model::timespan{}));
}

void listener_impl::on_sound(object& me, SOUND sound, const sound_options& options)
{
    this->server.send(me, game_resp::sound(me, sound, options), scope::PIVOT);
}

void listener_impl::on_effect(object& me, uint16_t value, const effect_options& options)
{
    using cv = fb::protocol::CLIENT_VERSION;
    if (value <= std::numeric_limits<uint8_t>::max())
    {
        this->server.send(me, game_resp::effect_v550(me, value, options), scope::PIVOT, {.with_me = client_version_is(me, cv::v550), .condition = [](object& o) {
                                                                                             return client_version_is(o, cv::v550);
                                                                                         }});
        this->server.send(me, game_resp::effect_v565(me, value, options), scope::PIVOT, {.with_me = client_version_is(me, cv::v565), .condition = [](object& o) {
                                                                                             return client_version_is(o, cv::v565);
                                                                                         }});
    }

    this->server.send(me, game_resp::effect_v651(me, value, options), scope::PIVOT, {.with_me = client_version_is(me, cv::v651), .condition = [](object& o) {
                                                                                         return client_version_is(o, cv::v651);
                                                                                     }});
}

void listener_impl::on_map_leave(object& me, const fb::game::map& map)
{
    // Listener only handles packet response - no game logic
}

void listener_impl::on_map_enter(object& me, const fb::game::map& map)
{
    if (me.is(OBJECT_TYPE::CHARACTER) == false)
        return;

    auto& ch = static_cast<character&>(me);
    if (ENUM_IN(map.model().option, MAP_OPTION::BUILD_IN))
        ch.weather(WEATHER_TYPE::NORMAL);
    else
        ch.weather(this->server.weather.current());
}
