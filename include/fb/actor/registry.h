#ifndef __ACTOR_REGISTRY_H__
#define __ACTOR_REGISTRY_H__

#include <async/propagation.h>
#include <async/task.h>
#include <fb/actor/cell.h>
#include <fb/actor/ref.h>
#include <fb/execution_context.h>
#include <fb/thread.h>

#include <concepts>
#include <coroutine>
#include <cstddef>
#include <exception>
#include <memory>
#include <optional>
#include <shared_mutex>
#include <stdexcept>
#include <type_traits>
#include <unordered_map>
#include <utility>
#include <vector>

namespace fb::actor {

template <typename T>
concept thread_owned = requires(const T& object) {
    { object.thread() } -> std::convertible_to<fb::thread*>;
};

class registry
{
public:
    class migration
    {
    private:
        registry*             _registry = nullptr;
        std::shared_ptr<cell> _cell;
        const void*           _key         = nullptr;
        fb::thread*           _destination = nullptr;
        bool                  _moved       = false;

    public:
        migration() = default;
        migration(registry& owner, std::shared_ptr<cell> moving, const void* key, fb::thread& destination);

    public:
        bool await_ready() const;
        bool await_suspend(std::coroutine_handle<> handle);
        void await_resume();
    };

private:
    static constexpr size_t MAX_HOPS = 8;

    using table = std::unordered_map<const void*, std::shared_ptr<cell>>;

    struct entry
    {
        std::weak_ptr<void>   object;
        std::shared_ptr<cell> owner;
    };

private:
    std::unordered_map<const fb::thread*, table> _tables;
    mutable std::shared_mutex                    _index_mutex;
    std::unordered_map<const void*, entry>       _index;

public:
    explicit registry(const std::vector<fb::thread*>& executors);
    registry(const registry&)             = delete;
    registry& operator= (const registry&) = delete;

public:
    template <typename T>
    [[nodiscard]] ref<T> spawn(const std::shared_ptr<T>& object, fb::thread& executor)
    {
        return ref<T>(this->add(registry::key(object.get()), object, executor), object);
    }

    template <typename T>
    [[nodiscard]] std::optional<ref<T>> ref_of(const std::shared_ptr<T>& object) const
    {
        auto found = this->find(registry::key(object.get()));
        if (found == nullptr)
            return std::nullopt;

        return ref<T>(found, object);
    }

    template <typename T>
    [[nodiscard]] ref<T> address(const std::shared_ptr<T>& object) const
    {
        if (object == nullptr)
            return ref<T>{};

        auto owner = this->indexed(registry::key(object.get()), object);
        if (owner != nullptr)
        {
            return ref<T>(owner, object);
        }
        else if constexpr (thread_owned<T>)
        {
            return ref<T>({}, object, [weak = std::weak_ptr<T>(object)]() -> fb::thread* {
                auto locked = weak.lock();
                if (locked == nullptr)
                    return nullptr;

                return locked->thread();
            });
        }
        else
        {
            return ref<T>{};
        }
    }

    template <typename T>
    [[nodiscard]] migration migrate(const std::shared_ptr<T>& object, fb::thread& destination)
    {
        return this->move(registry::key(object.get()), destination);
    }

    template <typename T, typename F>
    [[nodiscard]] async::task<bool> stop(ref<T> target, F teardown)
    {
        auto frame = execution_context::active();
        if (frame == nullptr || frame->homed() == false)
            throw std::logic_error("a flow that is not at its home cannot stop an actor");

        execution_context::checkpoint();
        auto owner = target._owner.lock();
        if (owner == nullptr)
            co_return false;

        auto ran   = false;
        auto child = frame->teardown(owner);
        for (auto hop = size_t{0}; hop < MAX_HOPS; ++hop)
        {
            auto reached = std::optional<bool>{};
            if (owner->arrived())
            {
                auto started = std::optional<async::task<std::optional<bool>>>{};
                {
                    auto guard = async::propagation::scoped_guard{execution_context::token(child)};
                    started.emplace(this->halt(owner, target._target, teardown));
                }

                reached = co_await std::move(started.value());
            }
            else
            {
                reached = co_await owner->executor()->template dispatch<std::optional<bool>>(
                    [&](fb::thread&) {
                        return this->halt(owner, target._target, teardown);
                    },
                    execution_context::token(child));
            }

            if (reached.has_value())
            {
                ran = reached.value();
                break;
            }
        }

        execution_context::checkpoint();
        co_return ran;
    }

private:
    template <typename T>
    static const void* key(const T* object)
    {
        if constexpr (std::is_polymorphic_v<T>)
            return dynamic_cast<const void*>(object);
        else
            return object;
    }

    template <typename T, typename F>
    async::task<std::optional<bool>> halt(std::shared_ptr<cell> owner, std::weak_ptr<T> weak, F& teardown)
    {
        if (owner->arrived() == false)
            co_return std::nullopt;

        if (owner->stop() == false)
        {
            co_await owner->stopped();
            co_return false;
        }

        auto failure = std::exception_ptr{};
        auto object  = weak.lock();
        if (object != nullptr)
        {
            try
            {
                if constexpr (awaited<std::invoke_result_t<F&, T&>>::value)
                    co_await teardown(*object);
                else
                    teardown(*object);
            }
            catch (...)
            {
                failure = std::current_exception();
            }

            this->erase(registry::key(object.get()));
        }

        owner->finish();
        if (failure != nullptr)
            std::rethrow_exception(failure);

        co_return true;
    }

    std::shared_ptr<cell> add(const void* key, std::shared_ptr<void> object, fb::thread& executor);
    std::shared_ptr<cell> find(const void* key) const;
    std::shared_ptr<cell> lookup(const void* key) const;
    std::shared_ptr<cell> indexed(const void* key, const std::shared_ptr<void>& object) const;
    void                  insert(const void* key, std::shared_ptr<cell> entry);
    void                  erase(const void* key);
    migration             move(const void* key, fb::thread& destination);
};

} // namespace fb::actor

#endif // !__ACTOR_REGISTRY_H__
