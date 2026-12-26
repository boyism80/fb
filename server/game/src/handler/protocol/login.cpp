#include <fb/game/handler/protocol/login.h>

#include <fb/amqp_route.h>
#include <fb/config.h>
#include <fb/game/handler/amqp/ban.h>
#include <fb/game/server.h>
#include <fb/game/storage.h>
#include <fb/hmac.h>
#include <fb/logger.h>
#include <fb/model/datetime.h>
#include <fb/model/model.h>
#include <fb/transfer_ticket.h>

#include <json/json.h>

#include <algorithm>
#include <chrono>
#include <cstdint>
#include <format>
#include <memory>
#include <optional>
#include <sstream>
#include <stdexcept>
#include <string>
#include <string_view>
#include <tuple>
#include <utility>
#include <vector>

using namespace fb::game;
using table = fb::model::table;

namespace game_reqs = fb::protocol::game::request;

namespace fb::game::handler::protocol {

template <fb::protocol::CLIENT_VERSION V>
login<V>::login(fb::game::server& server) :
    fb::handler::protocol<fb::game::server, game_reqs::login<V>, 1000, 10, true>(server)
{ }

template <fb::protocol::CLIENT_VERSION V>
void login<V>::init_items(const std::vector<internal::Item>& response, character& ch)
{
    for (auto& x : response)
    {
        auto expire_time = std::optional<fb::model::datetime>{};
        if (x.expire_time.has_value())
            expire_time = fb::model::datetime(x.expire_time.value());

        auto item = table::item[x.model].make(this->server, x.count, expire_time);
        if (x.durability.has_value())
            item->durability(x.durability.value());

        if (x.uid.has_value())
            item->uid(x.uid.value());

        item->custom_name(x.custom_name);
        ch.items.load(item, x);
    }
}

template <fb::protocol::CLIENT_VERSION V>
void login<V>::init_achievements(const std::vector<fb::protocol::internal::Achievement>& response, fb::game::character& ch)
{
    for (auto& a : response)
    {
        auto ptr = std::make_shared<fb::game::achievement>(a.model, a.text, a.icon, a.color);
        ch.achievements.insert({a.model, std::move(ptr)});
    }
}

template <fb::protocol::CLIENT_VERSION V>
uint32_t login<V>::world(const game_reqs::login<V>& request) const
{
    if (auto world = fb::config<std::optional<uint32_t>>("world"))
    {
        return world.value();
    }
    else if (request.transfer.has_value())
    {
        // Cross servers serve every world; the world comes from the signed transfer blob.
        return request.transfer->world;
    }
    else
    {
        return 0;
    }
}

template <fb::protocol::CLIENT_VERSION V>
async::task<std::shared_ptr<character>> login<V>::init(const game_reqs::login<V>& request, fb::socket<character>& session)
{
    auto   world = this->world(request);
    auto&& resp  = co_await this->server.http.template get<internal_resp::Init>("internal", std::format("/in-game/init/{}/{}", world, request.id));

    auto maintenance = this->server.maintenance.read([](const maintenance_state& x) {
        return x.home;
    });

    auto in_match = request.match.has_value() && request.match->id != 0;
    if (maintenance.has_value() && maintenance->admits(static_cast<ROLE>(resp.character.role), in_match) == false)
    {
        fb::logger::info("Character {} login refused: maintenance", resp.character.name);
        co_return nullptr;
    }

    auto operates = request.follow.has_value() && (request.follow->type == FOLLOW_TYPE::APPEAR || request.follow->type == FOLLOW_TYPE::SPECTATE);
    if (operates && static_cast<ROLE>(resp.character.role) < ROLE::ADMIN)
    {
        fb::logger::warn("Character {} login refused: only an operator can follow {}", resp.character.name, request.follow->name);
        co_return nullptr;
    }

    auto map        = request.transfer.has_value() ? request.transfer->map : resp.character.map;
    auto position_x = resp.character.position.x;
    auto position_y = resp.character.position.y;
    if (request.transfer != std::nullopt)
    {
        map        = request.transfer.value().map;
        position_x = uint32_t(request.transfer.value().position.x);
        position_y = uint32_t(request.transfer.value().position.y);
    }
    else if (table::map->contains(map) && table::map[map].return_to.has_value())
    {
        auto source_map_id = map;
        auto return_map_id = table::map[map].return_to.value();
        if (this->server.maps.contains(return_map_id) == false)
        {
            fb::logger::fatal("Character {} login failed: return_to map {} does not exist (source map {})", resp.character.name, return_map_id, source_map_id);
            co_return nullptr;
        }

        auto return_map = this->server.maps[return_map_id];
        if (return_map->active == false)
        {
            fb::logger::fatal("Character {} login failed: return_to map {} is not active (source map {})", resp.character.name, return_map_id, source_map_id);
            co_return nullptr;
        }

        auto spawn = return_map->model().spawn_position().value_or(fb::model::point16_t{0, 0});
        map        = return_map_id;
        position_x = spawn.x;
        position_y = spawn.y;
    }

    auto target_map = this->server.maps.find(map);
    if (target_map == nullptr)
    {
        fb::logger::fatal("Character {} login failed: map {} does not exist on this server", resp.character.name, map);
        co_return nullptr;
    }

    // A row whose model this host does not know would be dropped and then deleted by the next save.
    for (auto& x : resp.items)
    {
        if (table::item->contains(x.model) == false)
        {
            fb::logger::fatal("Character {} login failed: item model {} does not exist", resp.character.name, x.model);
            co_return nullptr;
        }
    }

    for (auto& x : resp.spells)
    {
        if (table::spell->contains(x.model) == false)
        {
            fb::logger::fatal("Character {} login failed: spell model {} does not exist", resp.character.name, x.model);
            co_return nullptr;
        }
    }

    for (auto& x : resp.character.buffs)
    {
        if (table::spell->contains(x.model) == false)
        {
            fb::logger::fatal("Character {} login failed: buff model {} does not exist", resp.character.name, x.model);
            co_return nullptr;
        }
    }

    auto socket_ptr     = session.shared_from_this_as<fb::socket<character>>();
    auto params         = character::initial_params{.socket = socket_ptr};
    params.id           = resp.character.id;
    params.world        = resp.character.world != 0 ? resp.character.world : world;
    params.name         = resp.character.name;
    params.birthday     = resp.character.birth;
    params.created_date = fb::model::datetime(resp.character.created_date);
    params.updated_date = fb::model::datetime(resp.character.updated_date);
    if (resp.character.first_login_date.has_value())
        params.first_login_date = std::make_optional(fb::model::datetime(resp.character.first_login_date.value()));
    else
        params.first_login_date = std::nullopt;

    params.role         = static_cast<ROLE>(resp.character.role);
    params.class_type   = static_cast<CLASS>(resp.character.class_type);
    params.promotion    = resp.character.promotion;
    params.color        = resp.character.color;
    params.direction    = static_cast<DIRECTION>(resp.character.direction);
    params.hair         = resp.character.hair;
    params.face         = resp.character.face;
    params.ridable_id   = resp.character.ridable_id;
    params.money        = resp.character.money;
    params.gender       = static_cast<GENDER>(resp.character.gender);
    params.level        = resp.character.level;
    params.exp          = resp.character.exp;
    params.state        = static_cast<STATE>(resp.character.state);
    params.title        = resp.character.title;
    params.armor_color  = resp.character.armor_color;
    params.weapon_color = resp.character.weapon_color;
    params.shield_color = resp.character.shield_color;
    if (resp.character.mimicry.has_value())
    {
        auto const& m     = resp.character.mimicry.value();
        auto        state = m.state.has_value() ? std::optional<STATE>(static_cast<STATE>(m.state.value())) : std::nullopt;
        params.mimicry    = character_appearance<>(static_cast<GENDER>(m.gender),
                                                state,
                                                m.hair,
                                                m.hair_color,
                                                m.weapon,
                                                m.weapon_color,
                                                m.armor,
                                                m.armor_color,
                                                m.shield,
                                                m.shield_color,
                                                m.disguise);
    }
    else
    {
        params.mimicry = std::nullopt;
    }

    params.nation       = static_cast<NATION>(resp.character.nation);
    params.divine_beast = static_cast<DIVINE_BEAST>(resp.character.divine_beast);
    params.super_hide   = resp.option.super_hide;

    params.reputation          = resp.character.reputation;
    params.evaluation          = resp.character.evaluation;
    params.evaluation_playtime = resp.character.evaluation_playtime;
    for (auto& evaluated : resp.character.evaluated_targets)
    {
        params.evaluated_targets.insert_or_assign(evaluated.target, fb::model::datetime(evaluated.evaluated_at));
    }

    params.client_version = request.client_version;
    params.ui_mode        = request.ui_mode;

    auto revive = !fb::config<std::optional<uint32_t>>("world") && params.state == STATE::GHOST;
    if (revive)
        params.state = STATE::NORMAL;

    auto ch      = this->server.template make<character>(params);
    auto thread  = target_map->thread();
    auto builder = thread->template new_builder<fb::actor::ref<character>>();
    builder.func = [this, ch, &resp, revive, thread](auto&) -> async::task<fb::actor::ref<character>> {
        ch->thread(thread);
        ch->home.restore(resp.character.map, fb::model::point16_t{static_cast<uint16_t>(resp.character.position.x), static_cast<uint16_t>(resp.character.position.y)});
        ch->items.deposited(resp.character.deposited_money);
        ch->stat.base_hp(resp.character.base_hp, false);
        ch->stat.hp(revive ? character::revived_hp(resp.character.hp) : resp.character.hp, false);
        ch->stat.base_mp(resp.character.base_mp, false);
        ch->stat.mp(resp.character.mp, false);
        ch->stat.base_str(resp.character.strength, false);
        ch->stat.base_dex(resp.character.dexterity, false);
        ch->stat.base_int(resp.character.intelligence, false);
        ch->stat.base_speed(resp.character.speed, false);

        co_return this->server.actors.spawn(ch, *thread);
    };

    auto me = co_await builder.dispatch();
    session.data(ch, me);

    auto loaded = co_await me.call([&](character&) {
        return this->load(request, resp, ch, target_map, fb::model::point16_t(position_x, position_y));
    });

    if (loaded.value_or(false) == false)
        co_return nullptr;

    co_return ch;
}

template <fb::protocol::CLIENT_VERSION V>
async::task<bool>
login<V>::load(const game_reqs::login<V>& request, const internal_resp::Init& resp, ch_ptr_t ch, std::shared_ptr<fb::game::map> target_map, fb::model::point16_t where)
{
    // Others can reach the character as soon as it is on the map, so the slots are filled before that.
    for (const auto& escrow : resp.escrows)
    {
        ch->items.load(escrow);
    }

    this->init_items(resp.items, *ch);
    ch->whisper_block.load(resp.whisper_blocks, request.from != internal::Service::Login);

    if (request.match.has_value() && request.match->id != 0)
        co_await this->server.matches.join(*ch, request.match->id, request.match->type, request.match->team, request.match->expected, request.match->team_count);

    if (resp.group.has_value())
    {
        auto guard = co_await this->server.groups.enter_write(resp.group.value());
        if (auto& group = guard.value(); group != nullptr)
            std::ignore = ch->group.enter(*group);
    }

    if (resp.clan.has_value())
    {
        auto guard = co_await this->server.clans.enter_write(resp.clan.value());
        if (auto& clan = guard.value(); clan != nullptr && clan->contains(ch->name()))
            ch->clan.id(clan->id());
    }

    if (request.follow.has_value() && request.follow->type == FOLLOW_TYPE::SPECTATE)
        std::ignore = co_await spectate::join(character::container::address(ch), this->server.characters.address(request.follow->name));

    auto closed_match = request.match.has_value() && request.match->id != 0 && ch->matchmaker.session() == nullptr;
    if (ch->map() == nullptr && closed_match == false)
    {
        auto entry    = target_map;
        auto position = std::make_optional(where);
        if (entry->is_instance() == false && entry->model().instance_rule == fb::model::enum_value::INSTANCE_RULE_TYPE::GROUP && ch->group.id().has_value() == false)
        {
            entry    = this->server.maps.find(0);
            position = std::nullopt;
            if (entry == nullptr)
            {
                fb::logger::fatal("Character {} login failed: no group for map {} and map 0 does not exist", resp.character.name, target_map->model().id);
                this->server.matches.leave(*ch);
                co_return false;
            }
        }

        auto placed = co_await ch->map(entry, position);
        if (placed == false)
        {
            this->server.matches.leave(*ch);
            co_return false;
        }
    }

    for (auto& buff : resp.character.buffs)
    {
        auto  spell_table2 = table::spell;
        auto& model        = spell_table2[buff.model];
        std::ignore        = co_await ch->buffs.push_back(model, buff.time);
    }

    ch->group.refresh_portrait();
    std::ignore = co_await this->server.clans.attach(*ch);

    auto inserted = this->server.characters.insert(ch);
    if (inserted == false)
    {
        this->server.matches.leave(*ch);
        fb::logger::fatal("Character {} already exists in server during initial insert - disconnecting duplicate session", ch->name());
        co_return false;
    }

    ch->mail_box.unread_count(resp.mail);
    ch->mail_box.init_system_mails(resp.system_mail_ids);
    this->server.system_mail.join(ch->id);
    ch->items.sync();
    ch->spells.load(resp.spells);
    ch->matchmaker.load(resp.matchmaking_skills);
    this->init_achievements(resp.achievements, *ch);
    ch->quests.load(resp.quests);
    ch->collections.load(resp.collection_unlocks);
    ch->unsettled.load(resp.unsettled_requests);
    // Releasing an entry nobody settles could duplicate a listing the marketplace already made, so it is only reported.
    for (const auto& [escrow_id, money] : ch->items.escrow().entries())
    {
        if (ch->unsettled.find(escrow_id) == nullptr)
            fb::logger::warn("{} escrow {} has no unsettled request (money {})", ch->name(), escrow_id, money);
    }

    ch->storage_box.load(resp.storage_boxes, resp.archived_storage_boxes);
    ch->options.load(resp.option);
    {
        auto entries = std::vector<friend_entry>{};
        entries.reserve(resp.friends.size());
        for (auto& entry : resp.friends)
        {
            entries.push_back(friend_entry{entry.uid, entry.name, entry.mutual});
        }

        ch->friends.load(std::move(entries), resp.friends_revision);
    }

    ch->marriage.restore(resp.marriage);

    ch->init();
    ch->collections.sync();
    ch->update_time(static_cast<uint8_t>(this->server.time().hours()), static_cast<uint8_t>(this->server.time().minutes()));
    auto transfer = request.from != internal::Service::Login;
    if (transfer == false)
    {
        auto msg = this->elapsed_message(resp.character.updated_date);
        if (msg.empty() == false)
            ch->message(msg, MESSAGE_TYPE::STATE);
    }

    auto lua = this->server.lua.open("scripts/interaction.lua", "on_login");
    if (lua)
    {
        lua->pushobject(ch);
        lua->pushboolean(ch->is_first_login());
        lua->pushboolean(transfer);
        fb::lua::run_async(std::move(lua), 3);
    }

    if (transfer == false)
    {
        ch->friends.sync(1);
        // Notify from Init mutual flags. Client may later replace the list;
        // accept that race rather than deferring behind a pending flag.
        if (ch->role() <= ROLE::USER)
        {
            auto message = _TEXT(MESSAGE_FRIEND_LOGIN, ch->name());
            std::ignore  = co_await ch->friends.broadcast(message, MESSAGE_TYPE::NOTIFY, true);
        }
    }

    co_await this->server.system_storage.sync(*ch);
    std::ignore = ch->unsettled.settle();

    ch->update(UPDATE_STATE_LEVEL::ALL);
    if (ch->watching.lock() != nullptr)
        ch->update_internal();

    ch->update_option();
    co_return true;
}

template <fb::protocol::CLIENT_VERSION V>
async::task<bool> login<V>::assert_login(const game_reqs::login<V>& request)
{
    auto world = this->world(request);
    // HTTP completions resume on an IO thread, where thread::sleep cannot run; keep the logic thread to wait on.
    auto thread = this->server.threads.current();
    if (thread == nullptr)
    {
        fb::logger::fatal("Character {} login must start on a logic thread", request.name);
        co_return false;
    }

    // The previous server deletes the session only after its disconnect save; overwriting it would load stale data.
    for (auto attempt = uint32_t{1};; attempt++)
    {
        auto&& resp =
            co_await this->server.http.post("internal",
                                            "/in-game/login",
                                            internal_reqs::Login{world, request.id, request.name, fb::config<uint8_t>("id"), fb::config<std::optional<uint32_t>>("world")});
        switch (static_cast<ERROR_CODE>(resp.error))
        {
        case ERROR_CODE::NONE:
            co_return true;

        case ERROR_CODE::ALREADY_LOGIN:
            if (attempt >= LOGIN_RETRY_COUNT)
            {
                fb::logger::warn("Character {} is still logged in elsewhere after {} attempts", request.name, attempt);
                co_return false;
            }

            co_await thread->switching();
            co_await thread->sleep(LOGIN_RETRY_INTERVAL);
            break;

        case ERROR_CODE::BANNED:
            fb::logger::warn("Character {} is banned: {}", request.name, resp.ban_reason);
            co_return false;

        default:
            fb::logger::fatal("Unknown error: {}", resp.error);
            co_return false;
        }
    }
}

template <fb::protocol::CLIENT_VERSION V>
async::task<void> login<V>::redirect(fb::socket<character>& session, const game_reqs::login<V>& request, std::string ip, uint16_t port, uint8_t host)
{
    auto stream = fb::stream();
    auto writer = fb::stream_writer<big_endian>(stream);
    request.write_parameter(writer);
    co_await this->server.transfer(session, ip, port, internal::Service::Game, this->world(request), host, stream, request.client_version);
}

template <fb::protocol::CLIENT_VERSION V>
async::task<bool> login<V>::follow(fb::socket<character>& session, game_reqs::login<V>& request)
{
    auto type = request.follow->type;
    auto name = request.follow->name;
    if (type == FOLLOW_TYPE::RETURN)
        co_return true;

    auto thread = this->server.threads.current();
    if (thread == nullptr || request.transfer.has_value() == false)
    {
        fb::logger::fatal("Character {} cannot follow {}", request.name, name);
        session.close();
        co_return false;
    }

    auto deadline = std::chrono::steady_clock::now() + (type == FOLLOW_TYPE::SUMMON ? std::chrono::seconds(0) : FOLLOW_TIMEOUT);
    while (session.disconnected() == false)
    {
        auto found = co_await this->server.characters.address(name).call([type](character& target) -> std::optional<std::pair<uint32_t, fb::model::point16_t>> {
            auto map = target.map();
            if (map == nullptr || target.transferring() || target.transferred())
                return std::nullopt;

            auto position = target.position();
            if (type != FOLLOW_TYPE::SPECTATE)
            {
                for (auto direction : {DIRECTION::TOP, DIRECTION::RIGHT, DIRECTION::BOTTOM, DIRECTION::LEFT})
                {
                    auto side = map->step(position, direction);
                    if (side.has_value() && map->movable(target, side.value()))
                    {
                        position = side.value();
                        break;
                    }
                }
            }

            return std::make_pair(map->id, position);
        });

        if (found.has_value() && found->has_value())
        {
            request.transfer->map      = found.value()->first;
            request.transfer->position = found.value()->second;
            co_return true;
        }

        try
        {
            auto&& resp = co_await this->server.http.post("internal", "/in-game/locate", internal_reqs::Locate{this->world(request), request.name, name});
            if (static_cast<ERROR_CODE>(resp.error) == ERROR_CODE::NONE && resp.id != fb::config<uint8_t>("id"))
            {
                co_await this->redirect(session, request, resp.ip, resp.port, resp.id);
                co_return false;
            }
        }
        catch (std::exception& e)
        {
            fb::logger::warn("Character {} could not locate {}: {}", request.name, name, e.what());
        }

        co_await thread->switching();
        if (std::chrono::steady_clock::now() >= deadline)
            co_return co_await this->go_home(session, request);

        co_await thread->sleep(FOLLOW_INTERVAL);
    }

    co_return false;
}

template <fb::protocol::CLIENT_VERSION V>
async::task<bool> login<V>::go_home(fb::socket<character>& session, game_reqs::login<V>& request)
{
    request.follow->type = FOLLOW_TYPE::RETURN;

    auto home = this->server.maps.find(request.transfer->map);
    if (home != nullptr && home->active)
        co_return true;

    try
    {
        if (home == nullptr)
            throw std::runtime_error(std::format("map {} does not exist", request.transfer->map));

        auto   region = static_cast<uint8_t>(home->model().region);
        auto&& resp =
            co_await this->server.http.post("internal", "/in-game/transfer", internal_reqs::Transfer{this->world(request), internal::Service::Game, region, request.name, false});
        if (static_cast<ERROR_CODE>(resp.error) != ERROR_CODE::NONE)
            throw std::runtime_error(std::format("error {}", resp.error));

        co_await this->redirect(session, request, resp.ip, resp.port, resp.id);
    }
    catch (std::exception& e)
    {
        fb::logger::warn("Character {} could not return after following {}: {}", request.name, request.follow->name, e.what());
        session.close();
    }

    co_return false;
}

template <fb::protocol::CLIENT_VERSION V>
async::task<void> login<V>::arrive(character& ch, fb::game::transfer_follow follow)
{
    auto func = std::string();
    switch (follow.type)
    {
    case FOLLOW_TYPE::APPEAR:
        func = "on_appear";
        break;

    case FOLLOW_TYPE::SPECTATE:
        func = "on_spectate";
        break;

    case FOLLOW_TYPE::RETURN:
        func = "on_return";
        break;

    default:
        co_return;
    }

    auto lua = this->server.lua.open("scripts/follow.lua", func);
    if (!lua)
        co_return;

    lua->pushobject(ch);
    lua->pushstring(follow.name);
    lua->pushboolean(ch.watching.lock() != nullptr);
    fb::lua::run_async(std::move(lua), 3);
}

template <fb::protocol::CLIENT_VERSION V>
std::string login<V>::elapsed_message(std::string_view dt)
{
    auto elapsed = this->server.now() - fb::model::datetime(dt);
    if (elapsed.total_milliseconds() < 1000 * 60)
        return std::string();

    auto parts = std::vector<std::string>{};
    if (elapsed.days() > 0)
        parts.push_back(_TEXT(MESSAGE_LOGIN_ELAPSED_DAYS, elapsed.days()));

    if (elapsed.hours() > 0)
        parts.push_back(_TEXT(MESSAGE_LOGIN_ELAPSED_HOURS, elapsed.hours()));

    if (elapsed.minutes() > 0)
        parts.push_back(_TEXT(MESSAGE_LOGIN_ELAPSED_MINUTES, elapsed.minutes()));

    auto separator = _TEXT(MESSAGE_LOGIN_ELAPSED_SEPARATOR);
    auto duration  = std::string{};
    for (const auto& part : parts)
    {
        if (duration.empty() == false)
            duration += separator;

        duration += part;
    }

    return _TEXT(MESSAGE_LOGIN_ELAPSED, duration);
}

template <fb::protocol::CLIENT_VERSION V>
async::task<bool> login<V>::handle(fb::socket<character>& session, game_reqs::login<V>& request)
{
    if (auto current = session.data_ptr(); current != nullptr)
    {
        fb::logger::warn("Login rejected: session already logged in as {}", current->name());
        co_return false;
    }

    auto& ticket       = request.ticket.value();
    auto  expected_tag = fb::transfer_ticket::sign(this->world(request), fb::config<uint8_t>("id"), ticket.signed_bytes.data(), ticket.signed_bytes.size());
    if (fb::constant_time_equal(expected_tag.data(), ticket.tag.data(), fb::transfer_ticket::TAG_SIZE) == false)
    {
        fb::logger::warn("Login rejected: transfer ticket signature mismatch ({})", request.name);
        co_return false;
    }

    auto now = fb::transfer_ticket::now();
    if (uint64_t(now) > uint64_t(ticket.expire) + fb::transfer_ticket::CLOCK_SKEW_SECONDS ||
        uint64_t(ticket.expire) > uint64_t(now) + fb::transfer_ticket::TTL_SECONDS + fb::transfer_ticket::CLOCK_SKEW_SECONDS)
    {
        fb::logger::warn("Login rejected: transfer ticket expired ({}, expire={}, now={})", request.name, ticket.expire, now);
        co_return false;
    }

    if (this->server.transfer_nonces.insert(ticket.nonce) == false)
    {
        fb::logger::warn("Login rejected: transfer ticket replayed ({})", request.name);
        co_return false;
    }

    if (fb::encryption::validate(request.enc_type, request.enc_key, request.key_size) == false)
        co_return false;

    session.encryption(request.enc_type, request.enc_key);
    fb::logger::info("{} has connected.", request.name);

    auto exists = this->server.characters.contains(request.id);
    if (exists)
    {
        fb::logger::fatal("Character {} already exists in server during initial insert - disconnecting duplicate session", request.name);
        co_return false;
    }

    auto delay = fb::config<uint32_t>("delay");
    co_await this->server.sleep(std::chrono::seconds(delay));

    struct pending_login
    {
        fb::game::server&  server;
        const std::string& name;

        ~pending_login()
        {
            this->server.pending_logins.write([this](std::unordered_multiset<std::string>& names) {
                names.erase(names.find(this->name));
            });
        }
    };

    this->server.pending_logins.write([&request](std::unordered_multiset<std::string>& names) {
        names.insert(request.name);
    });

    auto pending = pending_login{this->server, request.name};

    if (request.follow.has_value() && co_await this->follow(session, request) == false)
        co_return true;

    if (co_await this->assert_login(request) == false)
        co_return false;

    // on_disconnected skips a character that has not completed login, so every failure below must log out here.
    auto ch = std::shared_ptr<character>();
    if (session.disconnected() == false)
    {
        try
        {
            ch = co_await this->init(request, session);
        }
        catch (std::exception& e)
        {
            fb::logger::fatal("Character {} login failed: {}", request.name, e.what());
        }
    }

    if (ch == nullptr || session.disconnected() || ch->complete_login() == false)
    {
        if (session.data_ptr() != nullptr)
        {
            std::ignore = co_await this->server.actors.stop(session.actor(), [this](character& loading) {
                return this->server.unload(loading);
            });

            session.data(nullptr);
        }

        try
        {
            auto resp = co_await this->server.http.post("internal", "/in-game/logout", internal_reqs::Logout{this->world(request), request.name, fb::config<uint8_t>("id")});
            if (resp.success == false)
                fb::logger::fatal("Character {} logout after failed login failed: {}", request.name, resp.reason.value_or(""));
        }
        catch (std::exception& e)
        {
            fb::logger::fatal("Character {} logout after failed login failed: {}", request.name, e.what());
        }

        co_return false;
    }

    std::ignore = co_await session.actor().call([this](character& entered) {
        auto log_data              = Json::Value();
        log_data["character_id"]   = static_cast<Json::Int64>(entered.id);
        log_data["character_name"] = entered.name();
        log_data["level"]          = entered.level();
        if (auto map = entered.map(); map != nullptr)
        {
            log_data["map"]        = map->model().id;
            log_data["position_x"] = entered.position().x;
            log_data["position_y"] = entered.position().y;
        }

        this->server.log.write("login", log_data);
    });

    if (request.follow.has_value())
    {
        session.actor().post([this, follow = request.follow.value()](character& entered) {
            return this->arrive(entered, follow);
        });
    }

    auto match_id = request.match.has_value() ? request.match->id : uint64_t{0};
    session.actor().post([match_id](character& entered) -> async::task<void> {
        co_await entered.matchmaker.discard_leftover_ticket();
        if (match_id != 0 && entered.matchmaker.session() == nullptr)
        {
            fb::logger::warn("Character {} reached closed match {}; sending home", entered.name(), match_id);
            entered.message(_TEXT(MESSAGE_MATCH_ALREADY_CLOSED), MESSAGE_TYPE::STATE);
            std::ignore = co_await entered.home.recall();
        }
    });

    try
    {
        auto&& ban = co_await this->server.http.post("internal", "/ban/check", internal_reqs::CheckBan{this->world(request), request.name});
        if (ban.banned)
            co_await this->server.characters.kick_banned(request.name, ban.reason, ban.expire_date);
    }
    catch (std::exception& e)
    {
        fb::logger::warn("Character {} ban check after login failed: {}", request.name, e.what());
    }

    co_return true;
}

template class login<fb::protocol::CLIENT_VERSION::v550>;
template class login<fb::protocol::CLIENT_VERSION::v565>;
template class login<fb::protocol::CLIENT_VERSION::v651>;

} // namespace fb::game::handler::protocol
