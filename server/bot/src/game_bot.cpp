#include <fb/bot/game_bot.h>

#include <fb/bot/brain/brain.h>
#include <fb/bot/crew/herd.h>
#include <fb/bot/crew/hoard.h>
#include <fb/bot/load/game_controller.h>
#include <fb/encoding.h>

#include <algorithm>
#include <array>
#include <cstdlib>
#include <charconv>
#include <chrono>
#include <cstddef>
#include <cstdint>
#include <exception>
#include <format>
#include <functional>
#include <iomanip>
#include <iostream>
#include <map>
#include <memory>
#include <optional>
#include <random>
#include <set>
#include <sstream>
#include <stdexcept>
#include <string>
#include <string_view>
#include <tuple>
#include <unordered_map>
#include <unordered_set>
#include <utility>
#include <vector>

using namespace fb::bot;

namespace game_reqs = fb::protocol::game::request;
namespace game_resp = fb::protocol::game::response;

constexpr auto BEAST_NAMES = std::array<std::string_view, 4>{"주작", "백호", "현무", "청룡"};

game_bot::game_bot(bot_controller<game_bot>& bot_controller, uint32_t id) :
    bot<game_bot>(bot_controller, id)
{ }

game_bot::game_bot(bot_controller<game_bot>& bot_controller, uint32_t id, const fb::stream& params) :
    game_bot(bot_controller, id)
{
    auto reader   = fb::stream_reader<big_endian>(params);
    auto enc_type = reader.read<uint8_t>();
    auto key_size = reader.read<uint8_t>();
    auto enc_key  = std::make_unique<uint8_t[]>(key_size);
    reader.read(enc_key.get(), key_size);
    this->encryption(enc_type, enc_key.get());
    this->_transfer_buffer = params;

    std::ignore = reader.read<uint8_t>();
    auto packed = reader.read<uint16_t>();
    if (fb::protocol::is_supported(packed))
        this->profile(client_profile{.version = static_cast<fb::protocol::CLIENT_VERSION>(packed)});
}

game_bot::~game_bot()
{
    fb::bot::crew::herd::leave(this->id);
    fb::bot::crew::hoard::leave(this->id);
}

// Game state accessor implementations
uint32_t game_bot::oid() const
{
    return this->_oid;
}

void game_bot::set_oid(uint32_t value)
{
    this->_oid = value;
}

uint16_t game_bot::map() const
{
    return this->_map;
}

void game_bot::set_map(uint16_t value)
{
    this->_instance_slot.reset();
    auto moved = this->_map != value;
    this->_map = value;
    if (moved)
        this->announce("map");
}

point<uint16_t> game_bot::position() const
{
    return this->_position;
}

void game_bot::set_position(const point<uint16_t>& value)
{
    this->_position     = value;
    this->_has_position = true;
}

bool game_bot::has_position() const
{
    return this->_has_position;
}

bool game_bot::inited() const
{
    return this->_inited;
}

void game_bot::inited(bool value)
{
    this->_inited = value;
}

bool game_bot::quit() const
{
    return this->_quit;
}

std::chrono::milliseconds game_bot::away() const
{
    return this->_away;
}

void game_bot::away(std::chrono::milliseconds value)
{
    this->_away = value;
}

void game_bot::leave()
{
    this->_quit = true;
    this->close();
}

bool game_bot::accepts(const fb::protocol::header& packet) const
{
    if (this->_brain.expired())
        return true;

    auto command = fb::protocol::visit_client_version(this->client_version(), [&packet]<fb::protocol::CLIENT_VERSION V>() {
        auto chat = dynamic_cast<const game_reqs::chat<V>*>(&packet);
        return chat != nullptr && chat->message.starts_with('/');
    });

    if (command)
        fb::logger::warn("bot={} command blocked while a brain is attached", this->name());

    return command == false;
}

std::shared_ptr<brain> game_bot::attached() const
{
    return this->_brain.lock();
}

void game_bot::attached(const std::shared_ptr<brain>& value)
{
    this->_brain = value;
}

const fb::stream& game_bot::transfer_buffer() const
{
    return this->_transfer_buffer;
}

uint32_t game_bot::transfer_from_bot_id() const
{
    return this->_transfer_from_bot_id;
}

void game_bot::set_transfer_from_bot_id(uint32_t value)
{
    this->_transfer_from_bot_id = value;
}

const std::optional<fb::bot::credential>& game_bot::credential() const
{
    return this->_credential;
}

void game_bot::credential(const std::optional<fb::bot::credential>& value)
{
    this->_credential = value;
}

DIRECTION game_bot::direction() const
{
    return this->_direction;
}

void game_bot::set_direction(DIRECTION value)
{
    this->_direction = value;
}

// Additional state accessor implementations
uint16_t game_bot::look() const
{
    return this->_look;
}

void game_bot::set_look(uint16_t value)
{
    this->_look = value;
}

uint8_t game_bot::color() const
{
    return this->_color;
}

void game_bot::set_color(uint8_t value)
{
    this->_color = value;
}

bool game_bot::is_dead() const
{
    return this->_dead;
}

void game_bot::set_dead(bool value)
{
    this->_dead = value;
}

void game_bot::notice(std::string_view kind, uint32_t oid)
{
    auto attached = this->attached();
    if (attached != nullptr)
        attached->notice(*this, kind, oid);
}

void game_bot::set_accessories(std::vector<std::pair<uint16_t, uint8_t>> value)
{
    auto changed       = this->_accessories != value;
    this->_accessories = std::move(value);
    if (changed)
        this->announce("equipment");
}

const std::vector<std::pair<uint16_t, uint8_t>>& game_bot::accessories() const
{
    return this->_accessories;
}

void game_bot::forget_death()
{
    this->_last_death.reset();
    this->announce("death");
}

const std::optional<game_bot::death_record>& game_bot::last_death() const
{
    return this->_last_death;
}

// Buff management method implementations
void game_bot::count_down(std::string_view name, std::chrono::milliseconds left)
{
    auto key = std::string(name);
    if (left.count() <= 0)
        this->_countdowns.erase(key);
    else
        this->_countdowns.insert_or_assign(key, std::chrono::steady_clock::now() + left);
}

void game_bot::hear(std::string_view text)
{
    if (text == _TEXT(MESSAGE_SPELL_ALREADY_APPLIED))
        this->_refused = std::chrono::steady_clock::now();
    else if (text == _TEXT(SCRIPT_LIB_SPELL_E0AA2446))
        this->_ineffective = std::chrono::steady_clock::now();

    for (auto& [slot, spell] : this->_spells)
    {
        if (text == _TEXT(MESSAGE_SPELL_CAST, spell.name))
            this->_casts.insert_or_assign(spell.name, std::chrono::steady_clock::now());
    }

    auto strip = [text](const std::string& form) -> std::optional<std::pair<std::string_view, std::string_view>> {
        auto first  = form.find('\x01');
        auto second = form.find('\x02');
        auto head   = std::string_view(form).substr(0, first);
        auto glue   = second == std::string::npos ? std::string_view{} : std::string_view(form).substr(first + 1, second - first - 1);
        auto tail   = std::string_view(form).substr((second == std::string::npos ? first : second) + 1);
        if (first == std::string::npos || text.size() <= head.size() + tail.size() || text.starts_with(head) == false || text.ends_with(tail) == false)
            return std::nullopt;

        auto body = text.substr(head.size(), text.size() - head.size() - tail.size());
        if (second == std::string::npos)
            return std::pair{body, std::string_view{}};

        auto cut = body.rfind(glue);
        if (cut == std::string_view::npos)
            return std::nullopt;

        return std::pair{body.substr(0, cut), body.substr(cut + glue.size())};
    };

    if (auto found = strip(_TEXT(MESSAGE_SPELL_DELAY, "\x01")); found.has_value())
    {
        auto left = uint32_t{0};
        if (std::from_chars(found->first.data(), found->first.data() + found->first.size(), left).ec == std::errc{})
            this->_delayed = delay_notice{std::chrono::steady_clock::now(), std::chrono::seconds(left)};
    }
    else if (auto found = strip(_TEXT(MESSAGE_EQUIPMENT_DURABILITY_REMAINING, "\x01", "\x02")); found.has_value())
    {
        auto left = uint32_t{0};
        if (std::from_chars(found->second.data(), found->second.data() + found->second.size(), left).ec == std::errc{})
            this->_wear.insert_or_assign(std::string(found->first), static_cast<uint8_t>(left));

        this->announce("equipment");
    }
    else if (auto found = strip(_TEXT(MESSAGE_EQUIPMENT_DURABILITY_EXHAUSTED, "\x01")); found.has_value())
    {
        this->_wear.insert_or_assign(std::string(found->first), uint8_t{0});
        this->announce("equipment");
    }
    else if (auto found = strip(_TEXT(MESSAGE_EQUIPMENT_BROKEN, "\x01")); found.has_value())
    {
        this->_wear.erase(std::string(found->first));
        this->announce("equipment");
    }
}

const std::map<std::string, uint8_t>& game_bot::wear() const
{
    return this->_wear;
}

void game_bot::mend()
{
    this->_wear.clear();
    this->announce("equipment");
}

std::optional<std::chrono::milliseconds> game_bot::refused() const
{
    if (this->_refused.has_value() == false)
        return std::nullopt;

    return std::chrono::duration_cast<std::chrono::milliseconds>(std::chrono::steady_clock::now() - this->_refused.value());
}

std::optional<std::chrono::milliseconds> game_bot::ineffective() const
{
    if (this->_ineffective.has_value() == false)
        return std::nullopt;

    return std::chrono::duration_cast<std::chrono::milliseconds>(std::chrono::steady_clock::now() - this->_ineffective.value());
}

const std::optional<game_bot::delay_notice>& game_bot::delayed() const
{
    return this->_delayed;
}

std::map<std::string, std::chrono::milliseconds> game_bot::casts() const
{
    auto now    = std::chrono::steady_clock::now();
    auto result = std::map<std::string, std::chrono::milliseconds>{};
    for (auto& [name, at] : this->_casts)
    {
        result.emplace(name, std::chrono::duration_cast<std::chrono::milliseconds>(now - at));
    }

    return result;
}

std::map<std::string, std::chrono::milliseconds> game_bot::left() const
{
    auto now    = std::chrono::steady_clock::now();
    auto result = std::map<std::string, std::chrono::milliseconds>{};
    for (auto& [name, ends] : this->_countdowns)
    {
        if (ends > now)
            result.emplace(name, std::chrono::duration_cast<std::chrono::milliseconds>(ends - now));
    }

    return result;
}

std::vector<std::string> game_bot::buffs() const
{
    auto now    = std::chrono::steady_clock::now();
    auto result = std::vector<std::string>{};
    for (auto& [name, ends] : this->_countdowns)
    {
        if (ends > now)
            result.push_back(name);
    }

    return result;
}

bool game_bot::has_buff(std::string_view name) const
{
    auto worn = this->buffs();
    return std::find(worn.begin(), worn.end(), name) != worn.end();
}

// Spell management method implementations
void game_bot::update_spell(uint8_t slot, std::string_view name, uint8_t type)
{
    this->_spells[slot] = simple_spell(name, type);
    this->announce("spells");
}

void game_bot::remove_spell(uint8_t slot)
{
    if (this->_spells.erase(slot) > 0)
        this->announce("spells");
}

bool game_bot::has_spell(uint8_t slot) const
{
    return this->_spells.find(slot) != this->_spells.end();
}

const std::map<uint8_t, game_bot::simple_spell>& game_bot::spells() const
{
    return this->_spells;
}

// Character state accessor implementations
uint8_t game_bot::nation() const
{
    return this->_nation;
}

void game_bot::set_nation(uint8_t value)
{
    this->_nation = value;
}

uint8_t game_bot::divine_beast() const
{
    return this->_divine_beast;
}

std::string_view game_bot::beast_name() const
{
    return this->_divine_beast < BEAST_NAMES.size() ? BEAST_NAMES[this->_divine_beast] : std::string_view{};
}

void game_bot::set_divine_beast(uint8_t value)
{
    this->_divine_beast = value;
}

uint64_t game_bot::ask()
{
    auto lock = std::lock_guard(this->_record_mutex);
    return this->_info_told + ++this->_info_asked;
}

void game_bot::told()
{
    auto lock = std::lock_guard(this->_record_mutex);
    this->_info_told++;
    if (this->_info_asked > 0)
        this->_info_asked--;
}

bool game_bot::answered(uint64_t ticket) const
{
    auto lock = std::lock_guard(this->_record_mutex);
    return this->_info_told >= ticket;
}

async::task<bool> game_bot::sync(std::chrono::milliseconds timeout)
{
    try
    {
        auto ticket = this->ask();
        std::ignore = co_await this->request_by_opcode(
            game_resp::internal_info<fb::protocol::CLIENT_VERSION::v550>::opcode,
            this->make<game_reqs::self_info>().get(),
            [this, ticket](const fb::protocol::header&) {
                return this->answered(ticket);
            },
            timeout);
        co_return true;
    }
    catch (const std::exception&)
    {
        co_return false;
    }
}

uint8_t game_bot::level() const
{
    return this->_level;
}

void game_bot::set_level(uint8_t value)
{
    auto changed        = this->_level != value;
    this->_level        = value;
    this->_has_internal = true;
    if (changed)
        this->announce("level");
}

bool game_bot::has_internal() const
{
    return this->_has_internal;
}

void game_bot::set_has_internal(bool value)
{
    this->_has_internal = value;
}

uint32_t game_bot::base_hp() const
{
    return this->_base_hp;
}

void game_bot::set_base_hp(uint32_t value)
{
    this->_base_hp = value;
}

uint32_t game_bot::base_mp() const
{
    return this->_base_mp;
}

void game_bot::set_base_mp(uint32_t value)
{
    this->_base_mp = value;
}

uint8_t game_bot::strength() const
{
    return this->_strength;
}

void game_bot::set_strength(uint8_t value)
{
    this->_strength = value;
}

uint8_t game_bot::intelligence() const
{
    return this->_intelligence;
}

void game_bot::set_intelligence(uint8_t value)
{
    this->_intelligence = value;
}

uint8_t game_bot::dexterity() const
{
    return this->_dexterity;
}

void game_bot::set_dexterity(uint8_t value)
{
    this->_dexterity = value;
}

uint32_t game_bot::hp() const
{
    return this->_hp;
}

void game_bot::set_hp(uint32_t value)
{
    if (value == 0 || (this->_hp == 0 && value > 0))
        fb::logger::debug("[crew:hp0] bot={} from={} to={} state={} at={},{}", this->name(), this->_hp, value, static_cast<int>(this->_state), this->position().x, this->position().y);

    if (value == 0 && this->_hp > 0 && this->_state != STATE::GHOST)
    {
        auto record = death_record{this->map(), this->position(), std::chrono::steady_clock::now(), {}, this->money()};
        for (auto& [_, item] : this->_items)
        {
            record.items[item.name] += item.count;
        }

        this->_dying = std::move(record);
    }
    else if (value > 0)
    {
        this->_dying.reset();
    }

    this->_lost = value < this->_hp ? this->_hp - value : 0;
    this->_hp   = value;
    if (this->watch.notify("hp", {}, fb::lua::value::of(static_cast<lua_Number>(value)), std::chrono::steady_clock::now()))
        this->rouse();
}

void game_bot::on_update_hp()
{
    if (this->_lost == 0)
        return;

    this->_struck = std::chrono::steady_clock::now();
    this->notice("hit");
}

std::chrono::steady_clock::time_point game_bot::struck() const
{
    return this->_struck;
}

uint32_t game_bot::mp() const
{
    return this->_mp;
}

void game_bot::set_mp(uint32_t value)
{
    this->_mp = value;
    if (this->watch.notify("mp", {}, fb::lua::value::of(static_cast<lua_Number>(value)), std::chrono::steady_clock::now()))
        this->rouse();
}

uint32_t game_bot::exp() const
{
    return this->_exp;
}

void game_bot::set_exp(uint32_t value)
{
    this->_exp = value;
}

uint32_t game_bot::money() const
{
    return this->_money;
}

void game_bot::set_money(uint32_t value)
{
    auto changed = this->_money != value;
    this->_money = value;
    if (changed)
        this->announce("money");
}

uint32_t game_bot::crowd_control() const
{
    return this->_crowd_control;
}

void game_bot::set_crowd_control(uint32_t value)
{
    this->_crowd_control = value;
}

uint8_t game_bot::mail_count() const
{
    return this->_mail_count;
}

void game_bot::set_mail_count(uint8_t value)
{
    this->_mail_count = value;
}

std::optional<uint8_t> game_bot::fast_move() const
{
    return this->_fast_move;
}

void game_bot::set_fast_move(uint8_t value)
{
    this->_fast_move = value;
}

uint8_t game_bot::disguised() const
{
    return this->_disguised;
}

void game_bot::set_disguised(uint8_t value)
{
    this->_disguised = value;
}

GENDER game_bot::gender() const
{
    return this->_gender;
}

void game_bot::set_gender(GENDER value)
{
    this->_gender = value;
}

STATE game_bot::state() const
{
    return this->_state;
}

void game_bot::set_state(STATE value)
{
    auto died = value == STATE::GHOST && this->_state != STATE::GHOST && this->_dying.has_value();
    if (value != this->_state && (value == STATE::GHOST || this->_state == STATE::GHOST))
        fb::logger::debug("[crew:ghost] bot={} from={} to={} hp={} dying={} at={},{}", this->name(), static_cast<int>(this->_state), static_cast<int>(value), this->_hp, this->_dying.has_value(), this->position().x, this->position().y);

    auto changed = this->_state != value;
    this->_state = value;
    if (changed)
        this->announce("state");

    if (died)
    {
        this->_last_death     = std::move(this->_dying);
        this->_last_death->at = this->sight.landed(this->position(), this->_last_death->when).value_or(this->position());
        this->_dying.reset();
        auto attached = this->attached();
        if (attached != nullptr)
            attached->die(*this);

        this->notice("dead");
        this->announce("death");
    }
}

uint8_t game_bot::armor_dress() const
{
    return this->_armor_dress;
}

void game_bot::set_armor_dress(uint8_t value)
{
    auto changed       = this->_armor_dress != value;
    this->_armor_dress = value;
    if (changed)
        this->announce("equipment");
}

uint8_t game_bot::armor_color() const
{
    return this->_armor_color;
}

void game_bot::set_armor_color(uint8_t value)
{
    auto changed       = this->_armor_color != value;
    this->_armor_color = value;
    if (changed)
        this->announce("equipment");
}

uint16_t game_bot::weapon_dress() const
{
    return this->_weapon_dress;
}

void game_bot::set_weapon_dress(uint16_t value)
{
    auto changed        = this->_weapon_dress != value;
    this->_weapon_dress = value;
    if (changed)
        this->announce("equipment");
}

uint8_t game_bot::weapon_color() const
{
    return this->_weapon_color;
}

void game_bot::set_weapon_color(uint8_t value)
{
    auto changed        = this->_weapon_color != value;
    this->_weapon_color = value;
    if (changed)
        this->announce("equipment");
}

uint8_t game_bot::shield_dress() const
{
    return this->_shield_dress;
}

void game_bot::set_shield_dress(uint8_t value)
{
    auto changed        = this->_shield_dress != value;
    this->_shield_dress = value;
    if (changed)
        this->announce("equipment");
}

uint8_t game_bot::shield_color() const
{
    return this->_shield_color;
}

void game_bot::set_shield_color(uint8_t value)
{
    auto changed        = this->_shield_color != value;
    this->_shield_color = value;
    if (changed)
        this->announce("equipment");
}

uint8_t game_bot::head_marker() const
{
    return this->_head_marker;
}

void game_bot::set_head_marker(uint8_t value)
{
    this->_head_marker = value;
}

const std::string& game_bot::name() const
{
    return this->_name;
}

void game_bot::set_name(std::string_view value)
{
    this->_name = std::string(value);
}

const std::string& game_bot::clan_name() const
{
    return this->_clan_name;
}

void game_bot::set_clan_name(std::string_view value)
{
    this->_clan_name = std::string(value);
}

const std::string& game_bot::clan_title() const
{
    return this->_clan_title;
}

void game_bot::set_clan_title(std::string_view value)
{
    this->_clan_title = std::string(value);
}

const std::string& game_bot::title() const
{
    return this->_title;
}

void game_bot::set_title(std::string_view value)
{
    this->_title = std::string(value);
}

const std::string& game_bot::class_name() const
{
    return this->_class_name;
}

void game_bot::mark_info()
{
    this->_info_received = std::chrono::steady_clock::now();
}

std::chrono::steady_clock::time_point game_bot::info_received() const
{
    return this->_info_received;
}

void game_bot::set_class_name(std::string_view value)
{
    auto changed      = this->_class_name != value;
    this->_class_name = std::string(value);
    if (changed)
        this->announce("level");
}

const std::string& game_bot::group_info() const
{
    return this->_group_info;
}

void game_bot::set_group_info(std::string_view value)
{
    auto changed      = this->_group_info != value;
    this->_group_info = std::string(value);
    if (changed)
        this->announce("group");
}

uint8_t game_bot::group_option() const
{
    return this->_group_option;
}

void game_bot::set_group_option(uint8_t value)
{
    this->_group_option = value;
}

uint32_t game_bot::remained_exp() const
{
    return this->_remained_exp;
}

void game_bot::set_remained_exp(uint32_t value)
{
    this->_remained_exp = value;
}

const struct game_bot::prowess& game_bot::prowess() const
{
    return this->_prowess;
}

void game_bot::set_prowess(const struct prowess& value)
{
    this->_prowess = value;
    this->_prowess.counted.clear();
    for (auto& name : this->buffs())
    {
        this->_prowess.counted.insert(name);
    }
}

async::task<void> game_bot::move(DIRECTION direction, int step, const fb::model::timespan& delay)
{
    auto thread = this->thread();
    auto before = this->_position;
    auto after  = before;
    for (int i = 0; i < step; i++)
    {
        this->_direction = direction;
        this->send(*this->make<game_reqs::move>(direction, 0, after));
        switch (direction)
        {
        case DIRECTION::LEFT:
            after.x--;
            break;

        case DIRECTION::TOP:
            after.y--;
            break;

        case DIRECTION::RIGHT:
            after.x++;
            break;

        case DIRECTION::BOTTOM:
            after.y++;
            break;
        }

        this->set_position(after);
    }

    co_await this->thread()->sleep(delay);
}

async::task<std::shared_ptr<game_bot>> game_bot::map_move(std::string_view map_name, uint16_t x, uint16_t y, std::chrono::milliseconds timeout)
{
    auto self         = this->shared_from_this_as<game_bot>();
    auto map_name_str = std::string(map_name);
    auto command      = std::format("/맵이동 {} {} {}", map_name_str, x, y);
    auto map          = table::map->name2map(map_name_str);
    if (map == nullptr)
    {
        co_return self;
    }
    else if (this->_map == map->id && this->_position == fb::model::point<uint16_t>{x, y} && this->_instance_slot.has_value() == false)
    {
        co_return self;
    }

    auto moved = co_await this->follow(
        [this, map, command, x, y, timeout]() -> async::task<void> {
            if (this->_map != map->id)
            {
                std::ignore = co_await this->request<game_resp::map_config>(
                    *this->make<game_reqs::chat>(false, command),
                    [map](auto& resp) -> bool {
                        return resp.id == map->id;
                    },
                    timeout);
            }
            else
            {
                std::ignore = co_await this->request<game_resp::position>(
                    *this->make<game_reqs::chat>(false, command),
                    [x, y](auto& resp) -> bool {
                        return resp.abs.x == x && resp.abs.y == y;
                    },
                    timeout);
            }
        },
        timeout);

    moved->_instance_slot.reset();
    co_return moved;
}

async::task<std::shared_ptr<game_bot>> game_bot::map_move(std::string_view map_name, uint16_t x, uint16_t y, uint32_t slot, std::chrono::milliseconds timeout)
{
    auto self         = this->shared_from_this_as<game_bot>();
    auto map_name_str = std::string(map_name);
    auto command      = std::format("/맵이동 {} {} {} {}", map_name_str, x, y, slot);
    auto map          = table::map->name2map(map_name_str);
    if (map == nullptr)
        co_return self;

    if (this->_map == map->id && this->_position == fb::model::point<uint16_t>{x, y} && this->_instance_slot == slot)
        co_return self;

    // Same model.id + same coords but slot untracked/mismatch: server may be a no-op
    // (already on destination instance at that tile) and emit no 0x04. Nudge first so
    // the final /맵이동 always produces a position packet.
    if (this->_map == map->id && this->_position == fb::model::point<uint16_t>{x, y} && this->_instance_slot != slot)
    {
        auto nudge_x       = static_cast<uint16_t>(x == 0 ? x + 1 : x - 1);
        auto nudge_y       = y;
        auto nudge_command = std::format("/맵이동 {} {} {} {}", map_name_str, nudge_x, nudge_y, slot);
        std::ignore        = co_await this->request<game_resp::position>(
            *this->make<game_reqs::chat>(false, nudge_command),
            [nudge_x, nudge_y](auto& resp) -> bool {
                return resp.abs.x == nudge_x && resp.abs.y == nudge_y;
            },
            timeout);
    }

    // Instance and source share model.id, so map_config cannot prove slot entry.
    // Same-model moves still emit position (warp) or map_config+position (S->C / C->C).
    auto moved = co_await this->follow(
        [this, map, command, x, y, timeout]() -> async::task<void> {
            if (this->_map != map->id)
            {
                std::ignore = co_await this->request<game_resp::map_config>(
                    *this->make<game_reqs::chat>(false, command),
                    [map](auto& resp) -> bool {
                        return resp.id == map->id;
                    },
                    timeout);
            }
            else
            {
                std::ignore = co_await this->request<game_resp::position>(
                    *this->make<game_reqs::chat>(false, command),
                    [x, y](auto& resp) -> bool {
                        return resp.abs.x == x && resp.abs.y == y;
                    },
                    timeout);
            }
        },
        timeout);

    moved->_instance_slot = slot;
    co_return moved;
}

async::task<void> game_bot::change_level(uint8_t level, std::chrono::milliseconds timeout)
{
    if (this->_level == level)
        co_return;

    auto command = std::format("/레벨바꾸기 {}", level);
    std::ignore  = co_await this->request<game_resp::update_internal>(
        *this->make<game_reqs::chat>(false, command),
        [level](auto& resp) -> bool {
            return ENUM_IN(resp.level, UPDATE_STATE_LEVEL::BASED) && resp.ch_level == level;
        },
        timeout);
}

async::task<void> game_bot::change_stats(uint8_t str, uint8_t dex, uint8_t intelligence, std::chrono::milliseconds timeout)
{
    if (this->_strength == str && this->_dexterity == dex && this->_intelligence == intelligence)
        co_return;

    auto command = std::format("/스탯바꾸기 {} {} {}", str, dex, intelligence);
    std::ignore  = co_await this->request<game_resp::update_internal>(
        *this->make<game_reqs::chat>(false, command),
        [str, dex, intelligence](auto& resp) -> bool {
            return resp.ch_strength == str && resp.ch_dexterity == dex && resp.ch_intelligence == intelligence;
        },
        timeout);
}

async::task<void> game_bot::change_str(uint8_t str, std::chrono::milliseconds timeout)
{
    if (this->_strength == str)
        co_return;

    auto command = std::format("/힘바꾸기 {}", str);
    std::ignore  = co_await this->request<game_resp::update_internal>(
        *this->make<game_reqs::chat>(false, command),
        [str](auto& resp) -> bool {
            return resp.ch_strength == str;
        },
        timeout);
}

async::task<void> game_bot::change_dex(uint8_t dex, std::chrono::milliseconds timeout)
{
    if (this->_dexterity == dex)
        co_return;

    auto command = std::format("/민첩바꾸기 {}", dex);
    std::ignore  = co_await this->request<game_resp::update_internal>(
        *this->make<game_reqs::chat>(false, command),
        [dex](auto& resp) -> bool {
            return resp.ch_dexterity == dex;
        },
        timeout);
}

async::task<void> game_bot::change_int(uint8_t intelligence, std::chrono::milliseconds timeout)
{
    if (this->_intelligence == intelligence)
        co_return;

    auto command = std::format("/지력바꾸기 {}", intelligence);
    std::ignore  = co_await this->request<game_resp::update_internal>(
        *this->make<game_reqs::chat>(false, command),
        [intelligence](auto& resp) -> bool {
            return resp.ch_intelligence == intelligence;
        },
        timeout);
}

async::task<void> game_bot::change_gender(GENDER gender, std::chrono::milliseconds timeout)
{
    if (this->_gender == gender)
        co_return;

    auto command = std::format("/성별바꾸기 {}", (uint8_t)gender);
    std::ignore  = co_await this->request<game_resp::show>(
        *this->make<game_reqs::chat>(false, command),
        [gender](auto& resp) -> bool {
            return resp.gender == gender;
        },
        timeout);
}

async::task<void> game_bot::change_base_hp(uint32_t hp, std::chrono::milliseconds timeout)
{
    if (this->_base_hp == hp)
        co_return;

    auto command = std::format("/체력바꾸기 {}", hp);
    std::ignore  = co_await this->request<game_resp::update_internal>(
        *this->make<game_reqs::chat>(false, command),
        [hp](auto& resp) -> bool {
            return resp.ch_base_hp == hp;
        },
        timeout);
}

async::task<void> game_bot::change_base_mp(uint32_t mp, std::chrono::milliseconds timeout)
{
    if (this->_base_mp == mp)
        co_return;

    auto command = std::format("/마력바꾸기 {}", mp);
    std::ignore  = co_await this->request<game_resp::update_internal>(
        *this->make<game_reqs::chat>(false, command),
        [mp](auto& resp) -> bool {
            return resp.ch_base_mp == mp;
        },
        timeout);
}

async::task<void> game_bot::change_hp(uint32_t hp, std::chrono::milliseconds timeout)
{
    if (this->_hp == hp)
        co_return;

    auto command = std::format("/현재체력 {}", hp);
    std::ignore  = co_await this->request<game_resp::update_internal>(
        *this->make<game_reqs::chat>(false, command),
        [hp](auto& resp) -> bool {
            return resp.ch_hp == hp;
        },
        timeout);
}

async::task<void> game_bot::change_mp(uint32_t mp, std::chrono::milliseconds timeout)
{
    if (this->_mp == mp)
        co_return;

    auto command = std::format("/현재마력 {}", mp);
    std::ignore  = co_await this->request<game_resp::update_internal>(
        *this->make<game_reqs::chat>(false, command),
        [mp](auto& resp) -> bool {
            return resp.ch_mp == mp;
        },
        timeout);
}

async::task<void> game_bot::direction(DIRECTION direction, std::chrono::milliseconds timeout)
{
    if (this->_direction == direction)
    {
        fb::logger::debug("bot direction skipped: bot_id={} already facing {}", this->id, enum_tostring(direction));
        co_return;
    }

    try
    {
        std::ignore = co_await this->request<game_resp::direction>(
            *this->make<game_reqs::direction>(direction),
            [direction](auto& resp) -> bool {
                return resp.value == direction;
            },
            timeout);
    }
    catch (const std::exception& e)
    {
        fb::logger::warn("bot direction failed: bot_id={} direction={} error={}", this->id, enum_tostring(direction), e.what());
    }
}

// Simple item management method implementations
void game_bot::update_item(uint8_t slot, std::string_view name, uint32_t count)
{
    auto found = this->_items.find(slot);
    if (found != this->_items.end() && game_bot::item_stem(found->second.name) != game_bot::item_stem(name))
        this->_shed[std::string(game_bot::item_stem(found->second.name))] = ++this->_sheds;
    this->_items[slot] = simple_item(name, count);
    this->announce("items");
}

void game_bot::remove_item(uint8_t slot)
{
    auto found = this->_items.find(slot);
    if (found != this->_items.end())
        this->_shed[std::string(game_bot::item_stem(found->second.name))] = ++this->_sheds;
    if (this->_items.erase(slot) > 0)
        this->announce("items");
}

void game_bot::wear(std::string_view name)
{
    using ITEM_TYPE       = fb::model::enum_value::ITEM_TYPE;
    using EQUIPMENT_PARTS = fb::model::enum_value::EQUIPMENT_PARTS;
    auto stem             = std::string(game_bot::item_stem(name));
    for (auto& [_, model] : fb::model::table::item)
    {
        if (dynamic_cast<const fb::model::equipment*>(&model) == nullptr || fb::model::text(model.name) != stem)
            continue;

        auto parts = EQUIPMENT_PARTS::WEAPON;
        switch (model.type)
        {
        case ITEM_TYPE::ARMOR:
            parts = EQUIPMENT_PARTS::ARMOR;
            break;
        case ITEM_TYPE::SHIELD:
            parts = EQUIPMENT_PARTS::SHIELD;
            break;
        case ITEM_TYPE::HELMET:
            parts = EQUIPMENT_PARTS::HELMET;
            break;
        case ITEM_TYPE::RING:
            parts = this->_gear.contains(EQUIPMENT_PARTS::LEFT_HAND) ? EQUIPMENT_PARTS::RIGHT_HAND : EQUIPMENT_PARTS::LEFT_HAND;
            break;
        case ITEM_TYPE::AUXILIARY:
            parts = this->_gear.contains(EQUIPMENT_PARTS::LEFT_AUX) ? EQUIPMENT_PARTS::RIGHT_AUX : EQUIPMENT_PARTS::LEFT_AUX;
            break;
        default:
            break;
        }

        this->_gear[parts] = stem;
        this->announce("items");
        break;
    }
}

void game_bot::strip(fb::model::enum_value::EQUIPMENT_PARTS parts)
{
    if (this->_gear.erase(parts) > 0)
        this->announce("items");
}

std::vector<std::string> game_bot::gear(fb::model::enum_value::ITEM_TYPE type) const
{
    using ITEM_TYPE       = fb::model::enum_value::ITEM_TYPE;
    using EQUIPMENT_PARTS = fb::model::enum_value::EQUIPMENT_PARTS;
    auto slots            = std::vector<EQUIPMENT_PARTS>{};
    switch (type)
    {
    case ITEM_TYPE::WEAPON:
        slots = {EQUIPMENT_PARTS::WEAPON};
        break;
    case ITEM_TYPE::ARMOR:
        slots = {EQUIPMENT_PARTS::ARMOR};
        break;
    case ITEM_TYPE::SHIELD:
        slots = {EQUIPMENT_PARTS::SHIELD};
        break;
    case ITEM_TYPE::HELMET:
        slots = {EQUIPMENT_PARTS::HELMET};
        break;
    case ITEM_TYPE::RING:
        slots = {EQUIPMENT_PARTS::LEFT_HAND, EQUIPMENT_PARTS::RIGHT_HAND};
        break;
    case ITEM_TYPE::AUXILIARY:
        slots = {EQUIPMENT_PARTS::LEFT_AUX, EQUIPMENT_PARTS::RIGHT_AUX};
        break;
    default:
        break;
    }

    auto names = std::vector<std::string>{};
    for (auto parts : slots)
    {
        auto found = this->_gear.find(parts);
        if (found != this->_gear.end())
            names.push_back(found->second);
    }

    return names;
}

uint64_t game_bot::shed(std::string_view name) const
{
    auto found = this->_shed.find(std::string(name));
    return found != this->_shed.end() ? found->second : 0;
}

std::optional<game_bot::simple_item> game_bot::get_item(uint8_t slot) const
{
    auto it = this->_items.find(slot);
    if (it != this->_items.end())
    {
        return it->second;
    }

    return std::nullopt;
}

std::optional<game_bot::simple_spell> game_bot::get_spell(uint8_t slot) const
{
    auto it = this->_spells.find(slot);
    if (it != this->_spells.end())
    {
        return it->second;
    }

    return std::nullopt;
}

bool game_bot::has_item(uint8_t slot) const
{
    return this->_items.find(slot) != this->_items.end();
}

const std::map<uint8_t, game_bot::simple_item>& game_bot::items() const
{
    return this->_items;
}

bool game_bot::has_item_by_name(std::string_view name) const
{
    for (const auto& [slot, item] : this->_items)
    {
        if (game_bot::item_stem(item.name) == name)
            return true;
    }

    return false;
}

std::string_view game_bot::item_stem(std::string_view name)
{
    auto bracket = name.find(" [");
    if (bracket != std::string_view::npos)
        return name.substr(0, bracket);

    auto unit  = std::string_view("개");
    auto space = name.rfind(' ');
    if (space == std::string_view::npos || name.ends_with(unit) == false)
        return name;

    auto digits = name.substr(space + 1, name.size() - space - 1 - unit.size());
    if (digits.empty() || std::all_of(digits.begin(), digits.end(), [](char c) {
                              return c >= '0' && c <= '9';
                          }) == false)
        return name;

    return name.substr(0, space);
}

uint16_t game_bot::get_item_count_by_name(std::string_view name) const
{
    auto count = uint32_t{0};
    for (const auto& [slot, item] : this->_items)
    {
        if (game_bot::item_stem(item.name) != name)
            continue;

        auto open  = item.name.find('[');
        auto close = item.name.find(']', open);
        if (open != std::string::npos && close != std::string::npos)
            count += static_cast<uint32_t>(std::strtoul(item.name.c_str() + open + 1, nullptr, 10));
        else
            count += item.count;
    }

    return static_cast<uint16_t>(std::min<uint32_t>(count, 0xFFFF));
}

uint8_t game_bot::get_item_slot_by_name(std::string_view name) const
{
    auto it = std::find_if(this->_items.begin(), this->_items.end(), [name](const auto& item) {
        return game_bot::item_stem(item.second.name) == name;
    });

    return it != this->_items.end() ? it->first : 0xFF;
}

uint8_t game_bot::get_spell_slot_by_name(std::string_view name) const
{
    auto it = std::find_if(this->_spells.begin(), this->_spells.end(), [name](const auto& spell) {
        return spell.second.name == name;
    });

    return it != this->_spells.end() ? it->first : 0xFF;
}

void game_bot::remove_buffs()
{
    this->send(*this->make<game_reqs::chat>(false, "/버프해제"));
}

void game_bot::record_dialog(const integration::dialog_bot& dialog)
{
    auto seq = uint32_t{0};
    {
        auto lock = std::lock_guard(this->_record_mutex);
        this->_dialog_seq++;
        this->_last_dialog = dialog;
        this->_last_dialog_ext.reset();
        seq = this->_dialog_seq;
    }
    fb::logger::debug("bot: name={} dialog oid={} type={} seq={} text={}", this->name(), dialog.oid, static_cast<int>(dialog.type), seq, dialog.message);

    this->notice("dialog");
}

void game_bot::record_dialog(const integration::dialog_ext_bot& dialog)
{
    auto seq = uint32_t{0};
    {
        auto lock = std::lock_guard(this->_record_mutex);
        this->_dialog_seq++;
        this->_last_dialog.reset();
        this->_last_dialog_ext = dialog;
        seq                    = this->_dialog_seq;
    }
    fb::logger::debug("bot: name={} dialog_ext oid={} type={} seq={} text={}", this->name(), dialog.oid, static_cast<int>(dialog.type), seq, dialog.message);

    this->notice("dialog");
}

uint32_t game_bot::last_dialog(std::optional<integration::dialog_bot>& dialog, std::optional<integration::dialog_ext_bot>& dialog_ext) const
{
    auto lock  = std::lock_guard(this->_record_mutex);
    dialog     = this->_last_dialog;
    dialog_ext = this->_last_dialog_ext;
    return this->_dialog_seq;
}

void game_bot::record_users(const std::vector<game_bot::user_data>& users)
{
    auto lock = std::lock_guard(this->_record_mutex);
    this->_users_seq++;
    this->_users = users;
}

uint32_t game_bot::users(std::vector<game_bot::user_data>& users) const
{
    auto lock = std::lock_guard(this->_record_mutex);
    users     = this->_users;
    return this->_users_seq;
}

void game_bot::record_message(std::string_view text)
{
    auto lock = std::lock_guard(this->_record_mutex);
    this->_messages.emplace_back(text);
}

std::vector<std::string> game_bot::take_messages()
{
    auto lock = std::lock_guard(this->_record_mutex);
    return std::exchange(this->_messages, {});
}

void game_bot::chat(std::string_view message)
{
    this->send(*this->make<game_reqs::chat>(false, std::string(message)));
}

async::task<void> game_bot::create_item(std::string_view item_name, uint32_t count, std::chrono::milliseconds timeout)
{
    auto item_name_str = std::string(item_name);
    auto command       = std::format("/아이템생성 {} {}", item_name_str, count);
    std::ignore        = co_await this->request<game_resp::item_update>(
        *this->make<game_reqs::chat>(false, command),
        [item_name_str, count](auto& resp) -> bool {
            return resp.name.starts_with(item_name_str) && resp.count == count;
        },
        timeout);
}

async::task<game_bot::simple_npc> game_bot::create_npc(std::string_view npc_name, std::chrono::milliseconds timeout)
{
    auto npc_name_str = std::string(npc_name);
    auto command      = std::format("/엔피씨생성 {}", npc_name_str);
    auto model        = table::npc->name2npc(npc_name_str);
    if (!model)
        throw std::runtime_error(std::format("Failed to find NPC model for {}", npc_name_str));

    auto look     = model->look;
    auto response = co_await this->request<game_resp::update>(
        *this->make<game_reqs::chat>(false, command),
        [bot_pos = this->position(), look](auto& resp) -> bool {
            if (resp.objects_data.empty())
                return false;

            auto& npc = resp.objects_data.front();
            if (npc.look != look)
                return false;

            if (npc.x != bot_pos.x)
                return false;

            if (npc.y != bot_pos.y)
                return false;

            return true;
        },
        timeout);

    auto oid = this->visit<game_resp::update>(*response, [](const auto& resp) {
        return resp.objects_data.front().oid;
    });

    co_return simple_npc(oid, npc_name);
}

async::task<void> game_bot::change_money(uint32_t amount, std::chrono::milliseconds timeout)
{
    if (this->_money == amount)
        co_return;

    auto command = std::format("/금전 {}", amount);
    std::ignore  = co_await this->request<game_resp::update_internal>(
        *this->make<game_reqs::chat>(false, command),
        [amount](auto& resp) -> bool {
            return resp.ch_money == amount;
        },
        timeout);
}

async::task<void> game_bot::drop_item(uint8_t index, bool all, std::chrono::milliseconds timeout)
{
    std::ignore = co_await this->request<game_resp::item_remove>(
        *this->make<game_reqs::item_drop>(index + 1, all),
        [index, all](auto& resp) -> bool {
            return resp.type == ITEM_DELETE_TYPE::DROP && resp.index == index;
        },
        timeout);
}

async::task<void> game_bot::drop_money(uint32_t amount, std::chrono::milliseconds timeout)
{
    auto before = this->money();
    std::ignore = co_await this->request<game_resp::update_internal>(
        *this->make<game_reqs::item_drop_money>(amount),
        [before, amount](auto& resp) -> bool {
            return resp.ch_money == before - amount;
        },
        timeout);
}

async::task<bool> game_bot::equip(uint8_t slot, std::chrono::milliseconds timeout)
{
    static const auto prefix_map = std::unordered_map<fb::model::enum_value::ITEM_TYPE, std::string>{
        {ITEM_TYPE::WEAPON,    _TEXT(MESSAGE_EQUIPMENT_PART_WEAPON)   },
        {ITEM_TYPE::ARMOR,     _TEXT(MESSAGE_EQUIPMENT_PART_ARMOR)    },
        {ITEM_TYPE::SHIELD,    _TEXT(MESSAGE_EQUIPMENT_PART_SHIELD)   },
        {ITEM_TYPE::HELMET,    _TEXT(MESSAGE_EQUIPMENT_PART_HELMET)   },
        {ITEM_TYPE::RING,      _TEXT(MESSAGE_EQUIPMENT_PART_LEFT_HAND)},
        {ITEM_TYPE::AUXILIARY, _TEXT(MESSAGE_EQUIPMENT_PART_LEFT_AUX) }
    };

    try
    {
        if (this->_items.contains(slot) == false)
        {
            fb::logger::fatal("Failed to find item in slot {}", slot);
            co_return false;
        }

        auto& item       = this->_items.at(slot);
        auto  item_model = table::item->name2item(item.name);
        if (!item_model)
        {
            fb::logger::fatal("Failed to find item model for {}", item.name);
            co_return false;
        }

        auto   prefix = prefix_map.at(item_model->type);
        auto&& resp   = co_await this->request<game_resp::message>(
            *this->make<game_reqs::item_active>(slot),
            [prefix](auto& resp) -> bool {
                return resp.type == MESSAGE_TYPE::STATE;
            },
            timeout);

        co_return resp.text.find(prefix) != std::string::npos;
    }
    catch (const std::exception& e)
    {
        co_return false;
    }
}

async::task<bool> game_bot::unequip(EQUIPMENT_PARTS parts, std::chrono::milliseconds timeout)
{
    try
    {
        std::ignore = co_await this->request<game_resp::item_update>(*this->make<game_reqs::item_inactive>(parts), timeout);

        co_return true;
    }
    catch (const std::exception& e)
    {
        co_return false;
    }
}

async::task<void> game_bot::sleep(std::chrono::milliseconds timeout)
{
    if (this->watch.wakes() == false)
    {
        co_await this->thread()->sleep(timeout);
    }
    else
    {
        auto now  = std::chrono::steady_clock::now();
        auto span = timeout;
        auto due  = this->watch.due();
        if (due.has_value())
            span = std::max(std::chrono::milliseconds{0}, std::min(span, std::chrono::duration_cast<std::chrono::milliseconds>(*due - now)));

        if (this->watch.alarmed() || span.count() == 0)
            co_return;

        auto rouse   = std::make_shared<async::task_completion_source<bool>>();
        this->_rouse = rouse;
        auto timer   = this->thread()->settimer(
            [rouse](auto&, auto) -> async::task<void> {
                auto failure = std::exception_ptr{};
                std::ignore  = rouse->try_set_value(false, failure);
                co_return;
            },
            span,
            fb::timer::repeat_type::once);
        std::ignore = co_await rouse->task();
        timer->cancel();
        if (this->_rouse == rouse)
            this->_rouse.reset();
    }
}

void game_bot::announce(std::string_view topic)
{
    if (this->watch.empty())
        return;

    if (this->watch.notify(topic, {}, fb::lua::value::of(static_cast<lua_Number>(++this->_announced)), std::chrono::steady_clock::now()))
        this->rouse();
}

void game_bot::rouse()
{
    if (this->_rouse == nullptr)
        return;

    auto rouse   = std::move(this->_rouse);
    auto failure = std::exception_ptr{};
    std::ignore  = rouse->try_set_value(true, failure);
}

std::vector<fb::bot::watch::change> game_bot::changes()
{
    if (this->sight.revision() != this->_grounded)
    {
        this->_grounded = this->sight.revision();
        this->announce("ground");
    }

    return this->watch.take(std::chrono::steady_clock::now());
}

async::task<void> game_bot::change_class(std::string_view class_name, std::chrono::milliseconds timeout)
{
    constexpr auto RETRY_DELAY = std::chrono::milliseconds{100};

    auto name      = std::string(class_name);
    auto cls       = CLASS::NONE;
    auto promotion = uint8_t{0};
    if (table::promotion->name2class(name, cls, promotion) == false)
        throw std::runtime_error(std::format("Unknown class {}", name));

    this->chat(std::format("/직업바꾸기 {}", name));

    auto deadline = std::chrono::steady_clock::now() + timeout;
    while (true)
    {
        auto remained = std::chrono::duration_cast<std::chrono::milliseconds>(deadline - std::chrono::steady_clock::now());
        if (remained.count() <= 0 || co_await this->sync(remained) == false)
            throw std::runtime_error(std::format("Failed to change the class of {} to {}", this->name(), name));

        auto current_cls       = CLASS::NONE;
        auto current_promotion = uint8_t{0};
        if (table::promotion->name2class(this->_class_name, current_cls, current_promotion) && current_cls == cls && current_promotion == promotion)
            co_return;

        co_await this->thread()->sleep(RETRY_DELAY);
    }
}

async::task<void> game_bot::change_beast(std::string_view beast_name, std::chrono::milliseconds timeout)
{
    auto found = std::ranges::find(BEAST_NAMES, beast_name);
    if (found == BEAST_NAMES.end())
        throw std::runtime_error(std::format("Unknown divine beast {}", beast_name));

    auto beast = static_cast<uint8_t>(std::distance(BEAST_NAMES.begin(), found));
    if (this->_divine_beast == beast)
        co_return;

    auto command = std::format("/신수바꾸기 {}", *found);
    std::ignore  = co_await this->request<game_resp::update_internal>(
        *this->make<game_reqs::chat>(false, command),
        [beast](auto& resp) -> bool {
            return ENUM_IN(resp.level, UPDATE_STATE_LEVEL::BASED) && resp.ch_divine_beast == beast;
        },
        timeout);
}

async::task<spawned_monster_info> game_bot::spawn_monster(std::string_view monster_name, uint16_t x, uint16_t y, std::chrono::milliseconds timeout)
{
    auto monster_name_str = std::string(monster_name);
    auto expected_look    = table::mob->name2mob(monster_name_str)->look;
    auto expected_color   = table::mob->name2mob(monster_name_str)->color;

    auto spawn_response = co_await this->request<game_resp::update>(
        *this->make<game_reqs::chat>(false, std::format("/몬스터생성 {} {} {}", monster_name_str, x, y)),
        [expected_look, expected_color](auto& resp) -> bool {
            if (resp.objects_data.empty())
                return false;

            auto& mob = resp.objects_data.front();
            return mob.look == expected_look && mob.color == expected_color;
        },
        timeout);

    co_return this->visit<game_resp::update>(*spawn_response, [&](const auto& resp) {
        if (resp.objects_data.empty())
            throw std::runtime_error(std::format("Failed to spawn monster {} at ({}, {})", monster_name_str, x, y));

        auto& mob = resp.objects_data.front();
        return spawned_monster_info{.oid = mob.oid, .position = fb::model::point<uint16_t>(mob.x, mob.y), .look = mob.look};
    });
}

async::task<void> game_bot::spawn_monsters_bulk(std::string_view monster_name, uint8_t range, std::chrono::milliseconds timeout)
{
    auto monster_name_str = std::string(monster_name);
    auto expected_look    = table::mob->name2mob(monster_name_str)->look;
    auto expected_color   = table::mob->name2mob(monster_name_str)->color;

    std::ignore = co_await this->request<game_resp::update>(
        *this->make<game_reqs::chat>(false, std::format("/몬스터범위생성 {} {}", monster_name_str, range)),
        [expected_look, expected_color](auto& resp) -> bool {
            for (const auto& mob : resp.objects_data)
            {
                if (mob.look != expected_look || mob.color != expected_color)
                    return false;
            }

            return true;
        },
        timeout);
}

async::task<std::vector<spawned_monster_info>> game_bot::spawn_monsters_relative(std::string_view                        monster_name,
                                                                                 const std::vector<std::pair<int, int>>& relative_positions,
                                                                                 std::chrono::milliseconds               timeout)
{
    auto monster_name_str = std::string(monster_name);
    auto expected_look    = table::mob->name2mob(monster_name_str)->look;
    auto expected_color   = table::mob->name2mob(monster_name_str)->color;

    auto caster_pos       = this->position();
    auto spawned_monsters = std::vector<spawned_monster_info>{};

    for (const auto& [rel_x, rel_y] : relative_positions)
    {
        auto monster_x = caster_pos.x + rel_x;
        auto monster_y = caster_pos.y + rel_y;

        auto spawn_response = co_await this->request<game_resp::update>(
            *this->make<game_reqs::chat>(false, std::format("/몬스터생성 {} {} {}", monster_name_str, monster_x, monster_y)),
            [expected_look, expected_color, monster_x, monster_y](auto& resp) -> bool {
                if (resp.objects_data.empty())
                    return false;

                auto& mob = resp.objects_data.front();
                if (mob.look != expected_look || mob.color != expected_color)
                    return false;

                if (mob.x != monster_x)
                    return false;

                if (mob.y != monster_y)
                    return false;

                return true;
            },
            timeout);

        spawned_monsters.push_back(this->visit<game_resp::update>(*spawn_response, [&](const auto& resp) {
            if (resp.objects_data.empty())
                throw std::runtime_error(std::format("Failed to spawn monster {} at ({}, {})", monster_name, monster_x, monster_y));

            auto& mob = resp.objects_data.front();
            return spawned_monster_info{.oid = mob.oid, .position = fb::model::point<uint16_t>(mob.x, mob.y), .look = mob.look};
        }));
    }

    co_return spawned_monsters;
}

async::task<spawned_monster_info> game_bot::spawn_monster_relative(std::string_view monster_name, int relative_x, int relative_y, std::chrono::milliseconds timeout)
{
    auto monster_name_str = std::string(monster_name);
    auto expected_look    = table::mob->name2mob(monster_name_str)->look;
    auto expected_color   = table::mob->name2mob(monster_name_str)->color;

    auto caster_pos = this->position();
    auto monster_x  = caster_pos.x + relative_x;
    auto monster_y  = caster_pos.y + relative_y;

    auto spawn_response = co_await this->request<game_resp::update>(
        *this->make<game_reqs::chat>(false, std::format("/몬스터생성 {} {} {}", monster_name_str, monster_x, monster_y)),
        [expected_look, expected_color, monster_x, monster_y](auto& resp) -> bool {
            if (resp.objects_data.empty())
                return false;

            auto& mob = resp.objects_data.front();
            if (mob.look != expected_look || mob.color != expected_color)
                return false;

            if (mob.x != monster_x)
                return false;

            if (mob.y != monster_y)
                return false;

            return true;
        },
        timeout);

    co_return this->visit<game_resp::update>(*spawn_response, [&](const auto& resp) {
        if (resp.objects_data.empty())
            throw std::runtime_error(std::format("Failed to spawn monster {} at relative position ({}, {})", monster_name, relative_x, relative_y));

        auto& mob = resp.objects_data.front();
        return spawned_monster_info{.oid = mob.oid, .position = fb::model::point<uint16_t>(mob.x, mob.y), .look = mob.look};
    });
}

async::task<bool> game_bot::set_max_hp_mp(int max_hp, int max_mp, std::chrono::milliseconds timeout)
{
    if (static_cast<uint32_t>(max_hp) == this->_base_hp && static_cast<uint32_t>(max_mp) == this->_base_mp)
        co_return true;

    if (static_cast<uint32_t>(max_hp) != this->_base_hp)
    {
        std::ignore = co_await this->request<game_resp::update_internal>(*this->make<game_reqs::chat>(false, std::format("/체력바꾸기 {}", max_hp)), timeout);
    }

    if (static_cast<uint32_t>(max_mp) != this->_base_mp)
    {
        std::ignore = co_await this->request<game_resp::update_internal>(*this->make<game_reqs::chat>(false, std::format("/마력바꾸기 {}", max_mp)), timeout);
    }

    co_return true;
}

async::task<bool> game_bot::set_current_hp_mp(int current_hp, int current_mp, std::chrono::milliseconds timeout)
{
    if (static_cast<uint32_t>(current_hp) == this->_hp && static_cast<uint32_t>(current_mp) == this->_mp)
        co_return true;

    if (static_cast<uint32_t>(current_hp) != this->_hp)
    {
        std::ignore = co_await this->request<game_resp::update_internal>(
            *this->make<game_reqs::chat>(false, std::format("/현재체력 {}", current_hp)),
            [current_hp](auto& resp) -> bool {
                return resp.ch_hp == current_hp;
            },
            timeout);
    }

    if (static_cast<uint32_t>(current_mp) != this->_mp)
    {
        std::ignore = co_await this->request<game_resp::update_internal>(
            *this->make<game_reqs::chat>(false, std::format("/현재마력 {}", current_mp)),
            [current_mp](auto& resp) -> bool {
                return resp.ch_mp == current_mp;
            },
            timeout);
    }

    co_return true;
}

async::task<bool> game_bot::setup_bot_stats(int max_hp, int max_mp, std::optional<int> current_hp, std::optional<int> current_mp, std::chrono::milliseconds timeout)
{
    if (static_cast<uint32_t>(max_hp) != this->_base_hp)
    {
        std::ignore = co_await this->request<game_resp::update_internal>(*this->make<game_reqs::chat>(false, std::format("/체력바꾸기 {}", max_hp)), timeout);
    }

    if (static_cast<uint32_t>(max_mp) != this->_base_mp)
    {
        std::ignore = co_await this->request<game_resp::update_internal>(*this->make<game_reqs::chat>(false, std::format("/마력바꾸기 {}", max_mp)), timeout);
    }

    if (current_hp.has_value() && static_cast<uint32_t>(current_hp.value()) != this->_hp)
    {
        std::ignore = co_await this->request<game_resp::update_internal>(
            *this->make<game_reqs::chat>(false, std::format("/현재체력 {}", current_hp.value())),
            [current_hp](auto& resp) -> bool {
                return resp.ch_hp == current_hp.value();
            },
            timeout);
    }

    if (current_mp.has_value() && static_cast<uint32_t>(current_mp.value()) != this->_mp)
    {
        std::ignore = co_await this->request<game_resp::update_internal>(
            *this->make<game_reqs::chat>(false, std::format("/현재마력 {}", current_mp.value())),
            [current_mp](auto& resp) -> bool {
                return resp.ch_mp == current_mp.value();
            },
            timeout);
    }

    co_return true;
}

async::task<uint8_t> game_bot::learn_spell(std::string_view spell_name, std::chrono::milliseconds timeout)
{
    auto spell_name_str = std::string(spell_name);
    auto response       = co_await this->request<game_resp::spell_update>(
        *this->make<game_reqs::chat>(false, std::format("/마법배우기 {}", spell_name_str)),
        [](auto& resp) -> bool {
            return resp.index != 0xFF;
        },
        timeout);

    co_return this->visit<game_resp::spell_update>(*response, [](const auto& resp) -> uint8_t {
        return resp.index;
    });
}

async::task<size_t> game_bot::learn_spells(const std::vector<std::string>& spell_names, std::chrono::milliseconds timeout)
{

    auto learned_count = size_t{0};
    for (const auto& spell_name : spell_names)
    {
        auto index = co_await this->learn_spell(spell_name, timeout);
        this->chat(std::format("Learned spell: {} at index: {}", spell_name, index));
        if (index != 0xFF)
        {
            learned_count++;
        }
        else
        {
            fb::logger::warn("Failed to learn spell: {}", spell_name);
        }
    }

    co_return learned_count;
}

async::task<void> game_bot::clear_all_spells(std::chrono::milliseconds timeout)
{

    auto count = this->spells().size();
    if (count == 0)
        co_return;

    auto last_slot = uint8_t{0};
    for (auto& [slot, spell] : this->spells())
    {
        last_slot = std::max<uint8_t>(last_slot, slot);
    }

    this->send(*this->make<game_reqs::chat>(false, "/마법지우기"));
    co_return; // Command should succeed if bot is valid
}

async::task<void> game_bot::clear_all_drop_items(std::chrono::milliseconds timeout)
{

    this->send(*this->make<game_reqs::chat>(false, "/아이템삭제"));
    co_return;
}

async::task<void> game_bot::clear_inventory(std::chrono::milliseconds timeout)
{
    if (this->_items.size() == 0)
        co_return;

    auto last_slot = uint8_t{0};
    for (auto& [slot, item] : this->_items)
    {
        last_slot = std::max<uint8_t>(last_slot, slot);
    }

    std::ignore = co_await this->request<game_resp::item_remove>(
        *this->make<game_reqs::chat>(false, "/아이템초기화"),
        [last_slot](auto& resp) -> bool {
            return resp.index == last_slot;
        },
        timeout);
    co_return;
}

async::task<void> game_bot::fill_inventory(std::string_view name, std::chrono::milliseconds timeout)
{
    constexpr auto CONTAINER_CAPACITY = 52;

    // Clear inventory first
    co_await this->clear_inventory(timeout);

    // Fill inventory with the specified item
    for (int i = 0; i < CONTAINER_CAPACITY; ++i)
    {
        co_await this->create_item(name, 1, timeout);

        // Calculate and display progress percentage
        auto progress = static_cast<int>((i + 1) * 100.0 / CONTAINER_CAPACITY);
        this->chat(std::format("Fill inventory progress: {}%", progress));
    }

    co_return;
}

async::task<void> game_bot::move_bot_back_to_position(const fb::model::point<uint16_t>& original_position, std::chrono::milliseconds interval, std::chrono::milliseconds timeout)
{
    auto thread           = this->thread();
    auto current_position = this->position();
    auto move_y_axis      = current_position.y - original_position.y;

    if (move_y_axis > 0)
    {
        for (auto i = 0; i < move_y_axis; i++)
        {
            this->send(*this->make<game_reqs::move>(DIRECTION::TOP, 0, current_position));
            co_await thread->sleep(interval);
            current_position.y--;
            this->set_position(current_position);
        }

        co_await this->direction(DIRECTION::BOTTOM, timeout);
    }
}

async::task<void> game_bot::reverse_condition(const std::vector<fb::model::dsl>& conditions, std::chrono::milliseconds timeout)
{
    for (auto& condition : conditions)
    {
        switch (condition.header)
        {
        case fb::model::enum_value::DSL::gender:
        {
            auto params = dsl::gender(condition.params);
            if (params.value == GENDER::MALE)
                co_await this->change_gender(GENDER::FEMALE, timeout);
            else
                co_await this->change_gender(GENDER::MALE, timeout);
        }

        break;

        case fb::model::enum_value::DSL::level:
        {
            auto params = dsl::level(condition.params);
            co_await this->change_level(1, timeout);
        }

        break;

        case fb::model::enum_value::DSL::strength:
        case fb::model::enum_value::DSL::intelligence:
        case fb::model::enum_value::DSL::dexterity:
        {
            auto params = dsl::strength(condition.params);
            co_await this->change_stats(0, 0, 0, timeout);
        }

        break;

        case fb::model::enum_value::DSL::class_t:
        case fb::model::enum_value::DSL::promotion:
        {
            co_await this->change_class("평민", timeout);
        }

        break;

        default:
        {
            fb::logger::warn("Unknown condition: {}", enum_tostring<fb::model::enum_value::DSL>(condition.header));
        }

        break;
        }
    }
}

async::task<void> game_bot::apply_condition(const std::vector<fb::model::dsl>& conditions, std::chrono::milliseconds timeout)
{
    static auto class_names = std::unordered_map<CLASS, std::unordered_map<uint8_t, std::string>>{
        {CLASS::WARRIOR, {{0, "전사"}, {1, "검객"}, {2, "검제"}, {3, "검황"}, {4, "검성"}}  },
        {CLASS::MAGE,    {{0, "주술사"}, {1, "술사"}, {2, "현사"}, {3, "현인"}, {4, "현자"}}},
        {CLASS::ROGUE,   {{0, "도적"}, {1, "자객"}, {2, "진검"}, {3, "귀검"}, {4, "태성"}}  },
        {CLASS::POET,    {{0, "도사"}, {1, "도인"}, {2, "명인"}, {3, "진인"}, {4, "진선"}}  }
    };

    auto required_class     = CLASS::NONE;
    auto required_promotion = 0;

    for (auto& condition : conditions)
    {
        switch (condition.header)
        {
        case fb::model::enum_value::DSL::gender:
        {
            auto params = dsl::gender(condition.params);
            co_await this->change_gender(params.value, timeout);
        }

        break;

        case fb::model::enum_value::DSL::level:
        {
            auto params = dsl::level(condition.params);
            co_await this->change_level(params.min.value(), timeout);
        }

        break;

        case fb::model::enum_value::DSL::strength:
        {
            auto params = dsl::strength(condition.params);
            co_await this->change_str(params.value, timeout);
        }

        break;

        case fb::model::enum_value::DSL::intelligence:
        {
            auto params = dsl::intelligence(condition.params);
            co_await this->change_int(params.value, timeout);
        }

        break;

        case fb::model::enum_value::DSL::dexterity:
        {
            auto params = dsl::dexterity(condition.params);
            co_await this->change_dex(params.value, timeout);
        }

        break;

        case fb::model::enum_value::DSL::class_t:
        {
            auto params    = dsl::class_t(condition.params);
            required_class = params.value;
        }

        break;

        case fb::model::enum_value::DSL::promotion:
        {
            auto params        = dsl::promotion(condition.params);
            required_promotion = params.value;
        }

        break;

        default:
        {
            fb::logger::warn("Unknown condition: {}", enum_tostring<fb::model::enum_value::DSL>(condition.header));
        }

        break;
        }
    }

    if (required_class != CLASS::NONE)
    {
        auto class_name = class_names[required_class][required_promotion];
        co_await this->change_class(class_name, timeout);
    }
}

async::task<void> game_bot::update_internal_info(std::chrono::milliseconds timeout)
{
    std::ignore = co_await this->request<game_resp::internal_info>(
        *this->make<game_reqs::self_info>(),
        [](auto& resp) -> bool {
            return true;
        },
        timeout);
}

async::task<bool> game_bot::invite_group(std::shared_ptr<game_bot> target, std::chrono::milliseconds timeout)
{
    auto&& resp = co_await this->request<game_resp::message>(
        *this->make<game_reqs::group>(target->name()),
        [](auto& resp) -> bool {
            if (resp.type != MESSAGE_TYPE::STATE)
                return false;

            if (resp.text == _TEXT(MESSAGE_GROUP_JOINED_SUCCESS))
                return false;

            return true;
        },
        timeout);

    co_return resp.text == _TEXT(MESSAGE_GROUP_JOINED, target->name());
}

async::task<bool> game_bot::leave_group(std::chrono::milliseconds timeout)
{
    auto&& resp = co_await this->request<game_resp::message>(
        *this->make<game_reqs::group>(this->name()),
        [](auto& resp) -> bool {
            if (resp.type != MESSAGE_TYPE::STATE)
                return false;

            return resp.text == _TEXT(MESSAGE_GROUP_LEFT_SUCCESS);
        },
        timeout);

    co_return true;
}

async::task<bool> game_bot::kick_group(std::shared_ptr<game_bot> target, std::chrono::milliseconds timeout)
{
    auto&& resp = co_await this->request<game_resp::message>(
        *this->make<game_reqs::group>(target->name()),
        [&target](auto& resp) -> bool {
            if (resp.type != MESSAGE_TYPE::STATE)
                return false;

            return resp.text == _TEXT(MESSAGE_GROUP_MEMBER_KICKED, target->name());
        },
        timeout);

    co_return true;
}

// simple_item methods implementation
bool game_bot::simple_item::is_equipment(const game_bot_controller& controller) const
{
    // Equipment types used in tests (from item_test.equipment.cpp)
    static const auto equipment_types =
        std::unordered_set<ITEM_TYPE>{ITEM_TYPE::WEAPON, ITEM_TYPE::ARMOR, ITEM_TYPE::HELMET, ITEM_TYPE::RING, ITEM_TYPE::SHIELD, ITEM_TYPE::AUXILIARY};

    try
    {
        auto item_model = table::item->name2item(name);
        if (!item_model)
        {
            return false;
        }

        return equipment_types.contains(item_model->type);
    }
    catch (const std::exception& e)
    {
        return false;
    }
}

std::string game_bot::simple_item::get_equipment_info(const game_bot_controller& controller) const
{
    try
    {
        auto item_model = table::item->name2item(name);
        if (!item_model)
        {
            return "";
        }

        // Check if it's equipment
        if (!is_equipment(controller))
        {
            return "";
        }

        auto  sstream = std::stringstream{};
        auto& model   = static_cast<fb::model::equipment&>(*item_model);

        sstream << name << std::endl;
        sstream << _TEXT(MESSAGE_EQUIPMENT_DURABILITY) << std::to_string(model.durability) << '/' << std::to_string(model.durability) << ' ' << std::fixed << std::setprecision(1)
                << (model.durability / (float)model.durability) * 100 << '%' << std::endl;

        if (item_model->type == ITEM_TYPE::WEAPON)
        {
            auto& weapon_model = static_cast<const fb::model::weapon&>(*item_model);
            sstream << _TEXT(MESSAGE_WEAPON_DAMAGE) << std::to_string(weapon_model.damage_small.min) << 'm' << std::to_string(weapon_model.damage_small.max) << std::endl;
            sstream << "　　　  　 　L:　" << std::to_string(weapon_model.damage_large.min) << 'm' << std::to_string(weapon_model.damage_large.max) << std::endl;
        }

        sstream << _TEXT(MESSAGE_EQUIPMENT_ARMOR_LINE) << std::to_string(model.defense) << " Hit:  " << std::to_string(model.hit) << " Dam:  " << std::to_string(model.damage);

        if (model.base_hp)
            sstream << std::left << std::setw(14) << std::endl
                    << _TEXT(MESSAGE_EQUIPMENT_BASE_HP) << std::to_string(model.base_hp);

        if (model.base_mp)
            sstream << std::left << std::setw(14) << std::endl
                    << _TEXT(MESSAGE_EQUIPMENT_BASE_MP) << std::to_string(model.base_mp);

        if (model.hp_percentage != 0.0f)
            sstream << std::left << std::setw(14) << std::endl
                    << _TEXT(MESSAGE_EQUIPMENT_HP_PERCENT) << std::fixed << std::setprecision(1) << model.hp_percentage << '%';

        if (model.mp_percentage != 0.0f)
            sstream << std::left << std::setw(14) << std::endl
                    << _TEXT(MESSAGE_EQUIPMENT_MP_PERCENT) << std::fixed << std::setprecision(1) << model.mp_percentage << '%';

        if (model.strength)
            sstream << std::left << std::setw(14) << std::endl
                    << _TEXT(MESSAGE_EQUIPMENT_STR) << std::to_string(model.strength);

        if (model.dexterity)
            sstream << std::left << std::setw(14) << std::endl
                    << _TEXT(MESSAGE_EQUIPMENT_DEX) << std::to_string(model.dexterity);

        if (model.intelligence)
            sstream << std::left << std::setw(14) << std::endl
                    << _TEXT(MESSAGE_EQUIPMENT_INT) << std::to_string(model.intelligence);

        if (model.healing_cycle)
            sstream << std::left << std::setw(14) << std::endl
                    << _TEXT(MESSAGE_EQUIPMENT_HEALING) << std::to_string(model.healing_cycle);

        auto cls   = CLASS::NONE;
        auto level = uint8_t(0);
        for (auto& dsl : model.condition)
        {
            switch (dsl.header)
            {
            case DSL::class_t:
                cls = fb::model::dsl::class_t(dsl.params).value;
                break;

            case DSL::level:
                level = fb::model::dsl::level(dsl.params).min.value_or(0);
                break;
            }
        }

        sstream << std::endl;
        switch (cls)
        {
        case CLASS::NONE:
            sstream << _TEXT(MESSAGE_EQUIPMENT_NO_CLASS_LIMIT);
            break;

        default:
            sstream << (table::promotion[cls][0].name.has_value() ? fb::model::text(*table::promotion[cls][0].name) : std::string{}) << _TEXT(MESSAGE_EQUIPMENT_CLASS_SUFFIX);
            break;
        }

        sstream << _TEXT(MESSAGE_EQUIPMENT_LEVEL_REQUIRE, level);

        if (model.desc.has_value())
            sstream << std::endl
                    << std::endl
                    << fb::model::text(*model.desc);

        return sstream.str();
    }
    catch (const std::exception& e)
    {
        return "";
    }
}

uint32_t game_bot::simple_item::get_price(const game_bot_controller& controller) const
{
    try
    {
        auto item_model = table::item->name2item(name);
        if (!item_model)
        {
            return 0xFFFFFFFF;
        }

        return item_model->price;
    }
    catch (const std::exception& e)
    {
        return 0xFFFFFFFF;
    }
}