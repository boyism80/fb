#ifndef __ACTOR_LOCAL_H__
#define __ACTOR_LOCAL_H__

#include <fb/actor/cell.h>
#include <fb/thread.h>

#include <cstdint>
#include <memory>
#include <utility>

namespace fb::actor {

template <typename T>
class local
{
private:
    std::shared_ptr<T> _target;
    fb::thread*        _thread = nullptr;
    uint64_t           _turn   = 0;

public:
    local(const cell& owner, std::shared_ptr<T> target) :
        _target(std::move(target))
    {
        if (owner.here() == false)
            throw stale_access();

        this->_thread = fb::thread::current();
        this->_turn   = this->_thread->turn();
    }

public:
    T* operator->() const
    {
        auto thread = fb::thread::current();
        if (thread == nullptr || thread != this->_thread || thread->turn() != this->_turn)
            throw stale_access();

        return this->_target.get();
    }

    T& operator* () const
    {
        return *this->operator->();
    }
};

} // namespace fb::actor

#endif // !__ACTOR_LOCAL_H__
