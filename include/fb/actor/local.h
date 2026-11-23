#ifndef __ACTOR_LOCAL_H__
#define __ACTOR_LOCAL_H__

#include <fb/actor/cell.h>
#include <fb/thread.h>

#include <cstddef>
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

    template <typename U>
    friend class local;

public:
    local(const cell& owner, std::shared_ptr<T> target) :
        _target(std::move(target))
    {
        if (owner.here() == false)
            throw stale_access();

        this->_thread = fb::thread::current();
        this->_turn   = this->_thread->turn();
    }

    explicit local(std::shared_ptr<T> target) :
        _target(std::move(target)),
        _thread(fb::thread::current()),
        _turn(_thread != nullptr ? _thread->turn() : 0)
    { }

    template <typename U>
    requires std::convertible_to<U*, T*>
    local(const local<U>& other) :
        _target(other._target),
        _thread(other._thread),
        _turn(other._turn)
    { }

public:
    T* operator->() const
    {
        auto thread = fb::thread::current();
        if (thread != this->_thread || (thread != nullptr && thread->turn() != this->_turn))
            throw stale_access();

        return this->_target.get();
    }

    T& operator* () const
    {
        return *this->operator->();
    }

    explicit operator bool () const
    {
        return this->_target != nullptr;
    }

    bool operator== (std::nullptr_t) const
    {
        return this->_target == nullptr;
    }

    [[nodiscard]] std::shared_ptr<T> shared() const
    {
        std::ignore = this->operator->();
        return this->_target;
    }

    template <typename U>
    [[nodiscard]] local<U> cast() const
    {
        auto casted    = local<U>();
        casted._target = std::static_pointer_cast<U>(this->_target);
        casted._thread = this->_thread;
        casted._turn   = this->_turn;
        return casted;
    }

private:
    local() = default;
};

} // namespace fb::actor

#endif // !__ACTOR_LOCAL_H__
