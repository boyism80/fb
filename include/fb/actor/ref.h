#ifndef __ACTOR_REF_H__
#define __ACTOR_REF_H__

#include <async/awaitable_then.h>
#include <async/propagation.h>
#include <async/task.h>
#include <fb/actor/cell.h>
#include <fb/actor/local.h>
#include <fb/actor/self.h>
#include <fb/cancelled.h>
#include <fb/execution_context.h>
#include <fb/logger.h>
#include <fb/thread.h>

#include <concepts>
#include <cstddef>
#include <cstdint>
#include <exception>
#include <functional>
#include <memory>
#include <optional>
#include <stdexcept>
#include <type_traits>
#include <utility>
#include <variant>

namespace fb::actor {

class registry;

template <typename R>
struct awaited
{
    using type                  = R;
    static constexpr bool value = false;
};

template <typename X>
struct awaited<async::task<X>>
{
    using type                  = X;
    static constexpr bool value = true;
};

template <typename T>
class ref
{
    friend class registry;

private:
    static constexpr size_t MAX_HOPS = 8;

    enum class arrival : uint8_t
    {
        DONE,
        GONE,
        MOVED
    };

    template <typename X>
    struct reply
    {
        arrival                                                                 state = arrival::GONE;
        std::optional<std::conditional_t<std::is_void_v<X>, std::monostate, X>> value;
    };

    template <typename F>
    using result_of = typename awaited<std::invoke_result_t<F&, T&>>::type;

    template <typename F>
    using answer_of = std::conditional_t<std::is_void_v<result_of<F>>, bool, std::optional<result_of<F>>>;

public:
    using locator = std::function<fb::thread*()>;

private:
    std::weak_ptr<cell> _owner;
    std::weak_ptr<T>    _target;
    locator             _locate;

public:
    ref() = default;

    ref(std::weak_ptr<cell> owner, std::weak_ptr<T> target, locator locate = {}) :
        _owner(std::move(owner)),
        _target(std::move(target)),
        _locate(std::move(locate))
    { }

public:
    template <typename U>
    requires std::convertible_to<T*, U*>
    operator ref<U> () const
    {
        return ref<U>(this->_owner, this->_target, this->_locate);
    }

    bool operator== (const ref& other) const
    {
        return this->_target.owner_before(other._target) == false && other._target.owner_before(this->_target) == false;
    }

    bool operator== (const T& object) const
    {
        return this->_target.lock().get() == std::addressof(object);
    }

    [[nodiscard]] bool expired() const
    {
        return this->_target.expired();
    }

    [[nodiscard]] fb::thread* executor() const
    {
        if (this->_locate)
            return this->_locate();

        auto owner = this->_owner.lock();
        if (owner == nullptr)
            return nullptr;

        return owner->executor();
    }

    [[nodiscard]] std::shared_ptr<T> here() const
    {
        if (this->_locate)
        {
            if (this->_locate() != fb::thread::current())
                return nullptr;
        }
        else
        {
            auto owner = this->_owner.lock();
            if (owner == nullptr || owner->here() == false)
                return nullptr;
        }

        return this->_target.lock();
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

    template <typename F>
    [[nodiscard]] async::task<answer_of<F>> call(F fn) const
    {
        auto frame = execution_context::active();
        if (frame == nullptr || frame->homed() == false)
            throw std::logic_error("a flow that is not at its home cannot call an actor");

        execution_context::checkpoint();
        auto answer = co_await this->send(std::move(frame), std::move(fn));
        execution_context::checkpoint();
        co_return answer;
    }

    template <typename F>
    [[nodiscard]] async::task<answer_of<F>> enter(F fn) const
    {
        auto frame = execution_context::active();
        if (frame == nullptr)
            frame = execution_context::create();

        co_return co_await this->send(std::move(frame), std::move(fn));
    }

    template <typename F>
    void post(F fn) const
    {
        execution_context::checkpoint();
        auto frame = execution_context::active();
        if (frame == nullptr)
            frame = execution_context::create();

        auto guard = async::propagation::scoped_guard{async::propagation::token{}};
        async::awaitable_then(this->send(std::move(frame), std::move(fn)),
                              [](async::awaitable_result<answer_of<F>> result) {
                                  try
                                  {
                                      std::ignore = result();
                                  }
                                  catch (const fb::cancelled&)
                                  { }
                                  catch (const std::exception& e)
                                  {
                                      fb::logger::fatal("actor post failed: {}", e.what());
                                  }
                                  catch (...)
                                  {
                                      fb::logger::fatal("actor post failed: unknown exception");
                                  }
                              });
    }

private:
    template <typename F>
    async::task<answer_of<F>> send(std::shared_ptr<execution_context> frame, F fn) const
    {
        auto arrived = reply<result_of<F>>{};
        if (this->_locate)
        {
            arrived = co_await ref::follow(this->_locate, this->_target, frame->fork(nullptr), std::move(fn));
        }
        else
        {
            auto owner = this->_owner.lock();
            if (owner == nullptr)
                co_return answer_of<F>{};

            auto child = frame->fork(owner);
            arrived    = co_await ref::reach(std::move(owner), this->_target, std::move(child), std::move(fn));
        }

        if constexpr (std::is_void_v<result_of<F>>)
            co_return arrived.state == arrival::DONE;
        else
            co_return std::move(arrived.value);
    }

    template <typename F>
    static async::task<reply<result_of<F>>> run(std::shared_ptr<T> target, F& fn)
    {
        if constexpr (std::is_void_v<result_of<F>>)
        {
            if constexpr (awaited<std::invoke_result_t<F&, T&>>::value)
                co_await fn(*target);
            else
                fn(*target);

            co_return reply<result_of<F>>{arrival::DONE, std::monostate{}};
        }
        else
        {
            if constexpr (awaited<std::invoke_result_t<F&, T&>>::value)
                co_return reply<result_of<F>>{arrival::DONE, co_await fn(*target)};
            else
                co_return reply<result_of<F>>{arrival::DONE, fn(*target)};
        }
    }

    template <typename F>
    static async::task<reply<result_of<F>>> land(const locator& locate, std::weak_ptr<T> weak, F& fn)
    {
        if (locate() != fb::thread::current())
            co_return reply<result_of<F>>{arrival::MOVED, std::nullopt};

        auto target = weak.lock();
        if (target == nullptr)
            co_return reply<result_of<F>>{arrival::GONE, std::nullopt};

        co_return co_await ref::run(std::move(target), fn);
    }

    template <typename F>
    static async::task<reply<result_of<F>>>
    follow(locator locate, std::weak_ptr<T> weak, std::shared_ptr<execution_context> child, F fn)
    {
        for (auto hop = size_t{0}; hop < MAX_HOPS; ++hop)
        {
            auto executor = locate();
            if (executor == nullptr)
                co_return reply<result_of<F>>{};

            child->home(executor);
            auto arrived = reply<result_of<F>>{};
            if (executor == fb::thread::current())
            {
                auto started = std::optional<async::task<reply<result_of<F>>>>{};
                {
                    auto guard = async::propagation::scoped_guard{execution_context::token(child)};
                    started.emplace(ref::land(locate, weak, fn));
                }

                arrived = co_await std::move(started.value());
            }
            else
            {
                arrived = co_await executor->template dispatch<reply<result_of<F>>>(
                    [&](fb::thread&) {
                        return ref::land(locate, weak, fn);
                    },
                    execution_context::token(child));
            }

            if (arrived.state != arrival::MOVED)
                co_return arrived;
        }

        co_return reply<result_of<F>>{};
    }

    template <typename F>
    static async::task<reply<result_of<F>>> arrive(std::shared_ptr<cell> owner, std::weak_ptr<T> weak, F& fn)
    {
        if (execution_context::admitted(*owner) == false)
            co_return reply<result_of<F>>{arrival::GONE, std::nullopt};

        if (owner->arrived() == false)
            co_return reply<result_of<F>>{arrival::MOVED, std::nullopt};

        auto target = weak.lock();
        if (target == nullptr)
            co_return reply<result_of<F>>{arrival::GONE, std::nullopt};

        try
        {
            co_return co_await ref::run(std::move(target), fn);
        }
        catch (const fb::cancelled&)
        {
            if (owner->running())
                throw;
        }

        co_return reply<result_of<F>>{arrival::GONE, std::nullopt};
    }

    template <typename F>
    static async::task<reply<result_of<F>>>
    reach(std::shared_ptr<cell> owner, std::weak_ptr<T> weak, std::shared_ptr<execution_context> child, F fn)
    {
        for (auto hop = size_t{0}; hop < MAX_HOPS; ++hop)
        {
            auto arrived = reply<result_of<F>>{};
            if (owner->here())
            {
                auto started = std::optional<async::task<reply<result_of<F>>>>{};
                {
                    auto guard = async::propagation::scoped_guard{execution_context::token(child)};
                    started.emplace(ref::arrive(owner, weak, fn));
                }

                arrived = co_await std::move(started.value());
            }
            else
            {
                arrived = co_await owner->executor()->template dispatch<reply<result_of<F>>>(
                    [&](fb::thread&) {
                        return ref::arrive(owner, weak, fn);
                    },
                    execution_context::token(child));
            }

            if (arrived.state != arrival::MOVED)
                co_return arrived;
        }

        co_return reply<result_of<F>>{};
    }
};

template <typename T>
ref<T> self<T>::address() const
{
    return ref<T>(this->_cell, this->_target);
}

} // namespace fb::actor

#endif // !__ACTOR_REF_H__
