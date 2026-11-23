#include <fb/game/protocol/collection.h>
#include <fb/game/server.h>
#include <fb/model/model.h>
#include <fb/protocol/client_version.h>
#include <macro.h>

#include <algorithm>
#include <chrono>
#include <cstdint>
#include <ctime>
#include <list>
#include <memory>
#include <mutex>
#include <optional>
#include <sstream>
#include <string>
#include <string_view>
#include <tuple>
#include <utility>
#include <vector>

using namespace fb::game;

namespace game_resp = fb::protocol::game::response;
namespace game_reqs = fb::protocol::game::request;

void listener_impl::on_message(character& me, std::string_view message, MESSAGE_TYPE type)
{
    me.send(game_resp::message(message, type));
}

void listener_impl::on_option_changed(character& me, OPTION option, bool enabled)
{
    std::stringstream sstream;

    switch (option)
    {
    case OPTION::WHISPER:
        sstream << "귓속말듣기  ";
        break;

    case OPTION::GROUP:
    {
        sstream << "그룹허가    ";
        break;
    }

    case OPTION::ROAR:
        sstream << "외치기듣기  ";
        break;

    case OPTION::NEWS:
        sstream << "소식듣기    ";
        break;

    case OPTION::MAGIC_EFFECT:
        sstream << "마법이펙트  ";
        break;

    case OPTION::WEATHER_EFFECT:
        sstream << "날씨변화    ";
        break;

    case OPTION::FIXED_MOVE:
        sstream << "고정이동    ";
        break;

    case OPTION::TRADE:
        sstream << "교환가능    ";
        break;

    case OPTION::FAST_MOVE:
        sstream << "빠른이동    ";
        break;

    case OPTION::EFFECT_SOUND:
        sstream << "소리듣기    ";
        break;

    case OPTION::PK_PROTECT:
        sstream << "PK보호      ";
        break;

    case OPTION::VISIBLE_HELMET:
        if (me.client_version != fb::protocol::CLIENT_VERSION::v651)
            return;

        sstream << "투구표시    ";
        break;

    default:
        return;
    }

    sstream << ": " << (enabled ? "ON" : "OFF");
    me.message(sstream.str(), MESSAGE_TYPE::STATE);
}

void listener_impl::on_update_option(character& ch)
{
    fb::protocol::visit_client_version(ch.client_version, [&]<fb::protocol::CLIENT_VERSION V> {
        ch.send(game_resp::option<V>(ch));
    });
}

void listener_impl::on_update_map(character&                  ch,
                                  const map&                  map,
                                  const fb::model::point16_t& position,
                                  const fb::model::size8_t&   size,
                                  uint16_t                    crc)
{
    auto stream = this->server.maps.map_update_stream(ch, map, position, size, crc);
    if (stream.has_value())
        ch.send(*stream);
}

void listener_impl::on_update_buff(character& ch, const buffs& buffs)
{
    for (auto& [id, buff] : buffs)
    {
        if (buff->remaining() <= std::chrono::milliseconds::zero())
            continue;

        ch.send(game_resp::spell_buff(*buff));
    }
}

void listener_impl::on_update_internal(character& ch)
{
    fb::protocol::visit_client_version(ch.client_version, [&]<fb::protocol::CLIENT_VERSION V> {
        ch.send(game_resp::internal_info<V>(ch));
    });
}

void listener_impl::on_level_up(character& me)
{
    using cv     = fb::protocol::CLIENT_VERSION;
    auto matches = [](object& o, cv ver) -> bool {
        if (o.is(OBJECT_TYPE::CHARACTER) == false)
            return false;

        return static_cast<character&>(o).client_version == ver;
    };

    this->server.send(me,
                      game_resp::effect_v550(me, 0x02),
                      scope::PIVOT,
                      {.with_me = matches(me, cv::v550), .condition = [matches](object& o) {
                           return matches(o, cv::v550);
                       }});
    this->server.send(me,
                      game_resp::effect_v565(me, 0x02),
                      scope::PIVOT,
                      {.with_me = matches(me, cv::v565), .condition = [matches](object& o) {
                           return matches(o, cv::v565);
                       }});
    this->server.send(me,
                      game_resp::effect_v651(me, 0x02),
                      scope::PIVOT,
                      {.with_me = matches(me, cv::v651), .condition = [matches](object& o) {
                           return matches(o, cv::v651);
                       }});
}

void listener_impl::on_update(character& me, UPDATE_STATE_LEVEL level)
{
    if (level == UPDATE_STATE_LEVEL::CROWD_CONTROL)
        me.send(game_resp::update_cc(me));
    else
    {
        fb::protocol::visit_client_version(me.client_version, [&]<fb::protocol::CLIENT_VERSION V> {
            me.send(game_resp::update_internal<V>(me, level));
        });

        if (ENUM_IN(level, UPDATE_STATE_LEVEL::HP_MP))
        {
            auto include_max = ENUM_IN(level, UPDATE_STATE_LEVEL::BASED);
            this->server.groups.update_hp(me, include_max);
        }
    }
}

async::task<void> listener_impl::on_transfer(character&                  me,
                                             map&                        map,
                                             const fb::model::point16_t& position,
                                             std::string_view            ip,
                                             uint16_t                    port,
                                             const transfer_option&      option)
{
    me.ping_state().enabled = false;

    auto stream = fb::stream();
    auto writer = fb::stream_writer<big_endian>(stream);
    writer.write<uint32_t>(me.id);
    writer.write<std::string>(me.name());

    auto flags = game_reqs::TRANSFER_PARAM::MAP;
    if (option.match.has_value() && option.match->id != 0)
        flags |= game_reqs::TRANSFER_PARAM::MATCH;

    if (me.client_version == fb::protocol::CLIENT_VERSION::v651 && me.ui_mode == fb::protocol::CLIENT_UI_MODE::NEW)
        flags |= game_reqs::TRANSFER_PARAM::UI_MODE;

    writer.write<uint8_t>(static_cast<uint8_t>(flags));
    if (ENUM_IN(flags, game_reqs::TRANSFER_PARAM::MAP))
    {
        writer.write<uint32_t>(me.world());
        writer.write<uint16_t>(map.model().id);
        writer.write<uint16_t>(position.x);
        writer.write<uint16_t>(position.y);
    }

    if (ENUM_IN(flags, game_reqs::TRANSFER_PARAM::MATCH))
    {
        writer.write<uint64_t>(option.match->id);
        writer.write<uint32_t>(option.match->type);
        writer.write<uint32_t>(option.match->team);
        writer.write<uint32_t>(option.match->expected);
        writer.write<uint32_t>(option.match->team_count);
    }

    if (ENUM_IN(flags, game_reqs::TRANSFER_PARAM::UI_MODE))
        writer.write<uint8_t>(static_cast<uint8_t>(me.ui_mode));

    auto socket_ptr = me.socket_ptr();
    if (socket_ptr != nullptr)
        co_await this->server.transfer(*socket_ptr,
                                       ip,
                                       port,
                                       internal::Service::Game,
                                       me.world(),
                                       option.host.value_or(map.model().host),
                                       stream);

    constexpr auto transferred_socket_lifetime = std::chrono::seconds(10);

    auto thread = me.thread();
    if (thread != nullptr)
    {
        auto weak     = me.weak_from_this_as<character>();
        auto detached = async::propagation::scoped_guard{fb::execution_context::detach({})};
        async::awaitable_then(thread->sleep(transferred_socket_lifetime), [weak](auto) {
            auto ch = weak.lock();
            if (ch == nullptr || ch->transferred() == false)
                return;

            auto socket = ch->socket_ptr();
            if (socket != nullptr && socket->is_open())
                socket->close();
        });
    }
}

void listener_impl::on_update_map(character& ch, const fb::game::map& map)
{
    fb::protocol::visit_client_version(ch.client_version, [&]<fb::protocol::CLIENT_VERSION V> {
        ch.send(game_resp::map_config<V>(map));
    });
}

void listener_impl::on_update_bgm(character& ch, uint16_t bgm, uint8_t volume)
{
    ch.send(game_resp::map_bgm(bgm, volume));
}

void listener_impl::on_stop_bgm(character& ch, uint16_t bgm_id)
{
    ch.send(game_resp::map_bgm_stop(bgm_id));
}

void listener_impl::on_update_time(character& ch, uint8_t hours, uint8_t minutes)
{
    ch.send(game_resp::time(hours, minutes));
}

void listener_impl::on_character_init(character& ch)
{
    ch.send(game_resp::init());
}

void listener_impl::on_update_position(character& ch)
{
    ch.send(game_resp::position(ch));
}

void listener_impl::on_move_confirm(character&                  ch,
                                    const fb::model::point16_t& before,
                                    const fb::model::point16_t& viewport,
                                    uint8_t                     walk_queue_slot)
{
    auto thread = ch.thread();
    if (thread == nullptr)
        return;

    fb::protocol::visit_client_version(ch.client_version, [&]<fb::protocol::CLIENT_VERSION V> {
        ch.send(game_resp::move_confirm<V>(ch.direction(), before, viewport, walk_queue_slot));
    });
}

void listener_impl::on_screen_refresh(character& ch)
{
    ch.update_id();
    ch.update_position();
    ch.update(UPDATE_STATE_LEVEL::ALL);

    auto map = ch.map();
    if (map == nullptr)
        return;

    for (auto& obj : ch.sight_in(OBJECT_TYPE::OBJECT))
    {
        obj->show(ch);
    }

    ch.show(ch);
    ch.send(game_resp::direction(ch));
    ch.send(game_resp::screen_refresh_complete());
}

void listener_impl::on_browse_character(character& ch, const character& target)
{
    fb::protocol::visit_client_version(ch.client_version, [&]<fb::protocol::CLIENT_VERSION V> {
        ch.send(game_resp::external_info<V>(target, ch));
    });
}

void listener_impl::on_item_tooltip(character& ch, const item& item, uint16_t position)
{
    fb::protocol::visit_client_version(ch.client_version, [&]<fb::protocol::CLIENT_VERSION V> {
        ch.send(game_resp::item_tip<V>(position, item.tip_message()));
    });
}

async::task<void> listener_impl::on_show_user_list(character& ch)
{
    using user_data = game_resp::user_list::user_data;

    auto viewer  = ch.shared_from_this_as<character>();
    auto entries = co_await this->_user_lists.get(0, [this]() -> async::task<std::vector<user_list_entry>> {
        auto ranked = std::make_shared<std::vector<std::tuple<uint8_t, uint64_t, user_list_entry>>>();
        auto mutex  = std::make_shared<std::mutex>();

        co_await this->server.characters.foreach_async([ranked, mutex](auto& other) -> async::task<void> {
            auto entry = user_list_entry{
                .id         = other->id,
                .role       = other->role(),
                .super_hide = other->super_hide(),
                .nation     = static_cast<uint8_t>(other->nation()),
                .cls        = static_cast<uint8_t>(other->cls()),
                .promotion  = other->promotion(),
                .name       = other->name(),
            };

            {
                auto lock = std::lock_guard(*mutex);
                ranked->emplace_back(other->level(),
                                     other->stat.base_hp() + other->stat.base_mp() * 2,
                                     std::move(entry));
            }

            co_return;
        });

        std::sort(ranked->begin(), ranked->end(), [](const auto& lhs, const auto& rhs) {
            const auto& [lhs_level, lhs_power, lhs_user] = lhs;
            const auto& [rhs_level, rhs_power, rhs_user] = rhs;
            if (lhs_level != rhs_level)
                return lhs_level > rhs_level;
            else if (lhs_power != rhs_power)
                return lhs_power > rhs_power;
            else
                return lhs_user.name < rhs_user.name;
        });

        auto sorted = std::vector<user_list_entry>();
        sorted.reserve(ranked->size());
        for (auto& rank : *ranked)
        {
            sorted.push_back(std::move(std::get<user_list_entry>(rank)));
        }

        co_return sorted;
    });

    if (entries == nullptr)
        co_return;

    auto role  = viewer->role();
    auto users = std::vector<user_data>();
    users.reserve(entries->size());
    for (auto& entry : *entries)
    {
        if (entry.super_hide && entry.role > role)
            continue;

        users.push_back(user_data{
            .nation    = entry.nation,
            .cls       = entry.cls,
            .promotion = entry.promotion,
            .color     = entry.id == viewer->id ? static_cast<uint8_t>(0x88) : static_cast<uint8_t>(0x0F),
            .name      = entry.name,
        });
    }

    viewer->send(game_resp::user_list(std::move(users)));
}

void listener_impl::on_show_bulletin(character& ch)
{
    ch.send(game_resp::bulletin_sections());
}

void listener_impl::on_show_bulletin(character&                          ch,
                                     const fb::model::bulletin&          section,
                                     const std::list<bulletin::article>& articles,
                                     BULLETIN_BUTTON_ENABLE              flag)
{
    ch.send(game_resp::bulletin_articles(section, articles, flag));
}

void listener_impl::on_show_bulletin(character& ch, const bulletin::article& article, BULLETIN_BUTTON_ENABLE flag)
{
    ch.send(game_resp::bulletin_article(article, flag));
}

void listener_impl::on_show_mail_box(character&                            ch,
                                     const std::vector<mail_box::summary>& mails,
                                     MAIL_BUTTON_ENABLE                    flag)
{
    auto dto = std::vector<internal::MailSummary>();
    for (auto& summary : mails)
    {
        dto.push_back(internal::MailSummary{summary.id,
                                            summary.user,
                                            summary.sender,
                                            summary.read,
                                            summary.title,
                                            summary.created_date});
    }

    ch.send(game_resp::bulletin_mails(dto, flag));
}

void listener_impl::on_show_mail_box(character& ch, const mail_box::mail& mail, MAIL_BUTTON_ENABLE flag)
{
    auto dto = internal::Mail{mail.id,
                              mail.user,
                              mail.sender,
                              mail.title,
                              mail.contents,
                              mail.read,
                              mail.created_date,
                              std::nullopt};
    ch.send(game_resp::bulletin_mail(dto, flag));
}

void listener_impl::on_show_bulletin_message(character&            ch,
                                             std::string_view      message,
                                             bool                  success,
                                             BULLETIN_MESSAGE_TYPE action)
{
    ch.send(game_resp::bulletin_message(message, success, action));
}

void listener_impl::on_show_world_map(character& ch, uint32_t id, uint16_t index)
{
    auto use_offset_new =
        ch.client_version == fb::protocol::CLIENT_VERSION::v651 && ch.ui_mode == fb::protocol::CLIENT_UI_MODE::NEW;
    ch.send(game_resp::map_worlds(id, index, use_offset_new));
}

void listener_impl::on_timer(character& ch, uint32_t time, TIMER_TYPE type)
{
    ch.send(fb::protocol::game::response::timer(time, type));
}

void listener_impl::on_weather(character& ch, WEATHER_TYPE weather)
{
    ch.send(fb::protocol::game::response::weather(weather));
}

void listener_impl::on_bright(character& ch, uint8_t value)
{
    this->server.send(ch, game_resp::bright(value), scope::PIVOT);
}

void listener_impl::on_update_id(character& ch)
{
    ch.send(game_resp::id(ch));
}

void listener_impl::on_ping(character& ch, uint32_t token)
{
    ch.send(fb::protocol::game::response::ping(token));
}

void listener_impl::on_save(character& ch)
{
    ch.send(game_resp::save());
}

void listener_impl::on_bulk_update(character& ch, const std::vector<object*>& objects)
{
    fb::protocol::visit_client_version(ch.client_version, [&]<fb::protocol::CLIENT_VERSION V> {
        ch.send(game_resp::update<V>(objects));
    });
}

void listener_impl::on_ad(character& ch, uint32_t width, uint32_t height, std::string_view url, uint8_t time)
{
    ch.send(game_resp::ad(width, height, std::string(url), time));
}

void listener_impl::on_web(character& ch, uint8_t type, std::string_view url, std::string_view message)
{
    fb::protocol::visit_client_version(ch.client_version, [&]<fb::protocol::CLIENT_VERSION V> {
        ch.send(game_resp::web<V>(type, std::string(url), std::string(message)));
    });
}

void listener_impl::on_ui(character& ch, uint8_t screen)
{
    ch.send(game_resp::ui_screen(static_cast<game_resp::UI_SCREEN>(screen)));
}

void listener_impl::on_item_throw_confirm(character& ch, uint8_t slot)
{
    ch.send(game_resp::item_throw_confirm(slot));
}

void listener_impl::on_freeze(character& ch, bool value)
{
    ch.send(game_resp::freeze(value));
}

void listener_impl::on_friends_sync(character& ch, uint8_t enabled)
{
    ch.send(game_resp::friends_sync(enabled));
}

void listener_impl::on_holyday_screen(character&                       ch,
                                      uint8_t                          screen,
                                      uint8_t                          hair,
                                      fb::model::enum_value::DIRECTION direction,
                                      const fb::model::point<uint8_t>& position)
{
    ch.send(game_resp::holyday_screen(screen, hair, direction, position));
}

void listener_impl::on_group_portrait(character& ch, std::vector<game_resp::group_portrait_entry> entries)
{
    if (ch.client_version != fb::protocol::CLIENT_VERSION::v651)
        return;

    if (entries.size() > 255)
        entries.resize(255);

    auto n = static_cast<uint8_t>(entries.size());
    ch.send(game_resp::group_portrait<fb::protocol::CLIENT_VERSION::v651>(2, n, std::move(entries)));
}

void listener_impl::on_group_portrait_hp(character& ch, std::string name, uint32_t cur_hp)
{
    if (ch.client_version != fb::protocol::CLIENT_VERSION::v651)
        return;

    ch.send(game_resp::group_portrait<fb::protocol::CLIENT_VERSION::v651>(std::move(name), cur_hp));
}

void listener_impl::on_collection_list(character& ch)
{
    if (ch.client_version != fb::protocol::CLIENT_VERSION::v651)
        return;

    auto entries = std::vector<game_resp::collection_entry>{};
    for (const auto& group : this->server.meta.groups())
    {
        entries.push_back({group.id, ch.collections.unlocked_count(group.id)});
    }

    ch.send(game_resp::collection<fb::protocol::CLIENT_VERSION::v651>(std::move(entries)));
}

void listener_impl::on_collection_flag(character& ch, uint8_t group_id, uint8_t slot, bool onoff)
{
    if (ch.client_version != fb::protocol::CLIENT_VERSION::v651)
        return;

    ch.send(game_resp::collection<fb::protocol::CLIENT_VERSION::v651>(group_id, slot, onoff));
}

void listener_impl::on_collection_dialog(character& ch, uint8_t group_id)
{
    if (ch.client_version != fb::protocol::CLIENT_VERSION::v651)
        return;

    auto bitmask = ch.collections.bitmask(group_id);
    ch.send(game_resp::collection<fb::protocol::CLIENT_VERSION::v651>(group_id, std::move(bitmask)));
}
