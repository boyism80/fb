#ifndef __ACTOR_SELF_H__
#define __ACTOR_SELF_H__

#include <fb/actor/cell.h>
#include <fb/cancelled.h>

#include <concepts>
#include <memory>
#include <utility>

namespace fb::actor {

template <typename T>
class ref;

template <typename T>
class self
{
private:
    std::shared_ptr<cell> _cell;
    std::shared_ptr<T>    _target;

public:
    self(std::shared_ptr<cell> owner, std::shared_ptr<T> target) :
        _cell(std::move(owner)),
        _target(std::move(target))
    {
        if (this->_cell->here() == false)
            throw stale_access();
    }

public:
    template <typename U>
    requires std::convertible_to<T*, U*>
    operator self<U> () const
    {
        return self<U>(this->_cell, this->_target);
    }

    T* operator->() const
    {
        if (this->_cell->running() == false)
            throw fb::cancelled{};

        if (this->_cell->here() == false)
            throw stale_access();

        return this->_target.get();
    }

    T& operator* () const
    {
        return *this->operator->();
    }

    [[nodiscard]] ref<T> address() const;
};

} // namespace fb::actor

#endif // !__ACTOR_SELF_H__
