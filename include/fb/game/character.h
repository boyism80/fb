#ifndef __CHARACTER_H__
#define __CHARACTER_H__

#include <fb/game/achievement.h>
#include <fb/game/appearance.h>
#include <fb/game/bulletin.h>
#include <fb/game/collection.h>
#include <fb/game/dialog.h>
#include <fb/game/follow.h>
#include <fb/game/life.h>
#include <fb/game/mail_box.h>
#include <fb/game/marketplace.h>
#include <fb/game/matchmaker.h>
#include <fb/game/mob.h>
#include <fb/game/protocol/group_portrait.h>
#include <fb/game/quest.h>
#include <fb/game/stat.h>
#include <fb/game/storage.h>
#include <fb/game/spectate.h>
#include <fb/game/trade.h>
#include <fb/game/unsettled.h>
#include <fb/model/datetime.h>
#include <fb/protocol/client_version.h>
#include <fb/protocol/flatbuffer/protocol.h>
#include <fb/socket.h>
#include <fb/synchronized.h>

#include <json/json.h>

#include <array>
#include <chrono>
#include <cstddef>
#include <cstdint>
#include <functional>
#include <list>
#include <map>
#include <memory>
#include <optional>
#include <shared_mutex>
#include <string>
#include <string_view>
#include <unordered_map>
#include <vector>

namespace fb {
class stream;
}

namespace fb::protocol::internal::response {
class Ban;
class Unban;
} // namespace fb::protocol::internal::response

namespace fb::game {

class group;
class map;
class match;

struct friend_entry
{
    uint32_t    uid = 0;
    std::string name;
    bool        mutual = false;
};

struct transfer_match
{
    uint64_t id         = 0;
    uint32_t type       = 0;
    uint32_t team       = 0;
    uint32_t expected   = 0;
    uint32_t team_count = 0;
};

struct transfer_option
{
    std::optional<transfer_match>  match;
    std::optional<transfer_follow> follow;
};

struct shown_buff
{
    std::string         name;
    fb::model::datetime end;

    bool operator== (const shown_buff&) const = default;

    static std::vector<shown_buff> from(const buffs& buffs);
};

struct character_status
{
    NATION       nation       = NATION::GOGURYEO;
    DIVINE_BEAST divine_beast = DIVINE_BEAST::AZURE_DRAGON;
    CLASS        cls          = CLASS::NONE;
    uint8_t      level        = 0;
    uint8_t      str          = 0;
    uint8_t      intelligence = 0;
    uint8_t      dex          = 0;
    int16_t      reputation   = 0;
    uint16_t     evaluation   = 0;
    uint64_t     hp           = 0;
    uint64_t     maxhp        = 0;
    uint64_t     mp           = 0;
    uint64_t     maxmp        = 0;
    uint64_t     exp          = 0;
    uint64_t     money        = 0;
    bool         blind        = false;

    std::vector<shown_buff> buffs;

    static character_status from(const character& ch);
};

struct character_profile
{
    using appearance_t = character_appearance<fb::protocol::CLIENT_VERSION::v651>;

    struct worn
    {
        uint16_t    look  = 0;
        uint8_t     color = 0;
        std::string name;

        bool operator== (const worn&) const = default;
    };

    struct mark
    {
        uint8_t     icon  = 0;
        uint8_t     color = 0;
        std::string text;

        bool operator== (const mark&) const = default;
    };

    struct card
    {
        DIVINE_BEAST        divine_beast = DIVINE_BEAST::AZURE_DRAGON;
        CLASS               cls          = CLASS::NONE;
        uint8_t             promotion    = 0;
        std::string         clan_name;
        std::string         clan_title;
        std::string         spouse;
        std::optional<worn> weapon;
        std::optional<worn> armor;
        std::optional<worn> shield;
        std::optional<worn> helmet;
        std::optional<worn> left_ring;
        std::optional<worn> right_ring;
        std::optional<worn> left_auxiliary;
        std::optional<worn> right_auxiliary;
        std::vector<mark>   marks;
        bool                groupable    = false;
        bool                tradable     = false;
        bool                pk_protected = false;

        bool operator== (const card&) const = default;
    };

    card         shown;
    appearance_t appearance;
    std::string  title;
    std::string  group;
    int8_t       defense       = 0;
    int8_t       dam           = 0;
    int8_t       hit           = 0;
    uint64_t     remaining_exp = 0;

    static character_profile from(const character& ch);
};

struct spectate_view
{
    uint64_t                                 revision = 0;
    std::optional<CLASS>                     cls;
    std::shared_ptr<const character_profile> profile;
    std::vector<shown_buff>                  buffs;
    bool                                     blind = false;
};

enum class transfer_result : uint8_t
{
    NOT_STARTED,
    FAILED,
    STARTED,
};

class character : public life
{
    friend class mob;

public:
    using object::map;
    using object::position;
    using object::show;
    using object::update_external;

    class container;

private:
    using mob_vector_t      = std::vector<std::shared_ptr<fb::game::mob>>;
    using achievement_map_t = std::map<uint32_t, std::shared_ptr<achievement>>;

    enum class LOGIN_STATE : uint8_t
    {
        LOADING,
        LOADED,
        ABORTED,
        TRANSFERRING,
        TRANSFERRED,
    };

public:
    LUA_PROTOTYPE

    static constexpr size_t MAX_TITLE_LENGTH = 32;

    struct listener_t;

    struct initial_params : fb::game::life::initial_params
    {
    public:
        std::shared_ptr<fb::socket<character>>  socket;
        uint32_t                                id    = 0;
        uint32_t                                world = 0;
        std::string                             name;
        std::optional<uint32_t>                 birthday         = std::nullopt;
        fb::model::datetime                     created_date     = fb::model::datetime::utc_now();
        fb::model::datetime                     updated_date     = fb::model::datetime::utc_now();
        std::optional<fb::model::datetime>      first_login_date = std::nullopt;
        ROLE                                    role             = ROLE::USER;
        CLASS                                   class_type       = CLASS::NONE;
        uint8_t                                 promotion        = 0;
        uint16_t                                color            = 0;
        DIRECTION                               direction        = DIRECTION::BOTTOM;
        uint16_t                                hair             = 0;
        uint8_t                                 face             = 0;
        uint16_t                                ridable_id       = 1;
        uint64_t                                money            = 0;
        GENDER                                  gender           = GENDER::MALE;
        uint8_t                                 level            = 1;
        uint64_t                                exp              = 0;
        STATE                                   state            = STATE::NORMAL;
        std::string                             title;
        std::optional<uint8_t>                  armor_color         = std::nullopt;
        std::optional<uint8_t>                  weapon_color        = std::nullopt;
        std::optional<uint8_t>                  shield_color        = std::nullopt;
        std::optional<character_appearance<>>   mimicry             = std::nullopt;
        NATION                                  nation              = NATION::GOGURYEO;
        DIVINE_BEAST                            divine_beast        = DIVINE_BEAST::AZURE_DRAGON;
        bool                                    super_hide          = false;
        int16_t                                 reputation          = 0;
        uint16_t                                evaluation          = 0;
        uint32_t                                evaluation_playtime = 0;
        std::map<uint32_t, fb::model::datetime> evaluated_targets;
        fb::protocol::CLIENT_VERSION            client_version = fb::protocol::CLIENT_VERSION::v550;
        fb::protocol::CLIENT_UI_MODE            ui_mode        = fb::protocol::CLIENT_UI_MODE::OLD;
    };

    /**
     * Ping state for keepalive: last ping time, token, and whether pong was received.
     * enabled is false until login init completes, and is cleared when a process
     * transfer starts so the character is not a ping target during the handoff.
     */
    struct ping_state_t
    {
        fb::model::datetime last_ping_time = fb::model::datetime::utc_now();
        uint32_t            token          = 0;
        bool                pong_received  = true;
        bool                enabled        = false;
    };

    class clan
    {
    private:
        character&              _owner;
        std::optional<uint32_t> _id = std::nullopt;

    public:
        explicit clan(character& owner);

    private:
        [[nodiscard]] async::task<std::optional<bool>> transfer_money(uint32_t clan_id, int64_t clan_delta, int64_t money_delta);

    public:
        const std::optional<uint32_t>&                 id() const;
        void                                           id(std::optional<uint32_t> value);
        void                                           reset();
        async::task<void>                              leave(std::string message);
        async::task<void>                              on_changed();
        [[nodiscard]] async::task<std::optional<bool>> deposit(uint64_t amount);
        [[nodiscard]] async::task<std::optional<bool>> withdraw(uint64_t amount);
        async::task<void>                              settle_money(uint64_t request_id);
        void                                           complete_money(uint64_t request_id, bool applied);
        [[nodiscard]] async::task<bool>                map(std::shared_ptr<fb::game::map> map, std::optional<fb::model::point16_t> position, map_options options, uint32_t clan_id, uint64_t money, uint64_t clan_money);
        async::task<void>                              settle_fee(uint64_t request_id);
    };

    class marriage
    {
    private:
        static constexpr auto VISIT_TIMEOUT_MS = 10 * 1000;

        character&                                    _owner;
        std::optional<uint32_t>                       _spouse_id = std::nullopt;
        std::string                                   _spouse_name;
        fb::model::datetime                           _remarriage_after;
        uint32_t                                      _divorce_count = 0;
        const std::shared_ptr<fb::async_shared_mutex> _write_lock    = std::make_shared<fb::async_shared_mutex>();
        std::optional<fb::model::datetime>            _asked_at;

    public:
        explicit marriage(character& owner);

    private:
        std::optional<std::string>                                          refusal(const character& target) const;
        async::task<std::array<std::shared_ptr<fb::async_shared_mutex>, 2>> lock(character& spouse);

    public:
        const std::optional<uint32_t>&                        spouse_id() const;
        const std::string&                                    spouse_name() const;
        uint32_t                                              divorce_count() const;
        bool                                                  remarryable() const;
        [[nodiscard]] async::task<std::optional<std::string>> marry(std::shared_ptr<character> target);
        [[nodiscard]] async::task<std::optional<std::string>> divorce();
        void                                                  restore(const fb::protocol::internal::Marriage& row);
        [[nodiscard]] async::task<bool>                       ask_visit();
        [[nodiscard]] async::task<void>                       answer_visit(uint32_t host, uint32_t uid);
        [[nodiscard]] async::task<void>                       visit(fb::protocol::internal::response::AnswerVisit answer);
    };

    class friends
    {
    private:
        character&                _owner;
        std::vector<friend_entry> _entries;
        uint64_t                  _revision      = 0;
        uint64_t                  _sent_revision = 0;

    public:
        explicit friends(character& owner);

        const std::vector<friend_entry>& entries() const;
        void                             load(std::vector<friend_entry> value, uint64_t revision);
        uint64_t                         next_revision();
        void                             update(uint32_t uid, std::string_view name, bool mutual);
        bool                             is_mutual(uint32_t uid) const;
        bool                             is_mutual(std::string_view name) const;
        bool                             has_mutual() const;
        [[nodiscard]] async::task<bool>  broadcast(std::string_view message, MESSAGE_TYPE type, bool mutual_only = true);
        void                             sync(uint8_t enabled);
    };

    class group
    {
    private:
        character&              _owner;
        std::optional<uint64_t> _id = std::nullopt;

    public:
        explicit group(character& owner);

        const std::optional<uint64_t>&  id() const;
        bool                            enter(fb::game::group& group);
        [[nodiscard]] async::task<void> leave(std::string message);
        void                            detach();
        void                            refresh_portrait();
    };

    class evaluation
    {
    private:
        character&                              _owner;
        uint16_t                                _score = 0;
        fb::model::datetime                     _tick;
        std::chrono::milliseconds               _playtime{0};
        std::map<uint32_t, fb::model::datetime> _targets;

    public:
        evaluation(character& owner, const fb::model::datetime& now, uint16_t score, uint32_t playtime, const std::map<uint32_t, fb::model::datetime>& targets);

    private:
        static bool               cooling_down(const fb::model::datetime& evaluated_at, const fb::model::datetime& now);
        std::chrono::milliseconds earned(const fb::model::datetime& now) const;
        void                      assign(uint16_t value);
        void                      spend(uint32_t target, const fb::model::datetime& now);
        void                      refund(uint32_t target, const std::optional<fb::model::datetime>& previous);

    public:
        uint16_t                        score() const;
        void                            score(uint16_t value);
        void                            accumulate(const fb::model::datetime& now);
        void                            shift(const fb::model::timespan& delta);
        [[nodiscard]] async::task<void> evaluate(std::string target_name, bool raise);
        void                            to_protocol(fb::protocol::internal::Character& dto) const;
    };

    class home
    {
    public:
        struct spot
        {
            uint32_t             map = 0;
            fb::model::point16_t position;
        };

    private:
        character&          _owner;
        std::optional<spot> _spot;

    public:
        explicit home(character& owner);

    private:
        void disconnect();

    public:
        const std::optional<spot>&      pinned() const;
        bool                            pin();
        void                            unpin();
        void                            restore(uint32_t map, const fb::model::point16_t& position);
        bool                            savable() const;
        void                            to_protocol(fb::protocol::internal::Character& dto) const;
        [[nodiscard]] async::task<bool> recall();
    };

    class follow
    {
    private:
        character& _owner;

    public:
        explicit follow(character& owner);

        [[nodiscard]] async::task<std::optional<fb::protocol::internal::response::Locate>> locate(std::string name);
        [[nodiscard]] async::task<bool>                                                    start(FOLLOW_TYPE type, std::string name);
        [[nodiscard]] async::task<bool>                                                    start(FOLLOW_TYPE type, std::string name, std::string ip, uint16_t port, uint8_t host);
        [[nodiscard]] async::task<bool>                                                    summon(std::string name);
    };

    class companions
    {
    public:
        enum class type : uint8_t
        {
            SUMMON = 0,
            CLONE  = 1,
        };

    private:
        static constexpr size_t _count = 2;

        character&                       _owner;
        std::array<mob_vector_t, _count> _mobs{};

        static size_t          index(type value);
        static type            of(mob::spawn_type value);
        static mob::spawn_type spawn_of(type value);
        mob_vector_t&          at(type value);
        const mob_vector_t&    at(type value) const;

    public:
        explicit companions(character& owner);

        [[nodiscard]] async::task<std::shared_ptr<fb::game::mob>> spawn(const fb::model::mob& model, const fb::model::point16_t& position, std::optional<type> kind, bool notify);
        const mob_vector_t&                                       get(type value) const;
        bool                                                      detach(fb::game::mob& mob);
        [[nodiscard]] async::task<void>                           clear(type value, const fb::game::map* only_map = nullptr);
        [[nodiscard]] async::task<void>                           clear();
        void                                                      echo(const fb::model::spell& model);
        bool                                                      share_hit(life& hit_target, uint64_t value, const std::shared_ptr<life>& attacker, const damage_opts& opts, damage_settle& settle);
    };

    class options
    {
    private:
        character& _owner;
        bool       _values[static_cast<uint8_t>(OPTION::VISIBLE_HELMET) + 1] = {
            1,
        };

    public:
        explicit options(character& owner);

    private:
        void assign(OPTION key, bool value, bool notify);

    public:
        bool                            enabled(OPTION key) const;
        void                            load(const fb::protocol::internal::Option& row);
        [[nodiscard]] async::task<bool> change(std::vector<std::pair<OPTION, bool>> changes);
    };

    class whisper_block
    {
    private:
        static constexpr size_t MAX_SIZE = 20;

        character&                      _owner;
        std::unordered_set<std::string> _names;
        std::unordered_set<std::string> _unconfirmed;
        bool                            _unsaved = false;

        [[nodiscard]] async::task<void> save();

    public:
        explicit whisper_block(character& owner);

        void                            load(const std::vector<std::string>& names, bool confirmed);
        [[nodiscard]] async::task<void> add(std::string name);
        [[nodiscard]] async::task<void> remove(std::string name);
        [[nodiscard]] async::task<void> discard_unconfirmed();
        bool                            contains(const std::string& name) const;
    };

    class bow
    {
    private:
        character&                         _owner;
        std::optional<fb::model::datetime> _drawn;

        bool                               armed() const;
        float                              rate(uint8_t power, const fb::model::timespan& elapsed) const;
        bool                               covers(SHOT shot, const life& centre, const life& target) const;
        std::vector<std::shared_ptr<life>> candidates(const std::vector<uint32_t>& oids) const;
        std::vector<strike_target>         targets(SHOT shot, const std::vector<uint32_t>& oids) const;

    public:
        explicit bow(character& owner);

        uint8_t                            mode() const;
        std::optional<fb::model::timespan> elapsed() const;
        void                               draw();
        [[nodiscard]] async::task<void>    shoot(uint8_t power, std::vector<uint32_t> oids);
        void                               cancel();
    };

    class dialog
    {
    public:
        struct pending
        {
            fb::lua::context*        context = nullptr;
            uint16_t                 limit   = 0;
            std::vector<std::string> choices;
        };

    private:
        fb::lua::context*        _context = nullptr;
        fb::game::dialog::reply  _reply   = fb::game::dialog::reply::TEXT;
        uint16_t                 _limit   = 0xFF;
        std::vector<std::string> _choices;

    public:
        void    open(fb::lua::context* context, fb::game::dialog::reply reply, uint16_t limit = 0xFF);
        void    open(fb::lua::context* context, fb::game::dialog::reply reply, std::vector<std::string> choices);
        pending take(fb::game::dialog::reply reply);
        void    cancel(std::string_view reason);
        bool    opened() const;
    };

private:
    const fb::model::datetime                        _created_date;
    const fb::model::datetime                        _updated_date;
    const std::string                                _name;
    uint32_t                                         _world = 0;
    ROLE                                             _role;
    std::optional<uint32_t>                          _birthday;
    uint16_t                                         _hair             = 0;
    uint8_t                                          _face             = 0;
    uint8_t                                          _color            = 0;
    std::optional<uint8_t>                           _armor_color      = 0;
    std::optional<uint8_t>                           _weapon_color     = std::nullopt;
    std::optional<uint8_t>                           _shield_color     = std::nullopt;
    uint64_t                                         _experience       = 0;
    NATION                                           _nation           = NATION::GOGURYEO;
    DIVINE_BEAST                                     _divine_beast     = DIVINE_BEAST::AZURE_DRAGON;
    int16_t                                          _reputation       = 0;
    GENDER                                           _gender           = GENDER::MALE;
    STATE                                            _state            = STATE::NORMAL;
    uint16_t                                         _ridable_id       = 1;
    uint8_t                                          _level            = 1;
    CLASS                                            _class            = CLASS::NONE;
    uint8_t                                          _promotion        = 0;
    uint64_t                                         _money            = 0;
    std::optional<character_appearance<>>            _mimicry          = std::nullopt;
    std::string                                      _title            = "";
    uint16_t                                         _weapon_damage    = 0;
    bool                                             _detect           = false;
    bool                                             _super_hide       = false;
    std::atomic<LOGIN_STATE>                         _login_state      = LOGIN_STATE::LOADING; // raced by login and on_disconnected
    mutable std::optional<fb::model::datetime>       _first_login_date = std::nullopt;
    fb::model::datetime                              _last_afk_time;
    mutable std::optional<fb::model::point<int32_t>> _camera_pivot = std::nullopt;
    std::weak_ptr<fb::socket<character>>             _socket;
    ping_state_t                                     _ping_state;
    std::optional<std::pair<uint32_t, uint16_t>>     _world_map      = std::nullopt;
    bool                                             _settling_death = false;

public:
    const uint32_t                                id;
    const fb::protocol::CLIENT_VERSION            client_version;
    const fb::protocol::CLIENT_UI_MODE            ui_mode;
    std::shared_ptr<fb::game::trade>              trade;
    std::shared_ptr<fb::game::spectate>           spectate;
    std::weak_ptr<fb::game::spectate>             watching;
    spectate_view                                 view;
    fb::game::items                               items;
    fb::game::quests                              quests;
    fb::game::character_collections               collections;
    fb::game::bulletin                            bulletin = fb::game::bulletin(*this);
    fb::game::mail_box                            mail_box = fb::game::mail_box(*this);
    fb::game::storage_box                         storage_box;
    fb::game::marketplace                         marketplace;
    fb::game::unsettled_requests                  unsettled;
    class clan                                    clan;
    class marriage                                marriage;
    class friends                                 friends;
    class group                                   group;
    class evaluation                              evaluation;
    class companions                              companions;
    class options                                 options;
    class whisper_block                           whisper_block;
    class bow                                     bow;
    class home                                    home;
    class follow                                  follow;
    fb::game::matchmaker                          matchmaker;
    std::unordered_map<std::string, Json::Value>  vars;
    class dialog                                  dialog;
    achievement_map_t                             achievements;
    listener_t&                                   listener;
    character_stat                                stat;
    const std::shared_ptr<fb::async_shared_mutex> save_lock = std::make_shared<fb::async_shared_mutex>();

    character(fb::game::server& server, const initial_params& params);
    ~character();

private:
    bool                            begin_transfer();
    void                            cancel_transfer(std::string_view message);
    bool                            hand_off();
    void                            hit(uint64_t value, const std::shared_ptr<life>& attacker, const damage_opts& opts, damage_settle& settle) override;
    uint64_t                        limited_exp(uint64_t exp) const;
    fb::model::point16_t            viewport_centered(const fb::model::point16_t& position) const;
    fb::model::point<int32_t>       screen_origin(const fb::model::point16_t& position) const;
    void                            camera_pivot() const;
    void                            recenter_camera();
    bool                            level_up();
    bool                            max_level() const;
    float                           experience_percent() const;
    void                            stop_bgm(uint16_t bgm_id = 0);
    [[nodiscard]] async::task<void> death_warp();
    void                            award_exp(uint64_t exp);
    async::task<void>               death_penalty();
    async::task<void>               death_loss();
    async::task<void>               reward_kill(uint32_t id, const mob_vector& mobs) override;
    void                            enqueue_death_warp();
    [[nodiscard]] async::task<void> ride(mob& horse, uint16_t ridable_id = 1);
    void                            restrict_super_hide();
    async::task<void>               invoke_map_walk(fb::game::map& map);

protected:
    void                       on_direction_changed() override final;
    void                       on_map_entered(fb::game::map& map) override final;
    void                       on_map_left(fb::game::map& map) override final;
    async::task<void>          on_swing(uint32_t attack_count) override final;
    script_hooks::ptr          strike_hooks() const override final;
    OBJECT_TYPE                strike_type() const override final;
    std::vector<strike_target> strike_targets(const std::shared_ptr<life>& victim, const strike_effect& effect) const override final;
    void                       swing_sound() override final;
    float                      enchant_rate() const override final;
    const character*           controller() const override final;

public:
    void                                         on_init() override final;
    size_t                                       send(const fb::stream& stream, bool encrypt = true, bool wrap = true) override final;
    size_t                                       send(const fb::protocol::header& response, bool encrypt = true, bool wrap = true) override final;
    [[nodiscard]] async::task<size_t>            send_immediate(const fb::stream& stream, bool encrypt = true, bool wrap = true);
    [[nodiscard]] async::task<size_t>            send_immediate(const fb::protocol::header& response, bool encrypt = true, bool wrap = true);
    OBJECT_TYPE                                  what() const override final;
    async::task<void>                            attack(DURATION duration = DURATION::ATTACK, std::shared_ptr<life> victim = nullptr) override final;
    uint64_t                                     normal_attack_damage(MOB_SIZE size) const override final;
    bool                                         calculate_miss(life& you, FACING facing) const override final;
    void                                         action(ACTION action, DURATION duration, uint8_t sound = 0x00) override final;
    std::string                                  name() const override final;
    uint16_t                                     look() const override final;
    uint16_t                                     hair() const;
    uint8_t                                      face() const;
    uint16_t                                     ridable_id() const;
    uint8_t                                      color() const override final;
    [[nodiscard]] async::task<bool>              map(std::shared_ptr<fb::game::map> map, std::optional<fb::model::point16_t> position = std::nullopt, map_options options = {}) override final;
    void                                         update_map(const fb::game::map& map) override final;
    void                                         update_bgm(uint16_t bgm, uint8_t volume) override final;
    void                                         update_position() override final;
    bool                                         position(uint16_t x, uint16_t y, bool refresh = false) override final;
    [[nodiscard]] async::task<bool>              move(DIRECTION direction) override final;
    fb::model::point16_t                         viewport() const;
    fb::model::point16_t                         viewport(const fb::model::point16_t& position) const;
    fb::model::area<uint16_t>                    sight_area(const fb::model::point16_t& position) const override;
    bool                                         condition(const std::vector<fb::model::dsl>& conditions) const override final;
    fb::thread*                                  thread() const override final;
    void                                         assert_thread() const override final;
    void                                         update(UPDATE_STATE_LEVEL value = UPDATE_STATE_LEVEL::EXP_MONEY | UPDATE_STATE_LEVEL::CROWD_CONTROL) override final;
    void                                         kill(DESTROY_TYPE destroy_type = DESTROY_TYPE::DEFAULT) override final;
    [[nodiscard]] async::task<void>              settle_death(std::shared_ptr<fb::game::object> killer = nullptr);
    bool                                         settling_death() const;
    void                                         handle_death(std::shared_ptr<fb::game::object> killer = nullptr) override final;
    void                                         update_id() override final;
    bool                                         super_hide() const override final;
    bool                                         hidden() const override final;
    bool                                         hidden(const fb::game::object& target) const override final;
    bool                                         hidden(ROLE role) const override final;
    void                                         refresh_concealment();
    void                                         show() override final;
    void                                         update_external() override final;
    void                                         introduce();
    void                                         watch(const fb::game::spectate& session, const character_status& status, const std::shared_ptr<const character_profile>& profile, uint64_t revision, std::string_view name);
    void                                         unwatch(const fb::game::spectate& session);
    bool                                         blind() const;
    std::shared_ptr<fb::game::appearance>        appearance() const override;
    bool                                         portrait() const override;
    bool                                         is_first_login() const;
    [[nodiscard]] const fb::model::datetime&     created_date() const;
    bool                                         inited() const;
    bool                                         loaded() const;
    bool                                         complete_login();
    bool                                         abort_login();
    [[nodiscard]] async::task<transfer_result>   transfer(fb::game::map& map, const fb::model::point16_t& position, const transfer_option& option = {}, map_callback before = {});
    [[nodiscard]] async::task<transfer_result>   transfer(fb::game::map& map, const fb::model::point16_t& position, std::string ip, uint16_t port, uint8_t host, const transfer_option& option = {}, map_callback before = {});
    bool                                         transferring() const;
    bool                                         transferred() const;
    ROLE                                         role() const;
    uint32_t                                     world() const;
    void                                         role(ROLE value);
    const std::optional<uint32_t>&               birthday() const;
    void                                         birthday(const std::optional<uint32_t>& value);
    void                                         hair(uint16_t value);
    void                                         face(uint8_t value);
    void                                         ridable_id(uint16_t value);
    void                                         color(uint8_t value);
    std::optional<uint8_t>                       armor_color() const;
    void                                         armor_color(std::optional<uint8_t> value);
    std::optional<uint8_t>                       weapon_color() const;
    void                                         weapon_color(std::optional<uint8_t> value);
    std::optional<uint8_t>                       shield_color() const;
    void                                         shield_color(std::optional<uint8_t> value);
    const std::optional<character_appearance<>>& mimicry() const;
    void                                         mimicry(std::optional<character_appearance<>> value);
    NATION                                       nation() const;
    bool                                         nation(NATION value);
    DIVINE_BEAST                                 divine_beast() const;
    bool                                         divine_beast(DIVINE_BEAST value);
    int16_t                                      reputation() const;
    void                                         reputation(int16_t value);
    uint8_t                                      level() const;
    void                                         level(uint8_t value);
    GENDER                                       gender() const;
    void                                         gender(GENDER value);
    STATE                                        state() const;
    STATE                                        state_to(const fb::game::object& to, STATE state) const;
    void                                         state(STATE value);
    bool                                         revive();
    static uint64_t                              revived_hp(uint64_t hp);
    void                                         log_chat(std::string_view message, std::string_view chat_type);
    CLASS                                        cls() const;
    void                                         cls(CLASS value);
    uint8_t                                      promotion() const;
    void                                         promotion(uint8_t value);
    uint64_t                                     exp() const;
    void                                         exp(uint64_t value);
    uint64_t                                     add_exp(uint64_t value, bool limit = false, bool notify = false);
    uint64_t                                     reduce_exp(uint64_t value);
    uint64_t                                     money() const;
    void                                         money(uint64_t value);
    uint64_t                                     money_free_space() const;
    uint64_t                                     money_add(uint64_t value);
    void                                         money_reduce(uint64_t value);
    [[nodiscard]] async::task<fb::game::cash*>   money_drop(uint64_t value);
    void                                         update_option();
    void                                         update_map();
    void                                         update_map(const fb::game::map& map, const fb::model::point16_t& begin, const fb::model::size8_t& size, uint16_t crc = 0);
    void                                         update_buff();
    void                                         update_internal();
    void                                         update_time(uint8_t hours, uint8_t minutes);
    void                                         init();
    void                                         screen_refresh();
    const std::string&                           title() const;
    bool                                         title(std::string_view value);
    void                                         assert_state(STATE value) const;
    void                                         assert_state(const std::vector<STATE>& values) const;
    void                                         assert_items_editable() const;
    [[nodiscard]] async::task<bool>              move(const fb::model::point16_t& before, uint8_t walk_queue_slot = 0);
    [[nodiscard]] async::task<bool>              move(DIRECTION direction, const fb::model::point16_t& before, uint8_t walk_queue_slot = 0);
    [[nodiscard]] async::task<void>              ride(uint16_t ridable_id = 1);
    [[nodiscard]] async::task<void>              unride();
    bool                                         alive() const;
    void                                         message(std::string_view message, MESSAGE_TYPE type = MESSAGE_TYPE::STATE);
    async::task<void>                            whisper(std::string receiver_name, std::string message);
    void                                         thread(fb::thread* value);
    void                                         browse_ch(const character& ch);
    void                                         item_tooltip(const item& iteem, uint16_t position);
    async::task<void>                            show_user_list();
    void                                         show_world_map(uint32_t id, uint16_t index);
    std::optional<std::pair<uint32_t, uint16_t>> close_world_map();
    void                                         timer(uint32_t time, TIMER_TYPE type);
    void                                         weather(WEATHER_TYPE weather);
    void                                         bright(uint8_t value);
    void                                         ping(uint32_t token);
    void                                         save_ack();
    void                                         bulk_objects_update(const std::vector<object*>& objects);
    void                                         ad(uint32_t width, uint32_t height, std::string_view url, uint8_t time);
    void                                         web(uint8_t type, std::string_view url, std::string_view message);
    void                                         ui(uint8_t screen);
    void                                         item_throw_confirm(uint8_t slot);
    void                                         freeze(bool value);
    void                                         holyday_screen(uint8_t screen, uint8_t hair, fb::model::enum_value::DIRECTION direction, const fb::model::point<uint8_t>& position);
    void                                         weapon_damage(uint16_t value);
    uint16_t                                     weapon_damage() const;
    async::task<void>                            on_gear_changed(EQUIPMENT_PARTS parts);
    void                                         detect(bool value);
    bool                                         detect() const;
    [[nodiscard]] async::task<bool>              reward(const std::vector<fb::model::dsl>& reward);
    fb::protocol::internal::Character            to_protocol() const;
    void                                         super_hide(bool enabled);
    void                                         update_last_afk_time();
    fb::model::datetime&                         last_afk_time();
    std::shared_ptr<fb::socket<character>>       socket_ptr() const;
    ping_state_t&                                ping_state();
};

class character::container
{
public:
    using character_ptr_t  = std::shared_ptr<fb::game::character>;
    using character_refs_t = std::vector<fb::actor::ref<character>>;

private:
    using character_function_t       = std::function<void(character_ptr_t&)>;
    using character_predicate_t      = std::function<bool(const character_ptr_t&)>;
    using character_async_function_t = std::function<async::task<void>(character_ptr_t&)>;
    using character_function_t_miss  = std::function<void(std::string_view name)>;

    mutable std::shared_mutex                        _mutex;
    std::unordered_map<uint32_t, character_ptr_t>    _from_uid;
    std::unordered_map<std::string, character_ptr_t> _from_name;
    fb::game::server&                                _server;

public:
    container(fb::game::server& server);
    ~container() = default;

private:
    character_ptr_t  find(uint32_t uid) const;
    character_ptr_t  find(std::string_view name) const;
    character_refs_t snapshot(character_predicate_t predict = nullptr) const;

public:
    size_t                           size() const;
    bool                             insert(character_ptr_t ch);
    void                             remove(character_ptr_t ch);
    bool                             contains(std::string_view name) const;
    bool                             contains(uint32_t uid) const;
    std::optional<uint32_t>          uid(std::string_view name) const;
    std::optional<uint32_t>          world(std::string_view name) const;
    std::vector<uint32_t>            collect_ids(character_predicate_t predict = nullptr) const;
    async::task<void>                foreach(character_function_t fn, character_predicate_t predicate = nullptr);
    async::task<void>                foreach(character_function_t fn, const character_refs_t& characters);
    async::task<void>                foreach_async(character_async_function_t fn, character_predicate_t predict = nullptr) const;
    async::task<void>                foreach_async(character_async_function_t fn, const character_refs_t& characters) const;
    async::task<void>                foreach(const std::vector<std::string>& names, character_function_t fn, character_function_t_miss miss = nullptr);
    async::task<void>                foreach_async(const std::vector<std::string>& names, character_async_function_t fn, character_function_t_miss miss = nullptr) const;
    void                             foreach_enqueue(character_async_function_t&& fn, character_predicate_t predict = nullptr) const;
    void                             foreach_enqueue(character_async_function_t&& fn, const character_refs_t& characters) const;
    void                             foreach_enqueue(const std::vector<std::string>& names, character_async_function_t&& fn, character_function_t_miss miss = nullptr) const;
    async::task<void>                invoke(std::string_view name, character_function_t fn, character_function_t_miss miss = nullptr) const;
    async::task<void>                invoke_async(std::string_view name, character_async_function_t fn, character_function_t_miss miss = nullptr) const;
    void                             broadcast(std::string_view message, MESSAGE_TYPE type, bool respect_roar = false);
    async::task<void>                broadcast(std::string_view message, MESSAGE_TYPE type, BROADCAST_TYPE broadcast_type, bool respect_roar = false);
    void                             update_time(uint8_t hours, uint8_t minutes);
    void                             send(const fb::stream& stream, bool encrypt);
    static void                      assert_whisper(uint32_t error, std::string_view to);
    static std::string               build_ban_message(std::string_view reason, const std::optional<std::string>& expire_date);
    async::task<void>                kick_banned(std::string name, std::string reason, std::optional<std::string> expire_date);
    fb::actor::ref<character>        address(uint32_t uid) const;
    fb::actor::ref<character>        address(std::string_view name) const;
    static fb::actor::ref<character> address(const character_ptr_t& ch);
};

struct character::listener_t : public virtual life::listener_t, public virtual fb::game::dialog::listener_t, public virtual trade::listener_t, public virtual equipment::listener_t
{
public:
    virtual void                            on_message(character& me, std::string_view message, MESSAGE_TYPE type = MESSAGE_TYPE::STATE)                                                                 = 0;
    virtual void                            on_shoot(character& me)                                                                                                                                      = 0;
    virtual void                            on_option_changed(character& me, OPTION option, bool enabled)                                                                                                = 0;
    virtual void                            on_update_option(character& me)                                                                                                                              = 0;
    virtual void                            on_update_map(character& ch, const fb::game::map& map)                                                                                                       = 0;
    virtual void                            on_update_map(character& ch, const fb::game::map& map, const fb::model::point16_t& begin, const fb::model::size8_t& size, uint16_t crc)                      = 0;
    virtual void                            on_update_bgm(character& ch, uint16_t bgm, uint8_t volume)                                                                                                   = 0;
    virtual void                            on_stop_bgm(character& ch, uint16_t bgm_id = 0)                                                                                                              = 0;
    virtual void                            on_update_buff(character& ch, const fb::game::buffs& buffs)                                                                                                  = 0;
    virtual void                            on_update_internal(character& ch)                                                                                                                            = 0;
    virtual void                            on_update_time(character& ch, uint8_t hours, uint8_t minutes)                                                                                                = 0;
    virtual void                            on_browse_character(character& ch, const character& target)                                                                                                  = 0;
    virtual void                            on_item_tooltip(character& ch, const item& item, uint16_t position)                                                                                          = 0;
    virtual async::task<void>               on_show_user_list(character& ch)                                                                                                                             = 0;
    virtual void                            on_show_bulletin(character& ch)                                                                                                                              = 0;
    virtual void                            on_show_bulletin(character& ch, const fb::model::bulletin& section, const std::list<bulletin::article>& articles, BULLETIN_BUTTON_ENABLE flag)               = 0;
    virtual void                            on_show_bulletin(character& ch, const bulletin::article& value, BULLETIN_BUTTON_ENABLE flag)                                                                 = 0;
    virtual void                            on_show_mail_box(character& ch, const std::vector<mail_box::summary>& mails, MAIL_BUTTON_ENABLE flag)                                                        = 0;
    virtual void                            on_show_mail_box(character& ch, const mail_box::mail& mail, MAIL_BUTTON_ENABLE flag)                                                                         = 0;
    virtual void                            on_show_bulletin_form(character& ch, const std::vector<bulletin::field>& fields)                                                                             = 0;
    virtual void                            on_show_bulletin_message(character& ch, std::string_view message, bool success, BULLETIN_MESSAGE_TYPE action)                                                = 0;
    virtual void                            on_show_world_map(character& ch, uint32_t id, uint16_t index)                                                                                                = 0;
    virtual void                            on_timer(character& ch, uint32_t time, TIMER_TYPE type)                                                                                                      = 0;
    virtual void                            on_weather(character& ch, WEATHER_TYPE weather)                                                                                                              = 0;
    virtual void                            on_bright(character& ch, uint8_t value)                                                                                                                      = 0;
    virtual void                            on_update_id(character& ch)                                                                                                                                  = 0;
    virtual void                            on_watch(character& me, const spectate_view& before, const character_status& status, std::string_view name)                                                  = 0;
    virtual void                            on_unwatch(character& me, const spectate_view& before)                                                                                                        = 0;
    virtual void                            on_character_init(character& ch)                                                                                                                             = 0;
    virtual void                            on_update_position(character& ch)                                                                                                                            = 0;
    virtual void                            on_move_confirm(character& ch, const fb::model::point16_t& before, const fb::model::point16_t& viewport, uint8_t walk_queue_slot)                            = 0;
    virtual void                            on_screen_refresh(character& ch)                                                                                                                             = 0;
    virtual void                            on_level_up(character& me)                                                                                                                                   = 0;
    virtual void                            on_update(character& me, UPDATE_STATE_LEVEL level = UPDATE_STATE_LEVEL::EXP_MONEY | UPDATE_STATE_LEVEL::CROWD_CONTROL)                                       = 0;
    [[nodiscard]] virtual async::task<void> on_transfer(character& me, fb::game::map& map, const fb::model::point16_t& position, std::string_view ip, uint16_t port, uint8_t host, const transfer_option& option = {}) = 0;
    virtual void                            on_ping(character& ch, uint32_t token)                                                                                                                       = 0;
    virtual void                            on_save(character& ch)                                                                                                                                       = 0;
    virtual void                            on_bulk_update(character& ch, const std::vector<object*>& objects)                                                                                           = 0;
    virtual void                            on_ad(character& ch, uint32_t width, uint32_t height, std::string_view url, uint8_t time)                                                                    = 0;
    virtual void                            on_web(character& ch, uint8_t type, std::string_view url, std::string_view message)                                                                          = 0;
    virtual void                            on_ui(character& ch, uint8_t screen)                                                                                                                         = 0;
    virtual void                            on_item_throw_confirm(character& ch, uint8_t slot)                                                                                                           = 0;
    virtual void                            on_freeze(character& ch, bool value)                                                                                                                         = 0;
    virtual void                            on_friends_sync(character& ch, uint8_t enabled)                                                                                                              = 0;
    virtual void                            on_holyday_screen(character& ch, uint8_t screen, uint8_t hair, fb::model::enum_value::DIRECTION direction, const fb::model::point<uint8_t>& position)        = 0;
    virtual void                            on_group_portrait(character& ch, std::vector<fb::protocol::game::response::group_portrait_entry> entries)                                                    = 0;
    virtual void                            on_group_portrait_hp(character& ch, std::string name, uint32_t cur_hp)                                                                                       = 0;
    virtual void                            on_collection_list(character& ch)                                                                                                                            = 0;
    virtual void                            on_collection_flag(character& ch, uint8_t group_id, uint8_t slot, bool onoff)                                                                                = 0;
    virtual void                            on_collection_dialog(character& ch, uint8_t group_id)                                                                                                        = 0;
};

} // namespace fb::game

#endif // !__CHARACTER_H__
