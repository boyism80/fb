#ifndef __ACTOR_CELL_H__
#define __ACTOR_CELL_H__

#include <atomic>
#include <cstdint>
#include <memory>
#include <stdexcept>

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

class cell
{
private:
    std::shared_ptr<void>    _object;
    std::atomic<fb::thread*> _executor;
    std::atomic<fb::thread*> _moving = nullptr;
    std::atomic<status>      _status = status::RUNNING;

public:
    cell(std::shared_ptr<void> object, fb::thread& executor);
    cell(const cell&)             = delete;
    cell& operator= (const cell&) = delete;

public:
    bool        here() const;
    fb::thread* executor() const;
};

} // namespace fb::actor

#endif // !__ACTOR_CELL_H__
