#ifndef __ACTOR_CELL_H__
#define __ACTOR_CELL_H__

#include <async/task.h>
#include <async/task_completion_source.h>

#include <atomic>
#include <coroutine>
#include <cstdint>
#include <memory>
#include <mutex>
#include <stdexcept>
#include <vector>

namespace fb {

class thread;

} // namespace fb

namespace fb::actor {

enum class status : uint8_t
{
    RUNNING,
    STOPPING,
    STOPPED
};

class stale_access : public std::logic_error
{
public:
    stale_access();
};

class cell : public std::enable_shared_from_this<cell>
{
private:
    using waiter = std::shared_ptr<async::task_completion_source<void>>;

    std::shared_ptr<void>    _object;
    std::atomic<fb::thread*> _executor;
    std::atomic<fb::thread*> _moving = nullptr;
    std::atomic<status>      _status = status::RUNNING;
    std::mutex               _waiting_mutex;
    std::vector<waiter>      _waiting;

public:
    cell(std::shared_ptr<void> object, fb::thread& executor);
    cell(const cell&)             = delete;
    cell& operator= (const cell&) = delete;

    bool              here() const;
    bool              arrived() const;
    bool              running() const;
    bool              stopping() const;
    bool              finished() const;
    fb::thread*       executor() const;
    bool              resume(std::coroutine_handle<> handle);
    void              depart(fb::thread& destination);
    void              land();
    void              stay();
    bool              stop();
    void              finish();
    async::task<void> stopped();
};

} // namespace fb::actor

#endif // !__ACTOR_CELL_H__
