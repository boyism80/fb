#include <fb/game/character.h>

#include <fb/amqp_route.h>
#include <fb/config.h>
#include <fb/context.h>
#include <fb/encoding.h>
#include <fb/game/match.h>
#include <fb/game/server.h>
#include <fb/game/thread_params.h>
#include <fb/logger.h>
#include <fb/model/model.h>
#include <fb/protocol/flatbuffer/protocol.h>
#include <macro.h>
#include <random.h>

#include <json/json.h>
#include <json/writer.h>

#include <algorithm>
#include <cmath>
#include <cstddef>
#include <cstdint>
#include <cstdlib>
#include <exception>
#include <format>
#include <limits>
#include <map>
#include <memory>
#include <optional>
#include <random>
#include <stdexcept>
#include <string>
#include <string_view>
#include <tuple>
#include <unordered_map>
#include <unordered_set>
#include <utility>
#include <vector>

using namespace fb::game;
using namespace fb::model;
namespace internal_reqs = fb::protocol::internal::request;

character_status character_status::from(const character& ch)
{
    return {.nation       = ch.nation(),
            .divine_beast = ch.divine_beast(),
            .cls          = ch.cls(),
            .level        = ch.level(),
            .str          = ch.stat.str(),
            .intelligence = ch.stat.intelligence(),
            .dex          = ch.stat.dex(),
            .reputation   = ch.reputation(),
            .evaluation   = ch.evaluation.score(),
            .hp           = ch.stat.hp(),
            .maxhp        = ch.stat.maxhp(),
            .mp           = ch.stat.mp(),
            .maxmp        = ch.stat.maxmp(),
            .exp          = ch.exp(),
            .money        = ch.money() + ch.items.escrow().money() - std::min(ch.money(), ch.trade != nullptr ? ch.trade->money(ch) : 0),
            .blind        = ch.cc.contains(CROWD_CONTROL::SIGHT),
            .buffs        = shown_buff::from(ch.buffs)};
}

std::vector<shown_buff> shown_buff::from(const fb::game::buffs& buffs)
{
    auto result = std::vector<shown_buff>{};
    for (auto& [_, buff] : buffs)
    {
        if (buff->leaving() == false && buff->remaining() > std::chrono::milliseconds::zero())
            result.push_back({.name = fb::model::text(buff->model().name), .end = buff->start + buff->duration()});
    }

    return result;
}

static std::optional<character_profile::worn> worn_from(const auto& equipment)
{
    if (equipment == nullptr)
        return std::nullopt;

    return character_profile::worn{.look = equipment->look(), .color = equipment->color(), .name = equipment->name()};
}

static std::string group_text(const character& ch)
{
    auto& id = ch.group.id();
    if (id.has_value() == false)
        return _TEXT(MESSAGE_GROUP_NONE);

    auto guard = ch.server.groups.try_enter_read(id.value());
    if (guard.has_value() == false || guard->value() == nullptr)
        return _TEXT(MESSAGE_GROUP_NONE);

    auto& group       = guard->value();
    auto  master_name = group->master();
    auto  sstream     = std::stringstream();
    sstream << _TEXT(MESSAGE_GROUP_MEMBERS_HEADER) << std::endl
            << "  * " << master_name << std::endl;
    for (auto& member : group->members())
    {
        if (member != master_name)
            sstream << "    " << member << std::endl;
    }

    return sstream.str();
}

static character_profile::appearance_t portrait_from(const character& ch)
{
    auto appearance = character_profile::appearance_t{};
    if (ch.mimicry().has_value())
        appearance = ch.mimicry().value();
    else
        appearance = character_profile::appearance_t::from(ch);

    auto state = appearance.state.value_or(ch.state());
    if (state == STATE::CLOACK || state == STATE::ADV_CLOACK)
        state = STATE::HALF_CLOACK;

    appearance.state = state;
    appearance.speed = ch.stat.speed();
    appearance.face  = ch.face();
    return appearance;
}

character_profile character_profile::from(const character& ch)
{
    auto cls    = ch.cls();
    auto level  = ch.level();
    auto result = character_profile{
        .shown      = {.divine_beast    = ch.divine_beast(),
                       .cls             = cls,
                       .promotion       = ch.promotion(),
                       .weapon          = worn_from(ch.items.weapon()),
                       .armor           = worn_from(ch.items.armor()),
                       .shield          = worn_from(ch.items.shield()),
                       .helmet          = worn_from(ch.items.helmet()),
                       .left_ring       = worn_from(ch.items.ring(EQUIPMENT_POSITION::LEFT)),
                       .right_ring      = worn_from(ch.items.ring(EQUIPMENT_POSITION::RIGHT)),
                       .left_auxiliary  = worn_from(ch.items.auxiliary(EQUIPMENT_POSITION::LEFT)),
                       .right_auxiliary = worn_from(ch.items.auxiliary(EQUIPMENT_POSITION::RIGHT)),
                       .groupable       = ch.options.enabled(OPTION::GROUP),
                       .tradable        = ch.options.enabled(OPTION::TRADE),
                       .pk_protected    = ch.options.enabled(OPTION::PK_PROTECT)},
        .appearance = portrait_from(ch),
        .title      = ch.title(),
        .group      = group_text(ch),
        .defense    = ch.stat.defense(),
        .dam        = ch.stat.dam(),
        .hit        = ch.stat.hit(),
    };

    if (auto& clan_id = ch.clan.id(); clan_id.has_value())
    {
        auto guard              = ch.server.clans.enter_read(clan_id.value());
        result.shown.clan_name  = guard.value()->name();
        result.shown.clan_title = guard.value()->title().value_or("");
    }

    if (ch.marriage.spouse_id().has_value())
        result.shown.spouse = _TEXT(MESSAGE_SPOUSE_PREFIX) + ch.marriage.spouse_name();

    for (auto& [_, achievement] : ch.achievements)
    {
        result.shown.marks.push_back({.icon = achievement->icon, .color = static_cast<uint8_t>(achievement->color), .text = achievement->text});
    }

    auto& ability = fb::model::table::ability;
    if (ability->contains(cls) && ability[cls].contains(level) && ability[cls].contains(static_cast<uint8_t>(level + 1)))
        result.remaining_exp = ability->stacked_exp(cls, level) - ch.exp();

    return result;
}

character::character(fb::game::server& server, const initial_params& params) :
    stat(*this),
    storage_box(*this),
    marketplace(*this),
    unsettled(*this),
    clan(*this),
    marriage(*this),
    friends(*this),
    group(*this),
    evaluation(*this, server.now(), params.evaluation, params.evaluation_playtime, params.evaluated_targets),
    companions(*this),
    options(*this),
    whisper_block(*this),
    bow(*this),
    home(*this),
    follow(*this),
    matchmaker(*this),
    life(server,
         table::life[0],
         stat,
         fb::game::life::initial_params{
             {
              .id        = params.id,
              .position  = params.position,
              .direction = params.direction,
              }
}),
    listener(server.listener), _socket(params.socket), _created_date(params.created_date), _updated_date(params.updated_date), _first_login_date(params.first_login_date),
    _name(params.name), _world(params.world), _role(params.role), _birthday(params.birthday), _hair(params.hair), _face(params.face), _color(params.color),
    _armor_color(params.armor_color), _weapon_color(params.weapon_color), _shield_color(params.shield_color), _experience(params.exp), _gender(params.gender), _state(params.state),
    _ridable_id(params.ridable_id), _level(params.level), _class(params.class_type), _promotion(params.promotion), _money(params.money), _mimicry(params.mimicry),
    _title(params.title), _nation(params.nation), _divine_beast(params.divine_beast), _reputation(params.reputation), _super_hide(params.super_hide), _last_afk_time(server.now()),
    id(params.id), client_version(params.client_version), ui_mode(params.ui_mode)
{
    this->_ping_state.last_ping_time = server.now();
}

character::~character()
{
    this->dialog.cancel("character destroyed");
}

void character::on_init()
{
    life::on_init();
    this->items.owner(this->shared_from_this_as<character>());
    this->quests.owner(this->shared_from_this_as<character>());
    this->collections.owner(this->shared_from_this_as<character>());
}

void character::restrict_super_hide()
{
    if (this->_super_hide == false || this->_role >= ROLE::ADMIN)
        return;

    this->super_hide(false);
    if (this->_state == STATE::CLOACK)
        this->state(STATE::NORMAL);

    std::ignore = this->server.http.post("internal", "/in-game/option", internal_reqs::SetOption{this->_world, this->id, {{static_cast<uint8_t>(OPTION::SUPER_HIDE), false}}});
}

size_t character::send(const fb::stream& stream, bool encrypt, bool wrap)
{
    auto socket_ptr = this->_socket.lock();
    if (socket_ptr == nullptr || !socket_ptr->is_open())
        return 0;

    // Encryption consumes a sequence, so every prepared wire below must be written.
    auto wire = fb::stream(stream);
    if (socket_ptr->prepare_outbound(wire, encrypt, wrap) == false)
        return 0;

    const auto queued = wire.size();
    auto       frame  = execution_context::current();
    auto*      ctx    = frame != nullptr ? frame->slot<context>(context::local::slot_id()) : nullptr;
    if (ctx == nullptr)
    {
        // Timer and foreach_enqueue work can run without an outbound context.
        fb::tcp_socket::write(socket_ptr, std::move(wire), [](const boost::system::error_code&, size_t) {
        });
    }
    else
    {
        ctx->outbound.append(socket_ptr, std::move(wire));
    }

    return queued;
}

size_t character::send(const fb::protocol::header& response, bool encrypt, bool wrap)
{
    auto socket_ptr = this->_socket.lock();
    if (socket_ptr == nullptr || !socket_ptr->is_open())
        return 0;

    auto stream = fb::stream();
    auto writer = fb::stream_writer<big_endian>(stream);
    response.serialize(writer);
    return this->send(stream, encrypt, wrap);
}

async::task<size_t> character::send_immediate(const fb::stream& stream, bool encrypt, bool wrap)
{
    auto socket_ptr = this->_socket.lock();
    if (socket_ptr == nullptr || !socket_ptr->is_open())
    {
        co_return 0;
    }

    co_return co_await socket_ptr->send(stream, encrypt, wrap);
}

async::task<size_t> character::send_immediate(const fb::protocol::header& response, bool encrypt, bool wrap)
{
    auto socket_ptr = this->_socket.lock();
    if (socket_ptr == nullptr || !socket_ptr->is_open())
    {
        co_return 0;
    }

    co_return co_await socket_ptr->send(response, encrypt, wrap);
}

OBJECT_TYPE character::what() const
{
    return OBJECT_TYPE::CHARACTER;
}

void character::on_direction_changed()
{
    if (this->spectate != nullptr)
        this->spectate->sync_direction();
}

void character::on_map_entered(fb::game::map& map)
{
    auto thread = map.thread();
    if (thread != nullptr)
    {
        auto params = thread->template data<thread_params>();
        params->characters.insert(this->shared_from_this_as<character>());
    }

    map.on_character_enter();
}

void character::on_map_left(fb::game::map& map)
{
    auto thread = map.thread();
    if (thread != nullptr)
    {
        auto params = thread->template data<thread_params>();
        params->characters.remove(this->shared_from_this_as<character>());
    }

    map.on_character_leave();
}

async::task<bool> character::map(std::shared_ptr<fb::game::map> map, std::optional<fb::model::point16_t> position, map_options options)
{
    if (this->_thread == nullptr)
        co_return true;

    if (map != nullptr && (this->transferring() || this->transferred()))
        co_return false;

    auto old_map      = this->_map;
    auto old_position = this->_position;

    auto cross_server  = fb::config<std::optional<uint32_t>>("world").has_value() == false;
    auto instance_rule = options.skip_instance_rule == false || (cross_server && this->role() == ROLE::USER);
    if (map != nullptr && this->_map != map && instance_rule)
    {
        auto routed = std::shared_ptr<fb::game::map>();
        try
        {
            routed = this->server.maps.choice_entry(*this, map);
        }
        catch (std::exception& e)
        {
            this->listener.on_message(*this, e.what(), MESSAGE_TYPE::STATE);
            co_return false;
        }

        map = routed;
    }

    if (this->_map == nullptr && map != nullptr)
    {
        auto* dest_thread = map->thread();
        if (dest_thread != nullptr && dest_thread != this->_thread)
        {
            this->thread(dest_thread);
            co_await this->server.actors.migrate(this->shared_from_this_as<character>(), *dest_thread);
        }
    }

    if (this->_map != map)
    {
        if (this->trade != nullptr)
            this->trade->cancel(*this);

        this->bow.cancel();
        this->_world_map = std::nullopt;

        co_await this->companions.clear(companions::type::SUMMON, old_map.get());
        co_await this->companions.clear(companions::type::CLONE);
    }

    auto switch_process = (map != nullptr && map->active == false);
    auto new_map_id     = map != nullptr ? std::make_optional(map->model().id) : std::optional<uint32_t>();
    auto new_position   = fb::model::point16_t();
    if (position.has_value())
        new_position = position.value();
    else if (map != nullptr)
        new_position = map->model().spawn_position().value_or(fb::model::point16_t{0, 0});
    else
        new_position = fb::model::point16_t{0, 0};

    if (switch_process)
    {
        if (this->map() == nullptr)
            co_return false;

        if (co_await this->transfer(*map, new_position, {}, options.before) != transfer_result::STARTED)
            co_return false;
    }
    else
    {
        if (co_await object::map(map, position, std::move(options)) == false)
            co_return false;

        if (old_map != map)
            this->camera_pivot();

        if (this->spectate != nullptr)
            co_await this->spectate->sync();
    }

    if (old_map != map)
    {
        // Log map transfer event
        auto log_data              = Json::Value();
        log_data["character_id"]   = static_cast<Json::Int64>(this->id);
        log_data["character_name"] = this->name();
        log_data["level"]          = this->level();
        if (old_map != nullptr)
        {
            log_data["old_map"]        = old_map->model().id;
            log_data["old_position_x"] = old_position.x;
            log_data["old_position_y"] = old_position.y;
        }

        if (new_map_id.has_value())
        {
            log_data["new_map"]        = new_map_id.value();
            log_data["new_position_x"] = new_position.x;
            log_data["new_position_y"] = new_position.y;
        }

        this->server.log.write("map_transfer", log_data);
    }

    co_return true;
}

uint64_t character::limited_exp(uint64_t exp) const
{
    if (this->max_level() || this->server.exp_limited() == false)
        return exp;

    auto range         = table::ability[this->_class][this->_level].exp;
    auto limit_percent = 3.3;
    auto limited       = static_cast<uint64_t>(range / 100.0 * limit_percent + 1);
    return std::min(limited, exp);
}

uint64_t character::normal_attack_damage(MOB_SIZE size) const
{
    auto weapon = this->items.weapon();
    if (weapon == nullptr)
        return random(1, 5);

    auto& model = weapon->model();
    auto& range = size == MOB_SIZE::SMALL ? model.damage_small : model.damage_large;
    auto  min   = std::max<uint64_t>(1, range.min);
    auto  max   = std::max<uint64_t>(min, range.max);
    return random<uint64_t>(min, max);
}

bool character::is_first_login() const
{
    return !this->_first_login_date.has_value();
}

const fb::model::datetime& character::created_date() const
{
    return this->_created_date;
}

bool character::inited() const
{
    if (this->_thread == nullptr)
        return false;

    if (this->_login_state == LOGIN_STATE::TRANSFERRING || this->_login_state == LOGIN_STATE::TRANSFERRED)
        return false;

    return true;
}

bool character::loaded() const
{
    return this->_login_state == LOGIN_STATE::LOADED;
}

bool character::complete_login()
{
    auto expected = LOGIN_STATE::LOADING;
    return this->_login_state.compare_exchange_strong(expected, LOGIN_STATE::LOADED);
}

bool character::abort_login()
{
    auto expected = LOGIN_STATE::LOADING;
    return this->_login_state.compare_exchange_strong(expected, LOGIN_STATE::ABORTED);
}

async::task<transfer_result> character::transfer(fb::game::map& map, const fb::model::point16_t& position, const transfer_option& option, map_callback before)
{
    auto self    = this->shared_from_this_as<character>();
    auto old_map = this->_map;
    auto ip      = std::string();
    auto port    = uint16_t{0};
    auto host    = uint8_t{0};
    try
    {
        auto   world = this->world();
        auto&& resp =
            co_await this->server.http.post("internal", "/in-game/transfer", internal_reqs::Transfer{world, internal::Service::Game, static_cast<uint8_t>(map.model().region), this->name(), false});

        // Another move may have run while waiting; that move stands and this transfer is dropped.
        if (this->_map != old_map)
            co_return transfer_result::NOT_STARTED;

        switch (static_cast<ERROR_CODE>(resp.error))
        {
        case ERROR_CODE::NONE:
            break;

        case ERROR_CODE::MAINTENANCE:
            throw std::runtime_error(resp.maintenance_message.value_or(_TEXT(MESSAGE_MAINTENANCE_IN_PROGRESS)));

        case ERROR_CODE::SERVER_NOT_READY:
            throw std::runtime_error(_TEXT(MESSAGE_NOT_READY_GAME_SERVER));

        case ERROR_CODE::BANNED:
            throw std::runtime_error(character::container::build_ban_message(resp.ban_reason, resp.ban_expire_date));

        default:
            throw std::runtime_error(_TEXT(MESSAGE_UNKNOWN_ERROR_WITH_CODE, resp.error));
        }

        ip   = resp.ip;
        port = resp.port;
        host = resp.id;
    }
    catch (std::exception& e)
    {
        this->cancel_transfer(e.what());
        co_return transfer_result::FAILED;
    }
    catch (boost::system::error_code& /*e*/)
    {
        this->cancel_transfer(_TEXT(MESSAGE_NOT_READY_GAME_SERVER));
        co_return transfer_result::FAILED;
    }

    co_return co_await this->transfer(map, position, std::move(ip), port, host, option, std::move(before));
}

async::task<transfer_result>
character::transfer(fb::game::map& map, const fb::model::point16_t& position, std::string ip, uint16_t port, uint8_t host, const transfer_option& option, map_callback before)
{
    if (this->begin_transfer() == false)
        co_return transfer_result::NOT_STARTED;

    auto result = transfer_result::STARTED;
    auto pinned = false;
    auto led    = option.match.has_value() == false && fb::config<std::optional<uint32_t>>("world").has_value();
    try
    {
        if (before && co_await before() == false)
        {
            auto expected = LOGIN_STATE::TRANSFERRING;
            std::ignore   = this->_login_state.compare_exchange_strong(expected, LOGIN_STATE::LOADED);
            result        = transfer_result::NOT_STARTED;
        }
        else
        {
            if (option.match.has_value())
                pinned = this->home.pin();

            this->dialog.cancel("transfer");
            if (this->spectate != nullptr && led == false)
                co_await this->spectate->clear();

            std::ignore = co_await this->map(nullptr);
            if (auto watching = this->watching.lock(); watching != nullptr)
                co_await watching->leave(character::container::address(this->shared_from_this_as<character>()));

            if (co_await this->server.save(*this) == false)
                throw std::runtime_error(_TEXT(MESSAGE_NOT_READY_GAME_SERVER));

            auto&& released = co_await this->server.http.post("internal", "/in-game/logout", internal_reqs::Logout{this->world(), this->name(), fb::config<uint8_t>("id")});
            if (released.success == false || this->hand_off() == false)
                throw std::runtime_error(_TEXT(MESSAGE_NOT_READY_GAME_SERVER));

            co_await this->listener.on_transfer(*this, map, position, ip, port, host, option);
            if (this->spectate != nullptr)
                this->spectate->lead(ip, port, host);
        }
    }
    catch (std::exception& e)
    {
        if (pinned)
            this->home.unpin();

        this->cancel_transfer(e.what());
        result = transfer_result::FAILED;
    }
    catch (boost::system::error_code& /*e*/)
    {
        if (pinned)
            this->home.unpin();

        this->cancel_transfer(_TEXT(MESSAGE_NOT_READY_GAME_SERVER));
        result = transfer_result::FAILED;
    }

    if (result == transfer_result::FAILED && this->spectate != nullptr)
        co_await this->spectate->clear();

    co_return result;
}

bool character::begin_transfer()
{
    if (this->_moving)
        return false;

    auto expected = LOGIN_STATE::LOADED;
    return this->_login_state.compare_exchange_strong(expected, LOGIN_STATE::TRANSFERRING);
}

void character::cancel_transfer(std::string_view message)
{
    auto expected = LOGIN_STATE::TRANSFERRING;
    std::ignore   = this->_login_state.compare_exchange_strong(expected, LOGIN_STATE::LOADED);
    this->update_map();
    this->show();
    this->listener.on_message(*this, message, MESSAGE_TYPE::STATE);
    if (this->_map != nullptr)
        return;

    if (auto socket_ptr = this->socket_ptr(); socket_ptr != nullptr)
        socket_ptr->close();
}

bool character::hand_off()
{
    auto expected = LOGIN_STATE::TRANSFERRING;
    return this->_login_state.compare_exchange_strong(expected, LOGIN_STATE::TRANSFERRED);
}

bool character::transferring() const
{
    return this->_login_state == LOGIN_STATE::TRANSFERRING;
}

bool character::transferred() const
{
    return this->_login_state == LOGIN_STATE::TRANSFERRED;
}

ROLE character::role() const
{
    return this->_role;
}

uint32_t character::world() const
{
    return this->_world;
}

void character::role(ROLE value)
{
    if (this->_role == value)
        return;

    auto old    = this->_role;
    this->_role = value;

    for (int i = 0; i < CONTAINER_CAPACITY; i++)
    {
        auto spell = this->spells[i];
        if (spell != nullptr && spell->model().role > value)
            this->spells.remove(i);
    }

    this->restrict_super_hide();

    auto log_data              = Json::Value();
    log_data["character_id"]   = static_cast<Json::Int64>(this->id);
    log_data["character_name"] = this->name();
    log_data["old_role"]       = static_cast<int>(old);
    log_data["new_role"]       = static_cast<int>(value);
    this->server.log.write("role_change", log_data);
}

async::task<void> character::attack(DURATION duration, std::shared_ptr<life> victim)
{
    try
    {
        this->assert_state({STATE::RIDING, STATE::GHOST});
        co_await life::attack(duration, victim);
    }
    catch (const std::exception& e)
    {
        this->message(e.what());
    }

    co_return;
}

async::task<void> character::on_swing(uint32_t attack_count)
{
    // Handle weapon durability
    if (attack_count > 0)
        std::ignore = co_await this->items.wear_down(EQUIPMENT_PARTS::WEAPON, attack_count);
}

script_hooks::ptr character::strike_hooks() const
{
    auto weapon = this->items.weapon();
    if (weapon == nullptr)
        return nullptr;

    return this->server.hooks.item(weapon->model().id);
}

OBJECT_TYPE character::strike_type() const
{
    if (this->options.enabled(OPTION::PK_PROTECT))
        return OBJECT_TYPE::MOB;
    else
        return life::strike_type();
}

std::vector<fb::game::life::strike_target> character::strike_targets(const std::shared_ptr<life>& victim, const strike_effect& effect) const
{
    auto weapon = this->items.weapon();
    if (weapon == nullptr)
    {
        return life::strike_targets(victim, effect);
    }
    else if (weapon->model().weapon_type() == WEAPON_TYPE::BOW)
    {
        auto found = this->forward(this->strike_type(), fb::model::const_value::attack::BOW_RANGE);
        if (found == nullptr)
            return {};
        else
            return {strike_target(std::static_pointer_cast<life>(found), FACING::FRONT, fb::model::const_value::attack::BOW_SOUND)};
    }
    else
    {
        auto result = life::strike_targets(victim, effect);
        for (auto& target : result)
        {
            target.sound = static_cast<uint16_t>(SOUND::DAMAGE);
        }

        return result;
    }
}

void character::swing_sound()
{
    auto weapon = this->items.weapon();
    if (weapon == nullptr)
        return;

    auto& model = weapon->model();
    auto  sound = model.sound;
    if (sound == 0 && model.weapon_type() != WEAPON_TYPE::BOW)
        sound = static_cast<uint16_t>(SOUND::SWING);

    this->sound(static_cast<SOUND>(sound));
}

float character::enchant_rate() const
{
    return 1.0f + this->_weapon_damage / 100.0f;
}

const character* character::controller() const
{
    return this;
}

bool character::calculate_miss(life& you, FACING facing) const
{
    using attack = fb::model::const_value::attack;

    auto from_hit    = attack::FRONT_HIT;
    auto from_chance = attack::BACK_CHANCE;
    auto full_hit    = attack::BACK_HIT;
    switch (facing)
    {
    case FACING::FRONT:
        from_hit    = attack::FLOOR_HIT;
        from_chance = attack::FLOOR_CHANCE;
        full_hit    = attack::FRONT_HIT;
        break;

    case FACING::SIDE:
        from_chance = attack::SIDE_CHANCE;
        full_hit    = attack::SIDE_HIT;
        break;

    default:
        break;
    }

    auto rise   = std::floor((static_cast<int>(this->stat.hit()) - from_hit) * (100.0 - from_chance) / (full_hit - from_hit));
    auto chance = std::clamp(from_chance + static_cast<int>(rise), attack::FLOOR_CHANCE, 100);
    return random(1, 100) > chance;
}

void character::action(ACTION action, DURATION duration, uint8_t sound)
{
    try
    {
        this->assert_state({STATE::GHOST, STATE::RIDING});
        life::action(action, duration, sound);
    }
    catch (std::exception& e)
    {
        this->message(e.what());
    }
}

std::string character::name() const
{
    return this->_name;
}

const std::optional<uint32_t>& fb::game::character::birthday() const
{
    return this->_birthday;
}

void fb::game::character::birthday(const std::optional<uint32_t>& value)
{
    if (this->_birthday == value)
        return;

    auto old        = this->_birthday;
    this->_birthday = value;

    auto log_data              = Json::Value();
    log_data["character_id"]   = static_cast<Json::Int64>(this->id);
    log_data["character_name"] = this->name();
    log_data["old_birthday"]   = old.has_value() ? static_cast<Json::Int64>(old.value()) : Json::Value::null;
    log_data["new_birthday"]   = value.has_value() ? static_cast<Json::Int64>(value.value()) : Json::Value::null;
    this->server.log.write("birthday_change", log_data);
}

uint16_t character::look() const
{
    return this->hair();
}

uint16_t character::hair() const
{
    return this->_hair;
}

void character::hair(uint16_t value)
{
    if (this->_hair == value)
        return;

    auto old_hair = this->_hair;
    this->_hair   = value;
    this->show();
    this->group.refresh_portrait();

    auto log_data              = Json::Value();
    log_data["character_id"]   = static_cast<Json::Int64>(this->id);
    log_data["character_name"] = this->name();
    log_data["old_hair"]       = old_hair;
    log_data["new_hair"]       = value;
    this->server.log.write("hair_change", log_data);
}

uint8_t character::face() const
{
    return this->_face;
}

void character::face(uint8_t value)
{
    if (this->_face == value)
        return;

    this->_face = value;
    this->show();
    this->group.refresh_portrait();
}

uint16_t character::ridable_id() const
{
    return this->_ridable_id;
}

void character::ridable_id(uint16_t value)
{
    if (this->_ridable_id == value)
        return;

    this->_ridable_id = value;
    this->show();
}

uint8_t character::color() const
{
    return this->_color;
}

void character::color(uint8_t value)
{
    this->_color = value;
    this->show();
    this->group.refresh_portrait();
}

std::optional<uint8_t> character::armor_color() const
{
    return this->_armor_color;
}

void character::armor_color(std::optional<uint8_t> value)
{
    this->_armor_color = value;
    if (this->_mimicry.has_value() && this->_mimicry->disguise.has_value())
        this->_mimicry->armor_color = value;

    this->show();
}

std::optional<uint8_t> character::weapon_color() const
{
    return this->_weapon_color;
}

void character::weapon_color(std::optional<uint8_t> value)
{
    this->_weapon_color = value;
    this->show();
}

std::optional<uint8_t> character::shield_color() const
{
    return this->_shield_color;
}

void character::shield_color(std::optional<uint8_t> value)
{
    this->_shield_color = value;
    this->show();
}

const std::optional<character_appearance<>>& character::mimicry() const
{
    return this->_mimicry;
}

void character::mimicry(std::optional<character_appearance<>> value)
{
    this->_mimicry = std::move(value);
    this->show();
}

NATION character::nation() const
{
    return this->_nation;
}

bool character::nation(NATION value)
{
    if (value != NATION::GOGURYEO && value != NATION::BUYEO)
        return false;

    if (this->_nation == value)
        return true;

    auto old_nation = this->_nation;
    this->_nation   = value;

    auto log_data              = Json::Value();
    log_data["character_id"]   = static_cast<Json::Int64>(this->id);
    log_data["character_name"] = this->name();
    log_data["old_nation"]     = static_cast<int>(old_nation);
    log_data["new_nation"]     = static_cast<int>(value);
    this->server.log.write("nation_change", log_data);
    this->update(UPDATE_STATE_LEVEL::BASED);
    return true;
}

DIVINE_BEAST character::divine_beast() const
{
    return this->_divine_beast;
}

bool character::divine_beast(DIVINE_BEAST value)
{
    static const std::unordered_set<DIVINE_BEAST> valid_divine_beasts = {DIVINE_BEAST::AZURE_DRAGON,
                                                                         DIVINE_BEAST::VERMILION_BIRD,
                                                                         DIVINE_BEAST::WHITE_TIGER,
                                                                         DIVINE_BEAST::BLACK_TORTOISE};

    if (valid_divine_beasts.contains(value) == false)
        return false;

    if (this->_divine_beast == value)
        return true;

    this->_divine_beast = value;
    this->update(UPDATE_STATE_LEVEL::BASED);
    this->introduce();
    return true;
}

int16_t character::reputation() const
{
    return this->_reputation;
}

void character::reputation(int16_t value)
{
    this->_reputation = value;
    this->update(UPDATE_STATE_LEVEL::BASED);
}

uint8_t character::level() const
{
    return this->_level;
}

void character::level(uint8_t value)
{
    if (this->_level == value)
        return;

    auto old_level = this->_level;
    this->_level   = value;
    this->update(UPDATE_STATE_LEVEL::ALL);

    auto log_data              = Json::Value();
    log_data["character_id"]   = static_cast<Json::Int64>(this->id);
    log_data["character_name"] = this->name();
    log_data["old_level"]      = old_level;
    log_data["new_level"]      = value;
    this->server.log.write("level_change", log_data);
}

bool character::level_up()
{
    if (this->max_level())
        return false;

    auto  ability_table = table::ability;
    auto& ability       = ability_table[this->_class][this->_level];
    {
        auto batch = this->batch_update();
        this->stat.base_str(this->stat.base_str() + ability.strength);
        this->stat.base_int(this->stat.base_int() + ability.intelligence);
        this->stat.base_dex(this->stat.base_dex() + ability.dexterity);
        this->stat.base_hp(this->stat.base_hp() + ability.hp + random(0, 9));
        this->stat.base_mp(this->stat.base_mp() + ability.mp + random(0, 9));
        this->stat.hp(this->stat.base_hp());
        this->stat.mp(this->stat.base_mp());
    }

    auto old_level = this->_level;
    this->level(this->_level + 1);
    this->message(_TEXT(MESSAGE_LEVEL_UP));

    // Log level up event
    auto log_data              = Json::Value();
    log_data["character_id"]   = static_cast<Json::Int64>(this->id);
    log_data["character_name"] = this->name();
    log_data["old_level"]      = old_level;
    log_data["new_level"]      = this->_level;
    log_data["base_hp"]        = static_cast<Json::Int64>(this->stat.base_hp());
    log_data["base_mp"]        = static_cast<Json::Int64>(this->stat.base_mp());
    this->server.log.write("level_up", log_data);

    this->listener.on_level_up(*this);
    return true;
}

bool character::max_level() const
{
    return table::ability[this->_class].contains(this->_level + 1) == false;
}

GENDER character::gender() const
{
    return this->_gender;
}

void character::gender(GENDER value)
{
    if (this->_gender == value)
        return;

    auto old_gender = this->_gender;
    this->_gender   = value;
    this->show();

    auto log_data              = Json::Value();
    log_data["character_id"]   = static_cast<Json::Int64>(this->id);
    log_data["character_name"] = this->name();
    log_data["old_gender"]     = static_cast<int>(old_gender);
    log_data["new_gender"]     = static_cast<int>(value);
    this->server.log.write("gender_change", log_data);
}

STATE character::state() const
{
    if (this->_mimicry.has_value() && this->_mimicry->disguise.has_value())
        return STATE::DISGUISE;

    return this->_state;
}

STATE character::state_to(const fb::game::object& to, STATE state) const
{
    if (to.is(OBJECT_TYPE::CHARACTER) == false)
        return state;

    const auto& ch = static_cast<const fb::game::character&>(to);
    if (this->watching.lock() != nullptr)
    {
        if (this == &ch)
            return STATE::ADV_CLOACK;

        if (this->role() <= ch.role())
            return STATE::HALF_CLOACK;

        return STATE::ADV_CLOACK;
    }

    if (state != STATE::CLOACK && state != STATE::ADV_CLOACK)
        return state;

    if (this == &ch)
        return STATE::HALF_CLOACK;

    if (ch.detect())
        return STATE::HALF_CLOACK;

    auto& g1 = this->group.id();
    auto& g2 = ch.group.id();
    if (g1 != std::nullopt && g2 != std::nullopt && g1.value() == g2.value())
        return STATE::HALF_CLOACK;

    if (ch.role() > ROLE::USER && this->role() <= ch.role())
        return STATE::HALF_CLOACK;

    return state;
}

void character::state(STATE value)
{
    if (value == STATE::DISGUISE)
        return;

    this->bow.cancel();

    auto old_state = this->_state;
    this->_state   = value;

    this->show();

    // Log revive event (state change from GHOST to NORMAL)
    if (old_state == STATE::GHOST && value == STATE::NORMAL)
    {
        auto log_data              = Json::Value();
        log_data["character_id"]   = static_cast<Json::Int64>(this->id);
        log_data["character_name"] = this->name();
        log_data["level"]          = this->level();
        auto map                   = this->map();
        if (map != nullptr)
        {
            log_data["map"]        = map->model().id;
            log_data["position_x"] = this->position().x;
            log_data["position_y"] = this->position().y;
        }

        this->server.log.write("revive", log_data);
    }
}

bool character::revive()
{
    if (this->_state != STATE::GHOST)
        return false;

    this->state(STATE::NORMAL);
    this->stat.hp(revived_hp(this->stat.hp()));
    return true;
}

uint64_t character::revived_hp(uint64_t hp)
{
    return std::max<uint64_t>(hp, fb::model::const_value::death_penalty::revive_hp);
}

void character::log_chat(std::string_view message, std::string_view chat_type)
{
    auto log_data              = Json::Value();
    log_data["character_id"]   = static_cast<Json::Int64>(this->id);
    log_data["character_name"] = this->name();
    log_data["message"]        = std::string(message);
    log_data["chat_type"]      = std::string(chat_type);
    auto map                   = this->map();
    if (map != nullptr)
        log_data["map"] = map->model().id;

    this->server.log.write("chat", log_data);
}

CLASS character::cls() const
{
    return this->_class;
}

void character::cls(CLASS value)
{
    if (this->_class == value)
        return;

    auto old_class = this->_class;
    this->_class   = value;
    this->update_id();
    this->introduce();

    auto log_data              = Json::Value();
    log_data["character_id"]   = static_cast<Json::Int64>(this->id);
    log_data["character_name"] = this->name();
    log_data["old_class"]      = static_cast<int>(old_class);
    log_data["new_class"]      = static_cast<int>(value);
    this->server.log.write("class_change", log_data);
}

uint8_t character::promotion() const
{
    return this->_promotion;
}

void character::promotion(uint8_t value)
{
    if (this->_promotion == value)
        return;

    auto old_promotion = this->_promotion;
    this->_promotion   = value;
    this->introduce();

    auto log_data              = Json::Value();
    log_data["character_id"]   = static_cast<Json::Int64>(this->id);
    log_data["character_name"] = this->name();
    log_data["old_promotion"]  = old_promotion;
    log_data["new_promotion"]  = value;
    this->server.log.write("promotion_change", log_data);
}

uint64_t character::exp() const
{
    return this->_experience;
}

void character::exp(uint64_t value)
{
    if (this->_experience == value)
        return;

    auto old_exp      = this->_experience;
    this->_experience = value;
    this->update(UPDATE_STATE_LEVEL::EXP_MONEY);

    auto log_data              = Json::Value();
    log_data["character_id"]   = static_cast<Json::Int64>(this->id);
    log_data["character_name"] = this->name();
    log_data["old_exp"]        = static_cast<Json::UInt64>(old_exp);
    log_data["new_exp"]        = static_cast<Json::UInt64>(value);
    this->server.log.write("exp_change", log_data);
}

uint64_t character::add_exp(uint64_t value, bool limit, bool notify)
{
    // Apply experience multiplier
    auto scaled = static_cast<double>(value) * this->server.exp_multiplier();
    if (!(scaled > 0.0))
        value = 0;
    else if (scaled >= static_cast<double>(std::numeric_limits<uint64_t>::max()))
        value = std::numeric_limits<uint64_t>::max();
    else
        value = static_cast<uint64_t>(scaled);

    if (limit)
        value = this->limited_exp(value);

    auto capacity = std::numeric_limits<uint64_t>::max() - this->_experience;
    auto lack     = uint64_t{0};

    try
    {
        // When class is NONE, cap exp to exactly what is needed for level 5
        if (this->_class == CLASS::NONE)
        {
            auto require = static_cast<uint64_t>(table::ability->stacked_exp(CLASS::NONE, 5));
            value        = this->_experience >= require ? 0 : std::min(value, require - this->_experience);
        }

        if (value > 0)
        {
            if (value > capacity)
            {
                lack = value - capacity;
                this->exp(this->_experience + capacity);
            }
            else
            {
                this->exp(this->_experience + value);
            }

            if (notify)
                this->message(_TEXT(MESSAGE_EXP_GAINED, value, int(this->experience_percent())));
        }

        if (table::ability->contains(this->_class) == false)
            throw std::runtime_error("what?");

        while (true)
        {
            if (this->max_level())
                break;

            auto  ability_table2 = table::ability;
            auto& next           = ability_table2[this->_class][this->_level];
            if (next.exp == 0)
                break;

            if (this->_experience < table::ability->stacked_exp(this->_class, this->_level))
                break;

            if (this->level_up() == false)
                break;
        }

        if (this->_class == CLASS::NONE && this->max_level())
            throw std::runtime_error(_TEXT(MESSAGE_EXCEPTION_REQUIRE_CLASS));
    }
    catch (std::exception& e)
    {
        this->message(e.what());
    }

    return lack;
}

uint64_t character::reduce_exp(uint64_t value)
{
    if (this->_experience < value)
    {
        auto lack         = value - this->_experience;
        this->_experience = 0;
        this->update(UPDATE_STATE_LEVEL::EXP_MONEY);
        return lack;
    }
    else
    {
        this->_experience -= value;
        this->update(UPDATE_STATE_LEVEL::EXP_MONEY);
        return 0;
    }
}

float character::experience_percent() const
{
    if (this->max_level())
        return std::min(100.0f, (this->_experience / float(std::numeric_limits<uint64_t>::max())) * 100.0f);

    auto level          = this->level();
    auto required       = table::ability[this->_class][level].exp;
    auto prev_stack_exp = uint64_t{0};
    if (table::ability[this->_class].contains(level - 1))
        prev_stack_exp = table::ability->stacked_exp(this->_class, level - 1);
    else if (table::ability[CLASS::NONE].contains(level - 1))
        prev_stack_exp = table::ability->stacked_exp(CLASS::NONE, level - 1);

    return std::min(100.0f, ((this->_experience - prev_stack_exp) / float(required)) * 100.0f);
}

uint64_t character::money() const
{
    return this->_money;
}

void character::money(uint64_t value)
{
    if (this->_money == value)
        return;

    auto old_money = this->_money;
    this->_money   = value;
    this->update(UPDATE_STATE_LEVEL::EXP_MONEY);

    // Log money changed event
    auto log_data              = Json::Value();
    log_data["character_id"]   = static_cast<Json::Int64>(this->id);
    log_data["character_name"] = this->name();
    log_data["old_money"]      = static_cast<Json::Int64>(old_money);
    log_data["new_money"]      = static_cast<Json::Int64>(value);
    log_data["amount"]         = static_cast<Json::Int64>(static_cast<int64_t>(value) - static_cast<int64_t>(old_money));
    this->server.log.write("money_changed", log_data);
}

uint64_t character::money_free_space() const
{
    auto limit = static_cast<uint64_t>(std::numeric_limits<int64_t>::max());
    auto held  = this->_money + this->items.escrow().money();
    return held < limit ? limit - held : 0;
}

uint64_t character::money_add(uint64_t value) // Returns remaining value that could not be added
{
    auto capacity = this->money_free_space();
    auto lack     = uint64_t{0};
    if (value > capacity)
    {
        this->money(this->_money + capacity);
        lack = value - capacity;
    }
    else
    {
        this->money(this->_money + value);
    }

    return lack;
}

void character::money_reduce(uint64_t value)
{
    value = std::min(this->_money, value);
    this->money(this->_money - value);
}

void character::assert_items_editable() const
{
    if (this->trade != nullptr)
        throw std::runtime_error(_TEXT(MESSAGE_TRADE_BLOCKED_WHILE_TRADING));
}

async::task<fb::game::cash*> character::money_drop(uint64_t value)
{
    try
    {
        this->assert_state({STATE::RIDING, STATE::GHOST});
        this->assert_items_editable();

        if (value == 0)
            co_return nullptr;

        value = std::min(this->_money, value);
        this->money_reduce(value);

        // TODO: Phase 3 - Convert to smart pointer return type
        // For now, use make_shared but return raw pointer for compatibility
        auto cash_shared = this->server.make<fb::game::cash>(value);
        auto cash        = cash_shared.get();
        std::ignore      = co_await cash->map(this->_map, this->_position);
        this->action(ACTION::PICKUP, DURATION::PICKUP);
        this->message(_TEXT(MESSAGE_MONEY_DROP));
        co_return cash;
    }
    catch (std::exception& e)
    {
        this->message(e.what());
    }

    co_return nullptr;
}

void character::update_option()
{
    this->listener.on_update_option(*this);
}

void character::update_map(const fb::game::map& map)
{
    this->listener.on_update_map(*this, map);
}

void character::update_map()
{
    if (this->_map != nullptr)
        this->update_map(*this->_map);
}

void character::update_map(const fb::game::map& map, const fb::model::point16_t& begin, const fb::model::size8_t& size, uint16_t crc)
{
    this->listener.on_update_map(*this, map, begin, size, crc);
}

void character::update_bgm(uint16_t bgm, uint8_t volume)
{
    this->listener.on_update_bgm(*this, bgm, volume);
}

void character::stop_bgm(uint16_t bgm_id)
{
    this->listener.on_stop_bgm(*this, bgm_id);
}

void character::update_buff()
{
    if (this->watching.lock() != nullptr)
        return;

    this->listener.on_update_buff(*this, this->buffs);
}

void character::update_internal()
{
    if (auto session = this->watching.lock(); session != nullptr)
    {
        this->view.cls     = std::nullopt;
        this->view.profile = nullptr;
        session->request();
    }
    else
    {
        this->listener.on_update_internal(*this);
    }
}

void character::update_time(uint8_t hours, uint8_t minutes)
{
    this->listener.on_update_time(*this, hours, minutes);
}

void character::init()
{
    this->restrict_super_hide();
    this->_ping_state.enabled        = true;
    this->_ping_state.pong_received  = true;
    this->_ping_state.last_ping_time = this->server.now();
    this->listener.on_character_init(*this);
}

void character::update_position()
{
    this->listener.on_update_position(*this);
}

fb::model::point16_t character::viewport_centered(const fb::model::point16_t& position) const
{
    auto map = this->map();
    auto x   = position.x;
    auto y   = position.y;
    auto vx  = uint16_t{0};
    auto vy  = uint16_t{0};

    if (map->width() < fb::game::map::MAX_SCREEN_WIDTH)
        vx = static_cast<uint16_t>(x + fb::game::map::HALF_SCREEN_WIDTH - (map->width() / 2));
    else if (x < fb::game::map::HALF_SCREEN_WIDTH)
        vx = x;
    else if (x >= map->width() - fb::game::map::HALF_SCREEN_WIDTH)
        vx = static_cast<uint16_t>(x + fb::game::map::MAX_SCREEN_WIDTH - map->width());
    else
        vx = static_cast<uint16_t>(fb::game::map::HALF_SCREEN_WIDTH);

    if (map->height() < fb::game::map::MAX_SCREEN_HEIGHT)
        vy = static_cast<uint16_t>(y + fb::game::map::HALF_SCREEN_HEIGHT - (map->height() / 2));
    else if (y < fb::game::map::HALF_SCREEN_HEIGHT)
        vy = y;
    else if (y >= map->height() - fb::game::map::HALF_SCREEN_HEIGHT)
        vy = static_cast<uint16_t>(y + fb::game::map::MAX_SCREEN_HEIGHT - map->height());
    else
        vy = static_cast<uint16_t>(fb::game::map::HALF_SCREEN_HEIGHT);

    return fb::model::point16_t{vx, vy};
}

fb::model::point<int32_t> character::screen_origin(const fb::model::point16_t& position) const
{
    auto x = static_cast<int32_t>(position.x);
    auto y = static_cast<int32_t>(position.y);
    if (this->options.enabled(OPTION::FIXED_MOVE) || this->_camera_pivot.has_value() == false)
    {
        auto vp = this->viewport_centered(position);
        return fb::model::point<int32_t>{x - static_cast<int32_t>(vp.x), y - static_cast<int32_t>(vp.y)};
    }

    auto origin = this->_camera_pivot.value();
    auto max_x  = static_cast<int32_t>(fb::game::map::MAX_SCREEN_WIDTH);
    auto max_y  = static_cast<int32_t>(fb::game::map::MAX_SCREEN_HEIGHT);
    if (x < origin.x)
        origin.x = x;
    else if (x - origin.x >= max_x)
        origin.x = x - (max_x - 1);

    if (y < origin.y)
        origin.y = y;
    else if (y - origin.y >= max_y)
        origin.y = y - (max_y - 1);

    return origin;
}

void character::camera_pivot() const
{
    if (this->map() == nullptr)
        return;

    this->_camera_pivot = this->screen_origin(this->position());
}

void character::recenter_camera()
{
    auto before = this->sight_area(this->position());
    this->_camera_pivot.reset();
    this->camera_pivot();
    this->show_sight_changes(before);
}

fb::model::area<uint16_t> character::sight_area(const fb::model::point16_t& position) const
{
    auto& map = this->_map;
    if (map == nullptr)
        return fb::model::area<uint16_t>(0, 0, 0, 0);

    auto origin = this->screen_origin(position);
    auto left   = std::max(0, origin.x - 1);
    auto top    = std::max(0, origin.y - 1);
    auto right  = std::min(static_cast<int32_t>(map->width()), origin.x + static_cast<int32_t>(fb::game::map::MAX_SCREEN_WIDTH) + 1);
    auto bottom = std::min(static_cast<int32_t>(map->height()), origin.y + static_cast<int32_t>(fb::game::map::MAX_SCREEN_HEIGHT) + 1);

    return fb::model::area<uint16_t>(static_cast<uint16_t>(left), static_cast<uint16_t>(top), static_cast<uint16_t>(right), static_cast<uint16_t>(bottom));
}

fb::model::point16_t character::viewport() const
{
    return this->viewport(this->position());
}

fb::model::point16_t character::viewport(const fb::model::point16_t& position) const
{
    auto map = this->map();
    if (map == nullptr)
        return fb::model::point16_t{0, 0};

    auto origin = this->screen_origin(position);
    return fb::model::point16_t{static_cast<uint16_t>(static_cast<int32_t>(position.x) - origin.x), static_cast<uint16_t>(static_cast<int32_t>(position.y) - origin.y)};
}

void character::screen_refresh()
{
    this->listener.on_screen_refresh(*this);
}

const std::string& character::title() const
{
    return this->_title;
}

bool character::title(std::string_view value)
{
    if (fb::text_length(value) > MAX_TITLE_LENGTH || fb::model::table::blocked_word->contains_substring(value))
        return false;

    if (this->_title == value)
        return true;

    auto old_title = this->_title;
    this->_title   = std::string(value);

    auto log_data              = Json::Value();
    log_data["character_id"]   = static_cast<Json::Int64>(this->id);
    log_data["character_name"] = this->name();
    log_data["old_title"]      = old_title;
    log_data["new_title"]      = this->_title;
    this->server.log.write("title_change", log_data);
    return true;
}

void character::assert_state(STATE value) const
{
    static const auto error = std::map<STATE, const std::string>{
        {STATE::GHOST,    _TEXT(MESSAGE_EXCEPTION_GHOST)   },
        {STATE::RIDING,   _TEXT(MESSAGE_EXCEPTION_RIDDING) },
        {STATE::DISGUISE, _TEXT(MESSAGE_EXCEPTION_DISGUISE)}
    };

    if (this->state() == value)
        throw std::runtime_error(error.at(value));
}

void character::assert_state(const std::vector<STATE>& values) const
{
    for (auto value : values)
    {
        this->assert_state(value);
    }
}

bool character::position(uint16_t x, uint16_t y, bool refresh)
{
    auto before = this->_position;
    if (object::position(x, y, refresh) == false)
        return false;

    if (this->spectate != nullptr && this->_position != before)
    {
        auto session = this->spectate;
        character::container::address(this->shared_from_this_as<character>()).post([session](character& ch) -> async::task<void> {
            if (ch.spectate.get() == session.get())
                co_await session->sync();
        });
    }

    return true;
}

async::task<bool> character::move(DIRECTION direction)
{
    if (this->watching.lock() != nullptr)
        co_return false;

    if (co_await object::move(direction) == false)
        co_return false;

    co_await this->buffs.fade(false);

    auto map = this->_map;
    if (map != nullptr)
        co_await this->invoke_map_walk(*map);

    co_return true;
}

async::task<void> character::invoke_map_walk(fb::game::map& map)
{
    auto hooks = this->server.hooks.map(map.model().id);
    if (hooks == nullptr)
        co_return;

    auto position = this->_position;
    for (auto& walk : hooks->walks)
    {
        if (walk.matched(*this, map, position) == false || bernoulli(walk.chance) == false)
            continue;

        auto lua = this->server.lua.open(hooks->path, walk.func);
        if (!lua)
            continue;

        lua->pushobject(*this);
        std::ignore = co_await fb::lua::call(std::move(lua), 1);
    }
}

async::task<bool> character::move(const fb::model::point16_t& before, uint8_t walk_queue_slot)
{
    co_return co_await this->move(this->_direction, before, walk_queue_slot);
}

async::task<bool> character::move(DIRECTION direction, const fb::model::point16_t& before, uint8_t walk_queue_slot)
{
    auto map = this->map();
    if (map == nullptr)
        co_return false;

    if (this->_position != before)
    {
        this->update_position();
        co_return false;
    }
    else if (co_await this->move(direction) == false)
    {
        this->update_position();
        co_return false;
    }
    else
    {
        auto viewport = this->viewport(before);
        this->camera_pivot();

        if (this->options.enabled(OPTION::FAST_MOVE) == false || ENUM_IN(map->config_flag(), MAP_CONFIG_FLAG::NO_SELF_CONFIRM))
        {
            this->listener.on_move_confirm(*this, before, viewport, walk_queue_slot);
        }

        co_return true;
    }
}

async::task<void> character::ride(mob& horse, uint16_t ridable_id)
{
    try
    {
        this->assert_state({STATE::GHOST, STATE::DISGUISE});

        if (this->state() == STATE::RIDING)
            throw std::runtime_error(_TEXT(MESSAGE_RIDE_ALREADY_RIDE));

        if (horse.model() != table::mob[fb::model::const_value::mob::horse])
            throw std::runtime_error(_TEXT(MESSAGE_EXCEPTION_NO_CONVEYANCE));

        if (horse.map() != this->_map)
            throw std::runtime_error(_TEXT(MESSAGE_ERROR_UNKNOWN));

        std::ignore       = co_await horse.map(nullptr);
        this->_ridable_id = ridable_id;
        this->state(STATE::RIDING);
        horse.kill();
        co_await horse.destroy();
        this->message(_TEXT(MESSAGE_RIDE_ON));
    }
    catch (std::exception& e)
    {
        this->message(e.what());
    }
}

async::task<void> character::ride(uint16_t ridable_id)
{
    try
    {
        this->assert_state({STATE::GHOST, STATE::DISGUISE});

        auto front = this->forward(OBJECT_TYPE::MOB);
        if (front == nullptr)
            throw std::runtime_error(_TEXT(MESSAGE_EXCEPTION_NO_CONVEYANCE));

        co_await this->ride(static_cast<mob&>(*front), ridable_id);
    }
    catch (std::exception& e)
    {
        this->message(e.what());
    }
}

async::task<void> character::unride()
{
    try
    {
        this->assert_state({STATE::GHOST, STATE::DISGUISE});
        if (this->state() != STATE::RIDING)
            throw std::runtime_error(_TEXT(MESSAGE_RIDE_UNRIDE));

        auto  mob_table = table::mob;
        auto& model     = mob_table[fb::model::const_value::mob::horse];
        auto  horse     = this->server.make<mob>(model, mob::initial_params{.alive = true});
        std::ignore     = co_await horse->map(this->_map, this->front_position());

        this->state(STATE::NORMAL);
        this->message(_TEXT(MESSAGE_RIDE_OFF));
    }
    catch (std::exception& e)
    {
        this->message(e.what());
    }
}

bool character::alive() const
{
    return this->_state != STATE::GHOST;
}

bool character::condition(const std::vector<fb::model::dsl>& conditions) const
{
    for (auto& dsl : conditions)
    {
        switch (dsl.header)
        {
        case DSL::level:
        {
            auto params = fb::model::dsl::level(dsl.params);
            if (params.min.has_value() && *params.min > this->_level)
                return false;

            if (params.max.has_value() && *params.max < this->_level)
                return false;
        }

        break;

        case DSL::gender:
        {
            auto params = fb::model::dsl::gender(dsl.params);
            if (params.value != this->_gender)
                return false;
        }

        break;

        case DSL::strength:
        {
            auto params = fb::model::dsl::strength(dsl.params);
            if (params.value > this->stat.str())
                return false;
        }

        break;

        case DSL::intelligence:
        {
            auto params = fb::model::dsl::intelligence(dsl.params);
            if (params.value > this->stat.intelligence())
                return false;
        }

        break;

        case DSL::dexterity:
        {
            auto params = fb::model::dsl::dexterity(dsl.params);
            if (params.value > this->stat.dex())
                return false;
        }

        break;

        case DSL::promotion:
        {
            auto params = fb::model::dsl::promotion(dsl.params);
            if (params.value > this->_promotion)
                return false;
        }

        break;

        case DSL::class_t:
        {
            auto params = fb::model::dsl::class_t(dsl.params);
            if (params.value != this->_class)
                return false;
        }

        break;

        case DSL::role:
        {
            auto params = fb::model::dsl::role(dsl.params);
            if (params.value > this->_role)
                return false;
        }

        break;
        }
    }

    return true;
}

void character::message(std::string_view message, MESSAGE_TYPE type)
{
    this->listener.on_message(*this, message, type);
}

async::task<void> character::whisper(std::string receiver_name, std::string message)
{
    // Client chat modes: "!" = clan, "!!" = group, "!!!" = mutual friends.
    // These are not real whispers; they reuse C2S whisper with a special target name.
    if (receiver_name == "!" || receiver_name == "!!" || receiver_name == "!!!")
    {
        auto filtered   = fb::model::table::blocked_word->filter(message);
        auto class_name = std::string{};
        table::promotion->class2name(this->cls(), this->promotion(), class_name);

        auto text = std::format("<!{}({})> {}", this->name(), class_name, filtered);

        if (receiver_name == "!")
        {
            if (this->clan.id().has_value() == false)
            {
                this->message(_TEXT(MESSAGE_CLAN_NOT_JOINED), MESSAGE_TYPE::NOTIFY);
                co_return;
            }

            auto cid                = this->clan.id().value();
            auto log_data           = Json::Value();
            log_data["sender_id"]   = static_cast<Json::Int64>(this->id);
            log_data["sender_name"] = this->name();
            log_data["clan_id"]     = static_cast<Json::Int64>(cid);
            log_data["message"]     = filtered;

            co_await this->server.clans.broadcast(this->world(), cid, text, MESSAGE_TYPE::BROWN);
            this->server.log.write("clan_chat", log_data);
        }
        else if (receiver_name == "!!")
        {
            if (this->group.id().has_value() == false)
            {
                this->message(_TEXT(MESSAGE_GROUP_NOT_JOINED), MESSAGE_TYPE::NOTIFY);
                co_return;
            }

            auto gid                = this->group.id().value();
            auto log_data           = Json::Value();
            log_data["sender_id"]   = static_cast<Json::Int64>(this->id);
            log_data["sender_name"] = this->name();
            log_data["group_id"]    = static_cast<Json::Int64>(gid);
            log_data["message"]     = filtered;

            co_await this->server.groups.broadcast(this->world(), gid, text, MESSAGE_TYPE::YELLOW);
            this->server.log.write("group_chat", log_data);
        }
        else
        {
            if (this->friends.has_mutual() == false)
            {
                this->message(_TEXT(MESSAGE_FRIEND_CHAT_NO_MUTUAL), MESSAGE_TYPE::NOTIFY);
                co_return;
            }

            auto log_data           = Json::Value();
            log_data["sender_id"]   = static_cast<Json::Int64>(this->id);
            log_data["sender_name"] = this->name();
            log_data["message"]     = filtered;

            this->message(text, MESSAGE_TYPE::NOTIFY);
            if (co_await this->friends.broadcast(text, MESSAGE_TYPE::NOTIFY, true) == false)
                this->message(_TEXT(MESSAGE_REQUEST_UNCONFIRMED), MESSAGE_TYPE::NOTIFY);

            this->server.log.write("friend_chat", log_data);
        }

        co_return;
    }

    if (this->options.enabled(OPTION::WHISPER) == false)
        throw std::runtime_error(_TEXT(MESSAGE_WHISPER_DISABLED_MINE));

    auto map = this->map();
    if (this->role() == ROLE::USER && map != nullptr && ENUM_IN(map->model().option, MAP_OPTION::DISABLE_WHISPER))
        throw std::runtime_error(_TEXT(MESSAGE_WHISPER_DISABLED_AREA));

    message = fb::model::table::blocked_word->filter(message);

    auto sender_name = this->name();

    auto current_thread = this->server.threads.current();
    if (current_thread != nullptr)
    {
        auto params   = current_thread->template data<thread_params>();
        auto receiver = params->characters.address(receiver_name).here();
        if (receiver != nullptr)
        {
            if (receiver->hidden(*this))
                throw std::runtime_error(_TEXT(MESSAGE_USER_NOT_LOGIN, receiver_name));

            if (receiver->options.enabled(OPTION::WHISPER) == false)
                throw std::runtime_error(_TEXT(MESSAGE_WHISPER_DISABLED_TARGET, receiver_name));

            if (receiver->whisper_block.contains(sender_name))
                throw std::runtime_error(_TEXT(MESSAGE_WHISPER_DISABLED_TARGET, receiver_name));

            auto target_name = receiver->name();
            receiver->message(std::format("{}\" {}", sender_name, message), MESSAGE_TYPE::NOTIFY);
            this->message(std::format("{}< {}", target_name, message), MESSAGE_TYPE::NOTIFY);

            auto log_data             = Json::Value();
            log_data["sender_id"]     = static_cast<Json::Int64>(this->id);
            log_data["sender_name"]   = sender_name;
            log_data["receiver_id"]   = static_cast<Json::Int64>(receiver->id);
            log_data["receiver_name"] = target_name;
            log_data["message"]       = message;
            this->server.log.write("whisper", log_data);
            co_return;
        }
    }

    auto   world = this->world();
    auto&& resp  = co_await this->server.http.post("internal", "/in-game/whisper", internal_reqs::Whisper{world, sender_name, receiver_name, message});

    character::container::assert_whisper(resp.error, resp.to);

    // A receiver on this host is skipped by the AMQP whisper handler (same host id), so send it here.
    // The delivery runs on the receiver's thread on its own, so the sender never leaves its thread.
    this->server.characters.address(resp.to).post([from = resp.from, to = resp.to, text = resp.message](character& receiver) {
        receiver.message(std::format("{}\" {}", from, text), MESSAGE_TYPE::NOTIFY);

        auto recv_log             = Json::Value();
        recv_log["sender_name"]   = from;
        recv_log["receiver_id"]   = static_cast<Json::Int64>(receiver.id);
        recv_log["receiver_name"] = to;
        recv_log["message"]       = text;
        receiver.server.log.write("whisper", recv_log);
    });

    this->message(std::format("{}< {}", receiver_name, message), MESSAGE_TYPE::NOTIFY);

    auto log_data             = Json::Value();
    log_data["sender_id"]     = static_cast<Json::Int64>(this->id);
    log_data["sender_name"]   = sender_name;
    log_data["receiver_name"] = receiver_name;
    log_data["message"]       = message;
    this->server.log.write("whisper", log_data);
}

fb::thread* character::thread() const
{
    auto thread = this->_thread.load();
    if (thread != nullptr)
        return thread;
    else
        return this->server.threads.modular(this->id);
}

void character::thread(fb::thread* value)
{
    this->_thread = value;
}

void character::assert_thread() const
{
    object::assert_thread();
}

void character::update(UPDATE_STATE_LEVEL value)
{
    if (this->_batch_mode)
    {
        this->_pending_update |= value;
        return;
    }

    this->listener.on_update(*this, value);
    if (this->spectate != nullptr && (value & UPDATE_STATE_LEVEL::ALL) != UPDATE_STATE_LEVEL::MINIMUM)
        this->spectate->show();
}

void character::kill(DESTROY_TYPE destroy_type)
{
    life::kill(destroy_type);
    this->state(STATE::GHOST);
}

async::task<void> character::settle_death(std::shared_ptr<fb::game::object> killer)
{
    // Root cause of death_warp / thread assert failures on the attack path:
    // co_await object::map() (death_warp) switches the *current* coroutine onto
    // the destination map thread. If that await runs inside the attacker's
    // damage_to pipeline, the attacker coroutine leaves its map thread and
    // later assert_thread / settle work breaks.
    //
    // Correct flow: await death_penalty on the death map thread (same thread as
    // the kill), become ghost, then enqueue death_warp so map() only migrates
    // a dedicated coroutine — never the attacker's damage pipeline.
    if (this->_settling_death || this->state() == STATE::GHOST)
        co_return;

    this->_settling_death = true;
    try
    {
        if (killer != nullptr && killer->is(OBJECT_TYPE::CHARACTER))
        {
            auto lua = this->server.lua.open("scripts/interaction.lua", "on_character_kill");
            if (lua)
            {
                lua->pushobject(*killer);
                lua->pushobject(*this);
                try
                {
                    std::ignore = co_await fb::lua::call(std::move(lua), 2);
                }
                catch (std::exception& e)
                {
                    fb::logger::warn("on_character_kill failed: {}", e.what());
                }
                catch (...)
                {
                    fb::logger::warn("on_character_kill failed");
                }
            }
        }

        life::kill(DESTROY_TYPE::DEAD);
        if (this->trade != nullptr)
            this->trade->cancel(*this);

        co_await this->companions.clear();
        co_await this->death_penalty();
        this->state(STATE::GHOST);
        this->handle_death(killer);
        this->enqueue_death_warp();
    }
    catch (...)
    {
        this->_settling_death = false;
        throw;
    }

    this->_settling_death = false;
}

bool character::settling_death() const
{
    return this->_settling_death;
}

void character::handle_death(std::shared_ptr<fb::game::object> killer)
{
    this->listener.on_dead(*this, killer);

    auto log_data              = Json::Value();
    log_data["character_id"]   = static_cast<Json::Int64>(this->id);
    log_data["character_name"] = this->name();
    log_data["level"]          = this->level();
    auto map                   = this->map();
    if (map != nullptr)
    {
        log_data["map"]        = map->model().id;
        log_data["position_x"] = this->position().x;
        log_data["position_y"] = this->position().y;
    }

    if (killer != nullptr && killer->is(OBJECT_TYPE::CHARACTER))
    {
        auto& killer_ch         = static_cast<character&>(*killer);
        log_data["killer_id"]   = static_cast<Json::Int64>(killer_ch.id);
        log_data["killer_name"] = killer_ch.name();
    }

    this->server.log.write("death", log_data);

    auto session = this->matchmaker.session();
    if (session != nullptr)
        session->on_death(*this, killer);
}

void character::enqueue_death_warp()
{
    if (this->matchmaker.session() != nullptr)
        return;

    character::container::address(this->shared_from_this_as<character>()).post([](character& self) {
        return self.death_warp();
    });
}

async::task<void> character::death_warp()
{
    auto map = this->map();
    if (map == nullptr)
        co_return;

    auto& death_warp = map->model().death_warp;
    if (death_warp.has_value() == false || death_warp->header != DSL::map)
        co_return;

    auto params     = fb::model::dsl::map(death_warp->params);
    auto target_map = this->server.maps[params.id];
    if (target_map == nullptr)
        co_return;

    static thread_local auto random_engine = std::mt19937(std::random_device{}());

    auto x = params.x;
    auto y = params.y;
    if (params.right > params.x)
        x = static_cast<uint16_t>(std::uniform_int_distribution<int>(params.x, params.right)(random_engine));

    if (params.bottom > params.y)
        y = static_cast<uint16_t>(std::uniform_int_distribution<int>(params.y, params.bottom)(random_engine));

    std::ignore = co_await this->map(target_map, fb::model::point16_t(x, y));
    co_return;
}

async::task<void> character::reward_kill(uint32_t id, const mob_vector& mobs)
{
    auto self = this->shared_from_this_as<character>();
    co_await this->collections.try_unlock(id);

    for (auto& m : mobs)
    {
        auto exp = co_await this->server.actors.address(m).enter([](mob& target) {
            return target.total_exp();
        });

        if (exp.has_value())
            this->award_exp(exp.value());
    }

    auto path = std::format("scripts/mob/{}.lua", id);
    auto func = "on_mob_kill";
    auto lua  = this->server.lua.open(path, func);
    if (!lua)
        co_return;

    lua->pushobject(*self);
    lua->new_table();
    for (auto i = 0; i < static_cast<int>(mobs.size()); i++)
    {
        lua->pushobject(*mobs[i]);
        lua->rawseti(-2, i + 1);
    }

    try
    {
        std::ignore = co_await fb::lua::call(std::move(lua), 2);
    }
    catch (std::exception& e)
    {
        fb::logger::fatal("error in ON_MOB_KILL_{}: {}", id, e.what());
    }
    catch (...)
    {
        fb::logger::fatal("unknown error in ON_MOB_KILL_{}", id);
    }
}

void character::award_exp(uint64_t exp)
{
    auto& group_id = this->group.id();
    auto  map      = this->map();

    auto nears = std::vector<std::weak_ptr<character>>{};
    if (group_id.has_value() && map != nullptr)
    {
        auto guard = this->server.groups.try_enter_read(group_id.value());
        if (guard.has_value() && guard->value() != nullptr)
            nears = guard->value()->nears(*map, this->position());

        std::erase_if(nears, [](const auto& member) {
            auto shared_ptr = member.lock();
            return shared_ptr == nullptr || shared_ptr->alive() == false;
        });
    }

    if (nears.empty())
    {
        this->add_exp(exp, true, true);
    }
    else
    {
        using group_value = fb::model::const_value::group;

        auto members = std::vector<std::shared_ptr<character>>{};
        for (auto& member : nears)
        {
            auto shared_ptr = member.lock();
            if (shared_ptr != nullptr)
                members.push_back(shared_ptr);
        }

        auto rate    = 1.0;
        auto classes = std::vector<CLASS>{};
        auto top     = 0;
        for (auto& member : members)
        {
            top = std::max(top, member->level() + member->promotion() * group_value::PROMOTION_LEVEL_STEP);
            if (members.size() < 2 || std::find(classes.begin(), classes.end(), member->cls()) != classes.end())
                continue;

            classes.push_back(member->cls());
            switch (member->cls())
            {
            case CLASS::POET:
                rate += group_value::POET_EXP_BONUS;
                break;

            case CLASS::WARRIOR:
                rate += group_value::WARRIOR_EXP_BONUS;
                break;

            case CLASS::ROGUE:
                rate += group_value::ROGUE_EXP_BONUS;
                break;

            case CLASS::MAGE:
                rate += group_value::MAGE_EXP_BONUS;
                break;

            default:
                break;
            }
        }

        if (members.size() > 1)
            rate += group_value::GROUP_EXP_BONUS;

        auto weights = std::vector<double>{};
        auto sum     = 0.0;
        for (auto& member : members)
        {
            auto gap = top - (member->level() + member->promotion() * group_value::PROMOTION_LEVEL_STEP);
            weights.push_back(std::pow(group_value::LEVEL_EXP_DECAY, gap));
            sum += weights.back();
        }

        auto total = static_cast<double>(exp) * rate;
        for (auto index = size_t{0}; index < members.size(); index++)
        {
            auto share = std::min(total * weights[index] / sum, static_cast<double>(exp));
            members[index]->add_exp(static_cast<uint64_t>(share), true, true);
        }
    }
}

void character::hit(uint64_t value, const std::shared_ptr<life>& attacker, const damage_opts& opts, damage_settle& settle)
{
    if (opts.shared == false && this->companions.share_hit(*this, value, attacker, opts, settle))
        return;

    auto alive = this->alive();
    life::hit(value, attacker, opts, settle);
    if (alive && attacker != nullptr && this->stat.hp() != 0)
        settle.worn_characters.push_back(this->shared_from_this_as<character>());

    // Defer kill/death_warp until after invoke_on_mob_damaged so later target
    // checks still see a stable thread affinity for this attack frame.
    if (this->stat.hp() == 0 && this->state() != STATE::GHOST && this->settling_death() == false)
        settle.dead_characters.push_back(this->shared_from_this_as<character>());
}

fb::protocol::internal::Character character::to_protocol() const
{
    if (!this->_first_login_date.has_value())
        this->_first_login_date = this->server.now();

    auto dto             = fb::protocol::internal::Character();
    dto.id               = this->id;
    dto.world            = this->_world;
    dto.name             = this->_name;
    dto.birth            = this->_birthday;
    dto.created_date     = this->_created_date.to_string();
    dto.updated_date     = this->server.now().to_string();
    dto.first_login_date = this->_first_login_date->to_string();
    dto.role             = static_cast<uint8_t>(this->_role);
    dto.hair             = this->_hair;
    dto.face             = this->_face;
    dto.ridable_id       = this->_ridable_id;
    dto.color            = this->_color;
    dto.gender           = static_cast<uint8_t>(this->_gender);
    dto.nation           = static_cast<uint8_t>(this->_nation);
    dto.divine_beast     = static_cast<uint8_t>(this->_divine_beast);
    dto.direction        = static_cast<uint8_t>(this->_direction);
    dto.state            = static_cast<uint8_t>(this->_state);
    dto.class_type       = static_cast<uint8_t>(this->_class);
    dto.promotion        = this->_promotion;
    dto.level            = this->_level;
    dto.exp              = this->_experience;
    dto.money            = this->_money;
    dto.deposited_money  = this->items.deposited();
    if (this->_mimicry.has_value())
    {
        auto const& p         = this->_mimicry.value();
        auto        state_opt = p.state.has_value() ? std::optional<uint8_t>(static_cast<uint8_t>(p.state.value())) : std::optional<uint8_t>();
        dto.mimicry           = fb::protocol::internal::Mimicry(static_cast<uint8_t>(p.gender),
                                                      state_opt,
                                                      p.hair,
                                                      p.hair_color,
                                                      p.weapon,
                                                      p.weapon_color,
                                                      p.armor,
                                                      p.armor_color,
                                                      p.shield,
                                                      p.shield_color,
                                                      p.disguise);
    }
    else
    {
        dto.mimicry = std::nullopt;
    }

    dto.hp               = this->stat.hp();
    dto.base_hp          = this->stat.base_hp();
    dto.additional_hp    = 0;
    dto.mp               = this->stat.mp();
    dto.base_mp          = this->stat.base_mp();
    dto.additional_mp    = 0;
    dto.strength         = this->stat.base_str();
    dto.dexterity        = this->stat.base_dex();
    dto.intelligence     = this->stat.base_int();
    dto.weapon_color     = this->_weapon_color;
    dto.helmet_color     = std::nullopt;
    dto.armor_color      = this->_armor_color;
    dto.shield_color     = this->_shield_color;
    dto.ring_left_color  = std::nullopt;
    dto.ring_right_color = std::nullopt;
    dto.aux_top_color    = std::nullopt;
    dto.aux_bot_color    = std::nullopt;
    dto.title            = this->_title;
    dto.speed            = this->stat.base_speed();
    dto.reputation       = this->_reputation;
    this->home.to_protocol(dto);
    this->evaluation.to_protocol(dto);

    for (auto& [_, buff] : this->buffs)
    {
        auto remaining_ms = buff->remaining().total_milliseconds();
        if (remaining_ms < 0)
            remaining_ms = 0;

        // `internal::Buff.time` is seconds, not milliseconds.
        auto remaining_s = static_cast<uint32_t>(remaining_ms / 1000);
        dto.buffs.push_back({buff->model().id, remaining_s});
    }

    return dto;
}

void character::browse_ch(const character& ch)
{
    this->listener.on_browse_character(*this, ch);
}

void character::item_tooltip(const item& item, uint16_t position)
{
    this->listener.on_item_tooltip(*this, item, position);
}

async::task<void> character::show_user_list()
{
    co_await this->listener.on_show_user_list(*this);
}

void character::show_world_map(uint32_t id, uint16_t index)
{
    this->_world_map = std::make_pair(id, index);
    this->listener.on_show_world_map(*this, id, index);
}

std::optional<std::pair<uint32_t, uint16_t>> character::close_world_map()
{
    return std::exchange(this->_world_map, std::nullopt);
}

void character::timer(uint32_t time, TIMER_TYPE type)
{
    this->listener.on_timer(*this, time, type);
}

void character::weather(WEATHER_TYPE weather)
{
    this->listener.on_weather(*this, weather);
}

void character::ping(uint32_t token)
{
    this->listener.on_ping(*this, token);
}

void character::save_ack()
{
    this->listener.on_save(*this);
}

void character::bulk_objects_update(const std::vector<object*>& objects)
{
    this->listener.on_bulk_update(*this, objects);
}

void character::ad(uint32_t width, uint32_t height, std::string_view url, uint8_t time)
{
    this->listener.on_ad(*this, width, height, url, time);
}

void character::web(uint8_t type, std::string_view url, std::string_view message)
{
    this->listener.on_web(*this, type, url, message);
}

void character::ui(uint8_t screen)
{
    this->listener.on_ui(*this, screen);
}

void character::item_throw_confirm(uint8_t slot)
{
    this->listener.on_item_throw_confirm(*this, slot);
}

void character::freeze(bool value)
{
    this->listener.on_freeze(*this, value);
}

void character::holyday_screen(uint8_t screen, uint8_t hair, fb::model::enum_value::DIRECTION direction, const fb::model::point<uint8_t>& position)
{
    this->listener.on_holyday_screen(*this, screen, hair, direction, position);
}

void character::update_id()
{
    this->listener.on_update_id(*this);
}

void character::weapon_damage(uint16_t value)
{
    this->_weapon_damage = value;
}

uint16_t character::weapon_damage() const
{
    return this->_weapon_damage;
}

async::task<void> character::on_gear_changed(EQUIPMENT_PARTS parts)
{
    if (parts == EQUIPMENT_PARTS::WEAPON || parts == EQUIPMENT_PARTS::SHIELD)
        this->bow.cancel();

    if (parts == EQUIPMENT_PARTS::WEAPON && this->_weapon_damage > 0)
    {
        this->message(_TEXT(SCRIPT_INTERACTION_94D6FE5F));
        this->_weapon_damage = 0;
    }

    co_await this->buffs.fade(false);
}

void character::detect(bool value)
{
    this->_detect = value;

    for (auto& obj : this->nears(OBJECT_TYPE::CHARACTER))
    {
        auto ch = obj.cast<fb::game::character>();
        if (ch->state() != STATE::CLOACK && ch->state() != STATE::ADV_CLOACK)
            continue;

        ch->show(*this);
    }
}

bool character::detect() const
{
    return this->_detect;
}

void character::bright(uint8_t value)
{
    this->listener.on_bright(*this, value);
}

bool character::super_hide() const
{
    return this->_super_hide;
}

void character::super_hide(bool enabled)
{
    this->_super_hide = enabled;
    if (enabled)
    {
        for (auto& obj : this->nears(OBJECT_TYPE::CHARACTER))
        {
            if (this->hidden(*obj))
                this->hide(*obj);
            else
                this->update_external(*obj);
        }
    }
    else
    {
        for (auto& obj : this->nears(OBJECT_TYPE::CHARACTER))
        {
            this->update_external(*obj);
        }
    }
}

bool character::hidden() const
{
    return this->hidden(ROLE::USER);
}

bool character::hidden(const fb::game::object& target) const
{
    if (this->watching.lock() != nullptr && target.is(OBJECT_TYPE::CHARACTER) == false)
        return true;

    if (target.is(OBJECT_TYPE::CHARACTER))
        return this->hidden(static_cast<const fb::game::character&>(target).role());
    else
        return this->hidden();
}

bool character::hidden(ROLE role) const
{
    if (this->role() <= role)
        return false;

    return this->super_hide() || this->watching.lock() != nullptr;
}

void character::refresh_concealment()
{
    auto map = this->map();
    if (map == nullptr)
        return;

    for (auto& obj : map->nears(this->position()))
    {
        if (this->hidden(*obj))
        {
            if (&*obj != this)
                this->hide(*obj);

            continue;
        }

        this->update_external(*obj);
    }
}

void character::show()
{
    object::show();
    this->introduce();
}

void character::update_external()
{
    object::update_external();
    this->introduce();
}

void character::introduce()
{
    if (this->spectate != nullptr)
        this->spectate->introduce();
}

void character::watch(const fb::game::spectate& session, const character_status& status, const std::shared_ptr<const character_profile>& profile, uint64_t revision, std::string_view name)
{
    if (this->watching.lock().get() != &session || this->map() == nullptr || revision <= this->view.revision)
        return;

    auto before = std::exchange(this->view, {.revision = revision, .cls = status.cls, .profile = profile, .buffs = status.buffs, .blind = status.blind});
    this->listener.on_watch(*this, before, status, name);
}

bool character::blind() const
{
    if (this->watching.lock() != nullptr)
        return this->view.blind;

    return this->cc.contains(CROWD_CONTROL::SIGHT);
}

void character::unwatch(const fb::game::spectate& session)
{
    if (this->watching.lock().get() != &session)
        return;

    this->watching.reset();
    auto before = std::exchange(this->view, {});
    this->refresh_concealment();
    if (this->transferring() && this->map() == nullptr)
        return;

    this->update(UPDATE_STATE_LEVEL::ALL);
    this->update_id();
    this->listener.on_unwatch(*this, before);
    this->update_internal();
    this->update_buff();
}

void character::update_last_afk_time()
{
    this->_last_afk_time = this->server.now();
}

fb::model::datetime& character::last_afk_time()
{
    return this->_last_afk_time;
}

async::task<void> character::death_penalty()
{
    auto map = this->map();
    if (map == nullptr || ENUM_IN(map->model().option, MAP_OPTION::DISABLE_DIE_PENALTY) == false)
        co_await this->death_loss();

    // Buffs always clear on death, even when the map disables other penalties.
    auto buff_keys = std::vector<uint32_t>{};
    for (auto& [k, v] : this->buffs)
    {
        buff_keys.push_back(k);
    }

    for (auto k : buff_keys)
    {
        std::ignore = co_await this->buffs.remove(k);
    }
}

async::task<void> character::death_loss()
{
    auto money = this->money();
    if (money > 0)
    {
        this->money_reduce(money);

        auto cash_shared = this->server.make<fb::game::cash>(money);
        auto cash        = cash_shared.get();
        cash->death_uid(this->id);
        std::ignore = co_await cash->map(this->map(), this->position());
    }

    co_await this->items.drop_on_death();

    auto cls   = this->cls();
    auto level = this->level();
    if (table::ability->contains(cls) && table::ability[cls].contains(level) && table::ability[cls].contains(level - 1))
    {
        auto penalty = uint64_t(table::ability[cls][level].exp * fb::model::const_value::death_penalty::exp);
        auto base    = table::ability->stacked_exp(cls, level - 1);
        auto gained  = this->exp() > base ? this->exp() - base : uint64_t{0};

        penalty = std::min(gained, penalty);
        if (penalty > 0)
        {
            this->exp(this->exp() - penalty);
            this->message(_TEXT(MESSAGE_EXP_LOST, penalty));
        }
    }
}

async::task<bool> character::reward(const std::vector<fb::model::dsl>& reward)
{
    if (this->items.is_rewardable(reward) == false)
        co_return false;

    auto money = uint64_t{0};
    auto exp   = uint64_t{0};
    for (auto& item : reward)
    {
        switch (item.header)
        {
        case fb::model::enum_value::DSL::item:
        {
            auto  params     = fb::model::dsl::item(item.params);
            auto  item_table = table::item;
            auto& model      = item_table[params.id];
            auto  capacity   = std::max<uint32_t>(model.capacity, 1);
            auto  remaining  = std::max<uint32_t>(params.count, 1);
            auto  uid        = params.uid;
            // The item constructor clamps the count to capacity, so a larger reward is made in pieces.
            while (remaining > 0)
            {
                auto piece  = std::min(remaining, capacity);
                remaining  -= piece;

                auto item = model.make(this->server, piece);
                if (params.durability.has_value())
                    item->durability(params.durability.value());

                if (uid.has_value())
                    item->uid(uid.value());

                item->custom_name(params.custom_name);
                uid.reset();

                std::ignore = co_await this->items.add(item);
                if (item->empty() == false && this->items.index(item) == 0xFF)
                    std::ignore = co_await item->map(this->map(), this->position());
            }

            break;
        }

        case fb::model::enum_value::DSL::money:
        {
            auto params  = fb::model::dsl::money(item.params);
            money       += params.value;
            break;
        }

        case fb::model::enum_value::DSL::exp:
        {
            auto params  = fb::model::dsl::exp(item.params);
            exp         += params.value;
            break;
        }

        default:
            break;
        }
    }

    if (exp > 0)
        this->add_exp(exp, false, true);

    if (money > 0)
        this->money_add(money);

    co_return true;
}

std::shared_ptr<fb::socket<character>> character::socket_ptr() const
{
    return this->_socket.lock();
}

fb::game::character::ping_state_t& character::ping_state()
{
    return this->_ping_state;
}

std::shared_ptr<fb::game::appearance> character::appearance() const
{
    if (this->_mimicry.has_value())
    {
        auto ptr   = std::make_shared<character_appearance<>>(this->_mimicry.value());
        ptr->speed = this->stat.speed();
        return ptr;
    }

    return std::make_shared<character_appearance<>>(character_appearance<>::from(*this));
}

bool character::portrait() const
{
    return true;
}
