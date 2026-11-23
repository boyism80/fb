#ifndef FB_GAME_MATCH_H
#define FB_GAME_MATCH_H

#include <async/task.h>
#include <fb/actor/ref.h>
#include <fb/lua.h>
#include <fb/timer.h>

#include <chrono>
#include <cstdint>
#include <memory>
#include <mutex>
#include <optional>
#include <string>
#include <string_view>
#include <unordered_map>
#include <vector>

namespace fb::game {

class server;
class character;
class map;
class object;

enum class MATCH_STATE : uint8_t
{
    waiting = 0,
    playing = 1,
    ending  = 2,
    closed  = 3,
};

class match : public fb::lua::luable
{
public:
    LUA_PROTOTYPE

    // Must match Http.Util.SnowflakeId.HostShift; bits above it carry the cross host chosen by matchmaking.
    static constexpr uint32_t ID_HOST_SHIFT = 14;

    // Upper bound for the waiting state; a script can replace it with match:wait.
    static constexpr uint32_t DEFAULT_WAIT_SECONDS = 60;

    static constexpr uint32_t CLOSED_RETENTION_SECONDS = 3600;

public:
    class team;
    class container;

private:
    server&                                              _server;
    const uint64_t                                       _id;
    const uint32_t                                       _type;
    const uint32_t                                       _slot;
    const uint32_t                                       _expected;
    const uint32_t                                       _team_count;
    MATCH_STATE                                          _state = MATCH_STATE::waiting;
    mutable std::mutex                                   _mutex;
    std::vector<fb::actor::ref<character>>               _members;
    std::unordered_map<uint32_t, std::shared_ptr<team>>  _teams;
    std::shared_ptr<fb::timer>                           _timer;
    std::optional<std::chrono::steady_clock::time_point> _ends_at;

public:
    match(server& server, uint64_t id, uint32_t type, uint32_t slot, uint32_t expected, uint32_t team_count);
    match(const match&) = delete;
    match(match&&)      = delete;
    ~match()            = default;

public:
    uint64_t                               id() const;
    uint32_t                               type() const;
    uint32_t                               slot() const;
    uint32_t                               expected() const;
    MATCH_STATE                            state() const;
    uint32_t                               member_count();
    uint32_t                               remaining();
    std::vector<fb::actor::ref<character>> members();
    std::vector<std::shared_ptr<team>>     teams();
    std::shared_ptr<team>                  find(const character& ch);
    std::shared_ptr<fb::game::map>         map(uint32_t model_id);

    async::task<void> join(character& ch, uint32_t team = 0);
    void              leave(character& ch);
    void              wait(uint32_t seconds);
    void              duration(uint32_t seconds, uint32_t grace_seconds = 0);
    void              finish(uint32_t grace_seconds);
    void              on_death(character& ch, std::shared_ptr<object> killer);
    async::task<void> close();

private:
    // clang-format off
    void                                    cancel_timer();
    void                                    enqueue_play();
    void                                    enqueue_close();
    void                                    on_leave();
    async::task<void>                       invoke(std::string_view func, character& ch, std::shared_ptr<object> extra = nullptr, bool wait = true);
    std::vector<fb::actor::ref<character>>  snapshot();
    uint32_t                                live_count_locked();
    async::task<void>                       play();
    // clang-format on
};

class match::team : public fb::lua::luable
{
public:
    LUA_PROTOTYPE

private:
    std::weak_ptr<match>                   _match;
    const uint32_t                         _id;
    fb::actor::ref<character>              _leader;
    std::vector<fb::actor::ref<character>> _members;

public:
    team(std::weak_ptr<match> match, uint32_t id);
    team(const team&) = delete;
    team(team&&)      = delete;
    ~team()           = default;

public:
    uint32_t                               id() const;
    fb::actor::ref<character>              leader() const;
    std::vector<fb::actor::ref<character>> members();
    bool                                   contains(const character& ch) const;
    void                                   enter(character& ch);
    void                                   leave(character& ch);
    void                                   pick_leader();
};

class match::container
{
private:
    server&                                                             _server;
    std::mutex                                                          _mutex;
    std::unordered_map<uint64_t, std::shared_ptr<match>>                _sessions;
    std::unordered_map<uint64_t, std::chrono::steady_clock::time_point> _closed;
    uint32_t                                                            _next_slot = 1;

public:
    explicit container(server& server);

public:
    // clang-format off
    async::task<void> join(character& ch, uint64_t match_id, uint32_t match_type, uint32_t team, uint32_t expected, uint32_t team_count);
    void              leave(character& ch);
    void              remove(uint64_t match_id);
    // clang-format on
};

} // namespace fb::game

#endif
