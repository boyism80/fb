#ifndef __ACTOR_REF_H__
#define __ACTOR_REF_H__

#include <fb/actor/cell.h>
#include <fb/actor/local.h>
#include <fb/actor/self.h>
#include <fb/execution_context.h>

#include <concepts>
#include <memory>
#include <optional>
#include <utility>

namespace fb::actor {

template <typename T>
class ref
{
private:
    std::weak_ptr<cell> _owner;
    std::weak_ptr<T>    _target;

public:
    ref() = default;

    ref(std::weak_ptr<cell> owner, std::weak_ptr<T> target) :
        _owner(std::move(owner)),
        _target(std::move(target))
    { }

public:
    template <typename U>
    requires std::convertible_to<T*, U*>
    operator ref<U> () const
    {
        return ref<U>(this->_owner, this->_target);
    }

    bool operator== (const ref& other) const
    {
        return this->_target.owner_before(other._target) == false && other._target.owner_before(this->_target) == false;
    }

    bool operator== (const T& object) const
    {
        return this->_target.lock().get() == std::addressof(object);
    }

    [[nodiscard]] std::optional<fb::actor::local<T>> local() const
    {
        auto owner = this->_owner.lock();
        if (owner == nullptr || owner->here() == false)
            return std::nullopt;

        auto target = this->_target.lock();
        if (target == nullptr)
            return std::nullopt;

        return fb::actor::local<T>(*owner, std::move(target));
    }

    [[nodiscard]] std::optional<fb::actor::self<T>> self() const
    {
        auto owner = this->_owner.lock();
        if (owner == nullptr || owner->here() == false)
            return std::nullopt;

        auto frame = execution_context::active();
        if (frame == nullptr || frame->actor() != owner)
            return std::nullopt;

        auto target = this->_target.lock();
        if (target == nullptr)
            return std::nullopt;

        return fb::actor::self<T>(std::move(owner), std::move(target));
    }
};

template <typename T>
ref<T> self<T>::address() const
{
    return ref<T>(this->_cell, this->_target);
}

} // namespace fb::actor

#endif // !__ACTOR_REF_H__
