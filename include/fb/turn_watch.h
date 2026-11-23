#ifndef __TURN_WATCH_H__
#define __TURN_WATCH_H__

#include <cstdint>

namespace fb {

class thread;

class turn_watch
{
private:
    const fb::thread* _thread = nullptr;
    uint64_t          _turn   = 0;

public:
    turn_watch();
    turn_watch(turn_watch&& other) noexcept;
    turn_watch(const turn_watch&)             = delete;
    turn_watch& operator= (const turn_watch&) = delete;
    turn_watch& operator= (turn_watch&&)      = delete;
    ~turn_watch();
};

} // namespace fb

#endif // !__TURN_WATCH_H__
