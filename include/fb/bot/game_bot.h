#ifndef __BOT_GAME_H__
#define __BOT_GAME_H__

#include <fb/bot/bot.h>
#include <fb/bot/integration/dialog_bot.h>
#include <fb/bot/integration/dialog_ext_bot.h>
#include <fb/bot/watch.h>
#include <fb/game/protocol.h>
#include <fb/lua.h>
#include <fb/protocol/client_version.h>

#include <chrono>
#include <cstddef>
#include <cstdint>
#include <deque>
#include <functional>
#include <map>
#include <memory>
#include <mutex>
#include <optional>
#include <set>
#include <string>
#include <string_view>
#include <unordered_map>
#include <utility>
#include <vector>

namespace fb::bot {

using namespace fb::model::enum_value;

class game_bot_controller;
class brain;
template <typename ControllerType> class bot;

struct spawned_monster_info
{
    uint32_t                   oid;
    fb::model::point<uint16_t> position;
    uint32_t                   look;
};

class game_bot : public bot<game_bot>
{
public:
    LUA_PROTOTYPE

protected:
    bool accepts(const fb::protocol::header& packet) const override;

public:
    using bot_controller_type       = game_bot_controller;
    using spawned_monster_task      = async::task<spawned_monster_info>;
    using spawned_monster_list_task = async::task<std::vector<spawned_monster_info>>;
    using game_bot_ptr_task         = async::task<std::shared_ptr<game_bot>>;
    using relative_positions_t      = std::vector<std::pair<int, int>>;
    using user_data                 = fb::protocol::game::response::user_list::user_data;

    struct simple_item
    {
        std::string name;
        uint32_t    count = 0;

        simple_item() = default;
        simple_item(std::string_view n, uint32_t c) :
            name(std::string(n)),
            count(c)
        { }

        bool        is_equipment(const game_bot_controller& controller) const;
        std::string get_equipment_info(const game_bot_controller& controller) const;
        uint32_t    get_price(const game_bot_controller& controller) const;
    };

    struct prowess
    {
        int8_t                defense = 0;
        int8_t                dam     = 0;
        int8_t                hit     = 0;
        std::set<std::string> counted;
    };

    struct simple_spell
    {
        std::string name;
        uint8_t     type;

        simple_spell() = default;
        simple_spell(std::string_view n, uint8_t t) :
            name(std::string(n)),
            type(t)
        { }
    };

    struct delay_notice
    {
        std::chrono::steady_clock::time_point at;
        std::chrono::seconds                  left;
    };

    struct death_record
    {
        uint16_t                                  map = 0;
        point<uint16_t>                           at;
        std::chrono::steady_clock::time_point     when;
        std::unordered_map<std::string, uint32_t> items;
        uint32_t                                  money = 0;
    };

    using countdowns = std::map<std::string, std::chrono::steady_clock::time_point>;

    struct simple_npc
    {
        const uint32_t    oid;
        const std::string name;

        simple_npc(uint32_t o, std::string_view n) :
            oid(o),
            name(std::string(n))
        { }
    };

    class sight
    {
    public:
        static constexpr uint16_t ITEM_LOOK = 0xBFFF;

        struct entry
        {
            uint32_t                                                 oid;
            point<uint16_t>                                          position;
            uint16_t                                                 look;
            uint8_t                                                  color;
            std::string                                              name;
            uint8_t                                                  percent = 100;
            std::optional<std::chrono::steady_clock::time_point>     acted;
            std::optional<DIRECTION>                                 direction;
            std::map<uint8_t, std::chrono::steady_clock::time_point> effects;
            std::map<uint8_t, std::chrono::steady_clock::time_point> chants;
            std::chrono::steady_clock::time_point                    shown;
        };

    private:
        struct omen
        {
            uint32_t                              oid;
            uint8_t                               effect;
            std::chrono::steady_clock::time_point at;
        };

        struct dropped_item
        {
            point<uint16_t> position;
            uint16_t        look;
            uint8_t         color;
            std::string     name;
        };

        std::unordered_map<uint32_t, entry> _entries;
        std::unordered_set<uint32_t>        _dead;
        std::unordered_map<uint32_t, entry> _fallen;
        std::vector<dropped_item>           _dropped;
        uint64_t                            _revision = 0;
        std::optional<omen>                 _omen;

        void trace(uint32_t oid);

    public:
        void                                       show(uint32_t oid, const point<uint16_t>& position, uint16_t look, uint8_t color, std::string_view name = {});
        void                                       move(uint32_t oid, const point<uint16_t>& position);
        void                                       act(uint32_t oid);
        void                                       affect(uint32_t oid, uint8_t effect);
        void                                       face(uint32_t oid, DIRECTION direction);
        void                                       hurt(uint32_t oid, uint8_t percent);
        void                                       hide(uint32_t oid);
        void                                       die(uint32_t oid);
        void                                       drop(const point<uint16_t>& position, uint16_t look, uint8_t color, std::string_view name);
        void                                       clear();
        bool                                       dead(uint32_t oid) const;
        const entry*                               fallen(const point<uint16_t>& position) const;
        std::optional<point<uint16_t>>             landed(const point<uint16_t>& near_by, std::chrono::steady_clock::time_point since) const;
        const std::unordered_map<uint32_t, entry>& entries() const;
        uint64_t                                   revision() const;
    };

    class events
    {
    public:
        enum class TYPE : uint8_t
        {
            MESSAGE = 0,
            CHAT    = 1,
            HIT     = 2,
        };

        struct entry
        {
            TYPE        type;
            uint32_t    oid;
            std::string text;
            uint32_t    value;
            uint32_t    extra;
        };

    private:
        mutable std::mutex _mutex;
        std::deque<entry>  _entries;

    public:
        void               push(entry value);
        std::vector<entry> take();
    };

private:
    bool                                                          _inited = false;
    bool                                                          _quit   = false;
    std::chrono::milliseconds                                     _away   = std::chrono::milliseconds(0);
    std::weak_ptr<brain>                                          _brain;
    uint16_t                                                      _map = 0xFFFF;
    std::optional<uint32_t>                                       _instance_slot;
    uint32_t                                                      _oid = 0;
    point<uint16_t>                                               _position;
    bool                                                          _has_position = false;
    fb::stream                                                    _transfer_buffer;
    uint32_t                                                      _transfer_from_bot_id = 0;
    std::optional<fb::bot::credential>                            _credential;
    DIRECTION                                                     _direction = DIRECTION::BOTTOM;
    uint16_t                                                      _look      = 0;
    uint8_t                                                       _color     = 0;
    bool                                                          _dead      = false;
    std::optional<death_record>                                   _dying;
    std::chrono::steady_clock::time_point                         _struck;
    std::vector<std::pair<uint16_t, uint8_t>>                     _accessories;
    std::optional<death_record>                                   _last_death;
    countdowns                                                    _countdowns;
    countdowns                                                    _casts;
    std::optional<std::chrono::steady_clock::time_point>          _refused;
    std::optional<std::chrono::steady_clock::time_point>          _ineffective;
    std::optional<delay_notice>                                   _delayed;
    std::map<std::string, uint8_t>                                _wear;
    std::map<uint8_t, simple_item>                                _items;
    std::unordered_map<std::string, uint64_t>                     _shed;
    std::map<fb::model::enum_value::EQUIPMENT_PARTS, std::string> _gear;
    uint64_t                                                      _sheds = 0;
    std::map<uint8_t, simple_spell>                               _spells;
    uint8_t                                                       _nation        = 0;
    uint8_t                                                       _divine_beast  = 0;
    uint64_t                                                      _info_told     = 0;
    uint64_t                                                      _info_asked    = 0;
    uint8_t                                                       _level         = 0;
    bool                                                          _has_internal  = false;
    uint32_t                                                      _base_hp       = 0;
    uint32_t                                                      _base_mp       = 0;
    uint8_t                                                       _strength      = 0;
    uint8_t                                                       _intelligence  = 0;
    uint8_t                                                       _dexterity     = 0;
    uint32_t                                                      _hp            = 0;
    uint32_t                                                      _lost          = 0;
    uint32_t                                                      _mp            = 0;
    uint32_t                                                      _exp           = 0;
    uint32_t                                                      _money         = 0;
    uint32_t                                                      _crowd_control = 0;
    uint8_t                                                       _mail_count    = 0;
    std::optional<uint8_t>                                        _fast_move;
    uint8_t                                                       _disguised    = 0;
    GENDER                                                        _gender       = GENDER::MALE;
    STATE                                                         _state        = STATE::NORMAL;
    uint8_t                                                       _armor_dress  = 0;
    uint8_t                                                       _armor_color  = 0;
    uint16_t                                                      _weapon_dress = 0;
    uint8_t                                                       _weapon_color = 0;
    uint8_t                                                       _shield_dress = 0;
    uint8_t                                                       _shield_color = 0;
    uint8_t                                                       _head_marker  = 0;
    std::string                                                   _name;
    std::string                                                   _clan_name;
    std::string                                                   _clan_title;
    std::string                                                   _title;
    std::string                                                   _class_name;
    std::chrono::steady_clock::time_point                         _info_received{};
    std::string                                                   _group_info;
    uint8_t                                                       _group_option = 0;
    uint32_t                                                      _remained_exp = 0;
    prowess                                                       _prowess;

    // Last dialog of either opcode (0x2F menu / 0x30 ext) and received message texts,
    // kept for tests that do not know which reply comes next.
    mutable std::mutex                                   _record_mutex;
    uint32_t                                             _dialog_seq = 0;
    std::optional<integration::dialog_bot>               _last_dialog;
    std::optional<integration::dialog_ext_bot>           _last_dialog_ext;
    std::vector<std::string>                             _messages;
    std::vector<user_data>                               _users;
    uint32_t                                             _users_seq = 0;
    std::shared_ptr<async::task_completion_source<bool>> _rouse;
    uint64_t                                             _announced = 0;
    uint64_t                                             _grounded  = 0;

public:
    class sight  sight;
    class events events;
    class watch  watch;

    game_bot(bot_controller<game_bot>& bot_controller, uint32_t id);
    game_bot(bot_controller<game_bot>& bot_controller, uint32_t id, const fb::stream& params);
    ~game_bot();

    uint32_t                                         oid() const;
    void                                             set_oid(uint32_t value);
    uint16_t                                         map() const;
    void                                             set_map(uint16_t value);
    point<uint16_t>                                  position() const;
    void                                             set_position(const point<uint16_t>& value);
    bool                                             has_position() const;
    bool                                             inited() const;
    void                                             inited(bool value);
    bool                                             quit() const;
    void                                             leave();
    std::chrono::milliseconds                        away() const;
    void                                             away(std::chrono::milliseconds value);
    std::shared_ptr<brain>                           attached() const;
    void                                             attached(const std::shared_ptr<brain>& value);
    const fb::stream&                                transfer_buffer() const;
    uint32_t                                         transfer_from_bot_id() const;
    void                                             set_transfer_from_bot_id(uint32_t value);
    const std::optional<fb::bot::credential>&        credential() const;
    void                                             credential(const std::optional<fb::bot::credential>& value);
    DIRECTION                                        direction() const;
    void                                             set_direction(DIRECTION value);
    uint16_t                                         look() const;
    void                                             set_look(uint16_t value);
    uint8_t                                          color() const;
    void                                             set_color(uint8_t value);
    bool                                             is_dead() const;
    void                                             set_dead(bool value);
    void                                             forget_death();
    void                                             set_accessories(std::vector<std::pair<uint16_t, uint8_t>> value);
    const std::vector<std::pair<uint16_t, uint8_t>>& accessories() const;
    void                                             notice(std::string_view kind, uint32_t oid = 0);
    const std::optional<death_record>&               last_death() const;
    void                                             count_down(std::string_view name, std::chrono::milliseconds left);
    void                                             hear(std::string_view text);
    std::map<std::string, std::chrono::milliseconds> casts() const;
    std::optional<std::chrono::milliseconds>         refused() const;
    std::optional<std::chrono::milliseconds>         ineffective() const;
    const std::optional<delay_notice>&               delayed() const;
    const std::map<std::string, uint8_t>&            wear() const;
    void                                             mend();
    std::map<std::string, std::chrono::milliseconds> left() const;
    std::vector<std::string>                         buffs() const;
    bool                                             has_buff(std::string_view name) const;
    void                                             update_spell(uint8_t slot, std::string_view name, uint8_t type);
    void                                             remove_spell(uint8_t slot);
    bool                                             has_spell(uint8_t slot) const;
    const std::map<uint8_t, simple_spell>&           spells() const;
    uint8_t                                          nation() const;
    void                                             set_nation(uint8_t value);
    uint8_t                                          divine_beast() const;
    std::string_view                                 beast_name() const;
    uint64_t                                         ask();
    void                                             told();
    bool                                             answered(uint64_t ticket) const;
    async::task<bool>                                sync(std::chrono::milliseconds timeout);
    void                                             set_divine_beast(uint8_t value);
    uint8_t                                          level() const;
    void                                             set_level(uint8_t value);
    bool                                             has_internal() const;
    void                                             set_has_internal(bool value);
    uint32_t                                         base_hp() const;
    void                                             set_base_hp(uint32_t value);
    uint32_t                                         base_mp() const;
    void                                             set_base_mp(uint32_t value);
    uint8_t                                          strength() const;
    void                                             set_strength(uint8_t value);
    uint8_t                                          intelligence() const;
    void                                             set_intelligence(uint8_t value);
    uint8_t                                          dexterity() const;
    void                                             set_dexterity(uint8_t value);
    uint32_t                                         hp() const;
    void                                             set_hp(uint32_t value);
    void                                             on_update_hp();
    std::chrono::steady_clock::time_point            struck() const;
    uint32_t                                         mp() const;
    void                                             set_mp(uint32_t value);
    uint32_t                                         exp() const;
    void                                             set_exp(uint32_t value);
    uint32_t                                         money() const;
    void                                             set_money(uint32_t value);
    uint32_t                                         crowd_control() const;
    void                                             set_crowd_control(uint32_t value);
    uint8_t                                          mail_count() const;
    void                                             set_mail_count(uint8_t value);
    std::optional<uint8_t>                           fast_move() const;
    void                                             set_fast_move(uint8_t value);
    uint8_t                                          disguised() const;
    void                                             set_disguised(uint8_t value);
    GENDER                                           gender() const;
    void                                             set_gender(GENDER value);
    STATE                                            state() const;
    void                                             set_state(STATE value);
    uint8_t                                          armor_dress() const;
    void                                             set_armor_dress(uint8_t value);
    uint8_t                                          armor_color() const;
    void                                             set_armor_color(uint8_t value);
    uint16_t                                         weapon_dress() const;
    void                                             set_weapon_dress(uint16_t value);
    uint8_t                                          weapon_color() const;
    void                                             set_weapon_color(uint8_t value);
    uint8_t                                          shield_dress() const;
    void                                             set_shield_dress(uint8_t value);
    uint8_t                                          shield_color() const;
    void                                             set_shield_color(uint8_t value);
    uint8_t                                          head_marker() const;
    void                                             set_head_marker(uint8_t value);
    const std::string&                               name() const;
    void                                             set_name(std::string_view value);
    const std::string&                               clan_name() const;
    void                                             set_clan_name(std::string_view value);
    const std::string&                               clan_title() const;
    void                                             set_clan_title(std::string_view value);
    const std::string&                               title() const;
    void                                             set_title(std::string_view value);
    const std::string&                               class_name() const;
    void                                             set_class_name(std::string_view value);
    void                                             mark_info();
    std::chrono::steady_clock::time_point            info_received() const;
    const std::string&                               group_info() const;
    void                                             set_group_info(std::string_view value);
    uint8_t                                          group_option() const;
    void                                             set_group_option(uint8_t value);
    uint32_t                                         remained_exp() const;
    void                                             set_remained_exp(uint32_t value);
    const prowess&                                   prowess() const;
    void                                             set_prowess(const struct prowess& value);
    async::task<void>                                move(DIRECTION direction, int step = 1, const fb::model::timespan& delay = 500ms);
    game_bot_ptr_task                                map_move(std::string_view map_name, uint16_t x, uint16_t y, std::chrono::milliseconds timeout);
    game_bot_ptr_task                                map_move(std::string_view map_name, uint16_t x, uint16_t y, uint32_t slot, std::chrono::milliseconds timeout);
    async::task<void>                                change_level(uint8_t level, std::chrono::milliseconds timeout);
    async::task<void>                                change_stats(uint8_t str, uint8_t dex, uint8_t intelligence, std::chrono::milliseconds timeout);
    async::task<void>                                change_str(uint8_t str, std::chrono::milliseconds timeout);
    async::task<void>                                change_dex(uint8_t dex, std::chrono::milliseconds timeout);
    async::task<void>                                change_int(uint8_t intelligence, std::chrono::milliseconds timeout);
    async::task<void>                                change_gender(GENDER gender, std::chrono::milliseconds timeout);
    async::task<void>                                change_base_hp(uint32_t hp, std::chrono::milliseconds timeout);
    async::task<void>                                change_base_mp(uint32_t mp, std::chrono::milliseconds timeout);
    async::task<void>                                change_hp(uint32_t hp, std::chrono::milliseconds timeout);
    async::task<void>                                change_mp(uint32_t mp, std::chrono::milliseconds timeout);
    async::task<void>                                direction(DIRECTION direction, std::chrono::milliseconds timeout);
    void                                             update_item(uint8_t slot, std::string_view name, uint32_t count);
    void                                             remove_item(uint8_t slot);
    std::optional<simple_item>                       get_item(uint8_t slot) const;
    std::optional<simple_spell>                      get_spell(uint8_t slot) const;
    bool                                             has_item(uint8_t slot) const;
    const std::map<uint8_t, simple_item>&            items() const;
    bool                                             has_item_by_name(std::string_view name) const;
    static std::string_view                          item_stem(std::string_view name);
    uint64_t                                         shed(std::string_view name) const;
    void                                             wear(std::string_view name);
    void                                             strip(fb::model::enum_value::EQUIPMENT_PARTS parts);
    std::vector<std::string>                         gear(fb::model::enum_value::ITEM_TYPE type) const;
    uint16_t                                         get_item_count_by_name(std::string_view name) const;
    uint8_t                                          get_item_slot_by_name(std::string_view name) const;
    uint8_t                                          get_spell_slot_by_name(std::string_view name) const;
    void                                             remove_buffs();
    void                                             record_dialog(const integration::dialog_bot& dialog);
    void                                             record_dialog(const integration::dialog_ext_bot& dialog);
    uint32_t                                         last_dialog(std::optional<integration::dialog_bot>& dialog, std::optional<integration::dialog_ext_bot>& dialog_ext) const;
    void                                             record_message(std::string_view text);
    std::vector<std::string>                         take_messages();
    void                                             record_users(const std::vector<user_data>& users);
    uint32_t                                         users(std::vector<user_data>& users) const;
    void                                             chat(std::string_view message);
    async::task<void>                                create_item(std::string_view item_name, uint32_t count, std::chrono::milliseconds timeout);
    async::task<simple_npc>                          create_npc(std::string_view npc_name, std::chrono::milliseconds timeout);
    async::task<void>                                change_money(uint32_t amount, std::chrono::milliseconds timeout);
    async::task<void>                                drop_item(uint8_t index, bool all, std::chrono::milliseconds timeout);
    async::task<void>                                drop_money(uint32_t amount, std::chrono::milliseconds timeout);
    async::task<bool>                                equip(uint8_t slot, std::chrono::milliseconds timeout);
    async::task<bool>                                unequip(EQUIPMENT_PARTS parts, std::chrono::milliseconds timeout);
    async::task<void>                                sleep(std::chrono::milliseconds timeout);
    void                                             announce(std::string_view topic);
    void                                             rouse();
    std::vector<fb::bot::watch::change>              changes();
    async::task<void>                                change_class(std::string_view class_name, std::chrono::milliseconds timeout);
    async::task<void>                                change_beast(std::string_view beast_name, std::chrono::milliseconds timeout);
    spawned_monster_task                             spawn_monster(std::string_view monster_name, uint16_t x, uint16_t y, std::chrono::milliseconds timeout);
    async::task<void>                                spawn_monsters_bulk(std::string_view monster_name, uint8_t range, std::chrono::milliseconds timeout);
    spawned_monster_list_task                        spawn_monsters_relative(std::string_view monster_name, const relative_positions_t& relative_positions, std::chrono::milliseconds timeout);
    spawned_monster_task                             spawn_monster_relative(std::string_view monster_name, int relative_x, int relative_y, std::chrono::milliseconds timeout);
    async::task<bool>                                set_max_hp_mp(int max_hp, int max_mp, std::chrono::milliseconds timeout);
    async::task<bool>                                set_current_hp_mp(int current_hp, int current_mp, std::chrono::milliseconds timeout);
    async::task<bool>                                setup_bot_stats(int max_hp, int max_mp, std::optional<int> current_hp, std::optional<int> current_mp, std::chrono::milliseconds timeout);
    async::task<uint8_t>                             learn_spell(std::string_view spell_name, std::chrono::milliseconds timeout);
    async::task<size_t>                              learn_spells(const std::vector<std::string>& spell_names, std::chrono::milliseconds timeout);
    async::task<void>                                clear_all_spells(std::chrono::milliseconds timeout);
    async::task<void>                                clear_all_drop_items(std::chrono::milliseconds timeout);
    async::task<void>                                clear_inventory(std::chrono::milliseconds timeout);
    async::task<void>                                fill_inventory(std::string_view name, std::chrono::milliseconds timeout);
    async::task<void>                                move_bot_back_to_position(const fb::model::point<uint16_t>& original_position, std::chrono::milliseconds interval, std::chrono::milliseconds timeout);
    async::task<void>                                reverse_condition(const std::vector<fb::model::dsl>& conditions, std::chrono::milliseconds timeout);
    async::task<void>                                apply_condition(const std::vector<fb::model::dsl>& conditions, std::chrono::milliseconds timeout);
    async::task<void>                                update_internal_info(std::chrono::milliseconds timeout);
    async::task<bool>                                invite_group(std::shared_ptr<game_bot> target, std::chrono::milliseconds timeout);
    async::task<bool>                                leave_group(std::chrono::milliseconds timeout);
    async::task<bool>                                kick_group(std::shared_ptr<game_bot> target, std::chrono::milliseconds timeout);
    game_bot_ptr_task                                transfer(const fb::protocol::header& protocol, const fb::model::timespan& timeout = 15s, bool encrypt = true, bool wrap = true);
    async::task<bool>                                logout(const fb::model::timespan& timeout);
    game_bot_ptr_task                                login(const fb::model::timespan& timeout);

private:
    // Resolves with the bot that replaces this one once it has logged in on the new connection.
    game_bot_ptr_task wait_reconnect(const fb::model::timespan& timeout);
    game_bot_ptr_task follow(std::function<async::task<void>()> move, const fb::model::timespan& timeout);
};

} // namespace fb::bot

#endif
