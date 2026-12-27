#ifndef __FB_BOT_BRAIN_BRAIN_H__
#define __FB_BOT_BRAIN_BRAIN_H__

#include <fb/bot/brain/atlas.h>
#include <fb/bot/game_bot.h>
#include <fb/lua.h>
#include <json/json.h>
#include <fb/model/model.h>

#include <async/task.h>
#include <async/task_completion_source.h>
#include <boost/asio/post.hpp>

#include <chrono>
#include <cstdint>
#include <deque>
#include <exception>
#include <functional>
#include <thread>
#include <type_traits>
#include <memory>
#include <mutex>
#include <optional>
#include <random>
#include <string>
#include <string_view>
#include <unordered_map>
#include <unordered_set>
#include <vector>

namespace fb::bot {

class brain : public fb::lua::luable
{
public:
    LUA_PROTOTYPE

    using clock      = std::chrono::steady_clock;
    using time_point = clock::time_point;

    enum class STATE : uint8_t
    {
        DEAD     = 0,
        PREPARE  = 1,
        TRAVEL   = 2,
        HUNT     = 3,
        RETURN   = 4,
        PROGRESS = 5,
    };

    enum class ACTION : uint8_t
    {
        TASK     = 0,
        CONTINUE = 1,
        HOLD     = 2,
    };

    enum class ROLE : uint8_t
    {
        SOLO   = 0,
        LEADER = 1,
        MEMBER = 2,
    };

    struct snapshot
    {
        uint8_t                      level     = 0;
        fb::model::enum_value::CLASS cls       = fb::model::enum_value::CLASS::NONE;
        uint8_t                      promotion = 0;
        bool                         ghost     = false;
        uint16_t                     map       = 0;
        uint8_t                      nation    = 0;
    };

    struct decision
    {
        STATE                     state = STATE::PREPARE;
        std::string               task;
        uint8_t                   step = 0;
        std::string               reason;
        ACTION                    kind = ACTION::TASK;
        std::chrono::milliseconds revisit{0};
        bool                      awaits = false;
    };

    struct pause
    {
        std::string       reason;
        bool              awaits = false;
        clock::time_point since  = clock::now();
    };

    struct transition
    {
        decision   to;
        time_point at;
    };

    struct limit
    {
        std::string task;
        uint8_t     step = 0;
    };

    struct profile
    {
        std::unordered_map<std::string, double>         persona;
        uint32_t                                        seed = 0;
        std::optional<limit>                            halt;
        std::unordered_map<std::string, fb::lua::value> memory;
    };

    struct destination
    {
        std::unordered_set<uint16_t>   maps;
        std::optional<atlas::position> at;
        uint16_t                       range = 0;
        uint16_t                       steps = 0;
        std::chrono::milliseconds      pace  = std::chrono::milliseconds{0};
        std::optional<uint16_t>        leeway;
    };

    struct jump
    {
        atlas::teleport                                  teleport;
        std::string                                      spell;
        std::string                                      item;
        std::unordered_map<atlas::CARDINAL, std::string> inputs;
    };

    struct menace
    {
        double lag  = 0;
        double cost = 0;
    };

    struct detour
    {
        std::unordered_set<uint64_t>         closed;
        std::unordered_set<uint64_t>         avoid;
        std::unordered_set<uint64_t>         fatal;
        std::unordered_set<uint32_t>         perilous;
        std::unordered_set<uint32_t>         threats;
        std::unordered_set<uint32_t>         braved;
        std::unordered_set<uint16_t>         shunned;
        std::unordered_map<uint32_t, double> tolls;
        std::unordered_map<uint32_t, menace> menaces;
        uint32_t                             wound = 0;
        std::unordered_map<std::string, int> wards;
        std::optional<atlas::position>       sight;
        std::vector<jump>                    jumps;
        std::optional<size_t>                leap;
        atlas::CARDINAL                      side = atlas::CARDINAL::EAST;
    };

    struct direction
    {
        std::string                  id;
        uint16_t                     map  = 0;
        uint32_t                     done = 1;
        uint64_t                     made = 0;
        std::vector<std::string>     members;
        std::vector<atlas::position> steps;
    };

    struct presence
    {
        uint16_t                       map = 0;
        atlas::position                at;
        std::optional<atlas::position> going;
    };

    struct listing
    {
        uint16_t                map = 0;
        uint32_t                oid = 0;
        fb::lua::value          profile;
        std::optional<uint32_t> source;
    };

    struct seeker
    {
        std::string                                  name;
        std::string                                  cls;
        uint8_t                                      promotion = 0;
        uint32_t                                     level     = 0;
        uint32_t                                     max_hp    = 0;
        uint32_t                                     max_mp    = 0;
        int32_t                                      defense   = 0;
        int32_t                                      hit       = 0;
        int32_t                                      dam       = 0;
        int32_t                                      wit       = 0;
        double                                       sip       = 0;
        bool                                         passes    = false;
        uint16_t                                     map       = 0;
        uint16_t                                     x         = 0;
        uint16_t                                     y         = 0;
        bool                                         armed     = false;
        std::string                                  weapon;
        std::vector<std::pair<std::string, uint8_t>> spells;
        std::vector<std::string>                     buffs;

        bool operator== (const seeker&) const = default;
    };

    struct advert
    {
        std::vector<seeker>      members;
        std::vector<std::string> names;
        std::string              ground;
        uint32_t                 open = 0;
        std::vector<std::string> barred;
        uint64_t                 since = 0;
        std::optional<uint32_t>  source;

        bool same(const advert& other) const;
    };

    struct pact
    {
        std::string                           name;
        bool                                  held = false;
        std::chrono::steady_clock::time_point since;
    };

    struct answer
    {
        uint16_t    index = 0;
        std::string name;
    };

    struct event
    {
        std::string     type;
        uint16_t        map = 0;
        atlas::position at;
        std::string     detail;
        uint32_t        oid = 0;
        atlas::position goal;
        uint32_t        count = 0;
        uint16_t        dest  = 0;
    };

    struct pace
    {
        uint32_t                  count = 0;
        std::chrono::milliseconds total{0};
    };

    using death = game_bot::death_record;

    struct record
    {
        uint32_t                  failures = 0;
        std::string               reason;
        time_point                at;
        std::chrono::milliseconds duration{0};
        uint16_t                  map   = 0;
        uint8_t                   level = 0;
    };

    struct outcome
    {
        bool        succeeded = false;
        std::string reason;
    };

    struct concern
    {
        std::unordered_set<std::string>          attacks;
        std::unordered_map<std::string, uint8_t> crew;
        uint32_t                                 hp = 0;
    };

    struct mind
    {
        profile                                         traits;
        decision                                        current;
        ROLE                                            role = ROLE::SOLO;
        time_point                                      since;
        std::vector<transition>                         history;
        uint64_t                                        transitions = 0;
        uint64_t                                        session     = 0;
        std::unordered_map<std::string, fb::lua::value> memory;
        std::deque<death>                               died;
        uint32_t                                        falls = 0;
        std::unordered_map<std::string, pace>           paces;
        uint32_t                                        failures = 0;
        std::string                                     jumped;
        std::mt19937                                    random;
        std::string                                     performing;
        std::vector<std::pair<std::string, uint32_t>>   missed;
        bool                                            interrupted = false;
        bool                                            alarming    = false;
        uint16_t                                        entered     = 0xFFFF;
        struct concern                                  concern;
        std::unordered_set<uint32_t>                    noticed;
        std::unordered_map<std::string, record>         records;
        std::vector<std::string>                        activities;
        clock::time_point                               acted = clock::now();
        std::optional<pause>                            paused;
        std::optional<clock::time_point>                casted;
        std::optional<clock::time_point>                swung;
        uint32_t                                        closed = 0;
    };

private:
    std::unordered_map<fb::thread*, std::unique_ptr<fb::lua::root>>                     _scripts;
    mutable std::mutex                                                                  _mutex;
    std::unordered_map<uint32_t, mind>                                                  _minds;
    std::unordered_map<std::string, mind>                                               _archive;
    uint64_t                                                                            _sessions = 0;
    const bool                                                                          _recording;
    std::unordered_map<uint64_t, std::shared_ptr<async::task_completion_source<bool>>>  _loops;
    inline static std::mutex                                                            _ledger_mutex;
    static void                                                                         parley(Json::Value message);
    static void                                                                         bargain(const Json::Value& message, std::vector<Json::Value>& replies, std::vector<std::string>& alerted);
    static bool                                                                         local(const std::string& name);
    static void                                                                         alert(const std::vector<std::string>& names);
    inline static std::unordered_map<std::string, std::pair<uint16_t, double>>          _occupancy;
    inline static std::unordered_map<uint16_t, std::unordered_map<std::string, double>> _occupants;
    inline static std::unordered_map<uint32_t, std::unordered_map<uint16_t, double>>    _foreign_occupants;
    inline static std::unordered_map<std::string, listing>                              _roster;
    inline static std::unordered_map<std::string, std::vector<std::weak_ptr<game_bot>>> _listeners;
    static void                                                                         tell(const std::shared_ptr<game_bot>& listener, const std::string& name, std::optional<uint16_t> map, std::shared_ptr<const fb::lua::value> profile);
    inline static std::unordered_map<std::string, direction>                            _directions;
    inline static std::unordered_map<std::string, presence>                             _presences;
    inline static std::unordered_map<std::string, advert>                               _adverts;
    inline static std::unordered_map<std::string, pact>                                 _pacts;
    inline static std::unordered_map<std::string, std::vector<std::string>>             _reserved;
    inline static uint64_t                                                              _alerts = 0;
    inline static std::function<void(const Json::Value&)>                               _publish;

public:
    explicit brain(bool recording = true);

    void                                                 attach(game_bot& bot, const profile& profile);
    void                                                 detach(game_bot& bot);
    void                                                 transfer(game_bot& from, game_bot& to);
    async::task<void>                                    stop(game_bot& bot);
    bool                                                 active(uint32_t bot) const;
    void                                                 release();
    async::task<event>                                   walk(std::shared_ptr<game_bot> bot, const destination& destination, const detour& detour);
    async::task<event>                                   leap(std::shared_ptr<game_bot> bot, const detour& detour);
    async::task<bool>                                    synced(std::shared_ptr<game_bot> bot);
    async::task<bool>                                    unlatch(std::shared_ptr<game_bot> bot, fb::model::enum_value::DIRECTION direction);
    async::task<event>                                   talk(std::shared_ptr<game_bot> bot, std::shared_ptr<fb::protocol::header> opening, std::vector<answer> answers);
    void                                                 act(uint32_t bot, std::string_view activity);
    void                                                 idle(uint32_t bot, const std::string& reason, bool awaits);
    void                                                 casting(uint32_t bot);
    void                                                 swinging(uint32_t bot);
    void                                                 close(game_bot& bot);
    bool                                                 talking(const game_bot& bot) const;
    void                                                 die(const game_bot& bot);
    void                                                 bury(game_bot& bot, const std::string& task);
    void                                                 tally(uint32_t bot, bool succeeded);
    void                                                 notice(game_bot& bot, std::string_view kind, uint32_t oid);
    void                                                 watch(uint32_t bot, const concern& value);
    void                                                 jumping(uint32_t bot, const std::string& means);
    static void                                          occupy(const std::string& name, uint16_t map, double rate);
    static void                                          vacate(const std::string& name);
    static std::unordered_map<uint16_t, double>          demands(const std::unordered_set<std::string>& except);
    static std::unordered_map<uint16_t, double>          occupied();
    static void                                          occupied_elsewhere(uint32_t source, std::unordered_map<uint16_t, double> maps);
    static void                                          post(const std::string& name, uint16_t map, uint32_t oid, fb::lua::value profile, std::optional<uint32_t> source = std::nullopt);
    static void                                          unlist(const std::string& name, std::optional<uint32_t> source);
    static void                                          listen(const std::string& name, const std::shared_ptr<game_bot>& listener);
    static void                                          deafen(const game_bot& listener);
    static std::optional<uint32_t>                       posted_oid(const std::string& name);
    static std::vector<std::pair<std::string, listing>>  roster(const std::string& except);
    static std::vector<std::pair<std::string, listing>>  roster(const std::vector<std::string>& names);
    static void                                          direct(const std::string& name, std::optional<direction> moves, bool told = false);
    static std::optional<direction>                      directed(const std::string& name);
    static void                                          present(const std::string& name, std::optional<presence> at, bool told = false);
    static std::vector<std::pair<std::string, presence>> presences(const std::string& except);
    static void                                          seek(const std::string& name, const std::vector<std::string>& crew, std::optional<advert> posted, std::optional<uint32_t> source = std::nullopt);
    static std::vector<std::pair<std::string, advert>>   seekers();
    static bool                                          join(const std::string& name, const std::string& leader, const std::vector<std::string>& seen);
    static void                                          settle(const std::string& name);
    static void                                          forsake(const std::string& name);
    static std::optional<pact>                           bound(const std::string& name);
    static std::vector<std::string>                      reserved(const std::string& name);
    static void                                          publish(std::function<void(const Json::Value&)> send);
    static void                                          hear(const Json::Value& message);
    void                                                 measure(uint32_t bot, const std::string& action, std::chrono::milliseconds elapsed);
    void                                                 remember(uint32_t bot, const std::string& key, const std::optional<fb::lua::value>& value);
    std::optional<fb::lua::value>                        recall(uint32_t bot, const std::string& key) const;
    static snapshot                                      observe(const game_bot& bot);
    static const char*                                   name(STATE value);
    static const char*                                   name(ROLE value);
    static const char*                                   name(ACTION value);
    static void                                          bind(lua_State* L);
    static double                                        seconds(time_point value);
    static std::string                                   module(std::string_view task);
    static std::optional<STATE>                          parse(std::string_view value);
    static std::optional<game_bot::sight::entry>         npc(const game_bot& bot, std::string_view name);
    static std::chrono::duration<double>                 lifetime();
    static std::deque<death>::const_iterator             due(const std::deque<death>& died);

    template <typename Fn>
    auto read(uint32_t bot, Fn&& fn) const -> std::optional<std::invoke_result_t<Fn, const mind&>>
    {
        auto lock  = std::lock_guard(this->_mutex);
        auto found = this->_minds.find(bot);
        if (found == this->_minds.end())
            return std::nullopt;

        return fn(found->second);
    }

private:
    void                                 start(const std::shared_ptr<game_bot>& bot, uint64_t session);
    async::task<void>                    run(std::shared_ptr<game_bot> bot, uint64_t session);
    async::task<void>                    enter(std::shared_ptr<game_bot> bot);
    async::task<std::optional<decision>> think(std::shared_ptr<game_bot> bot);
    async::task<outcome>                 perform(std::shared_ptr<game_bot> bot, const decision& decision);
    void                                 settle(const game_bot& bot, const std::string& task, const outcome& result, std::chrono::milliseconds elapsed);
    async::task<void>                    alarm(std::shared_ptr<game_bot> bot, std::string task, std::string kind);
    fb::lua::root&                       scripts(game_bot& bot);
    static void                          prepare(fb::lua::root& lua);
    bool                                 update(uint32_t bot, uint64_t session, const std::optional<decision>& next);
    bool                                 halted(uint32_t bot, const decision& decision) const;
    static void                          evict(const std::string& name);
};

} // namespace fb::bot

#endif
