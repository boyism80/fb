#ifndef __THREAD_H__
#define __THREAD_H__

#include <async/awaitable_then.h>
#include <async/propagation.h>
#include <async/task.h>
#include <async/task_completion_source.h>
#include <fb/cancelled.h>
#include <fb/execution_context.h>
#include <fb/logger.h>
#include <fb/lua.h>
#include <fb/model/datetime.h>
#include <fb/synchronized.h>
#include <fb/timer.h>

#include <boost/stacktrace.hpp>

#include <atomic>
#include <chrono>
#include <condition_variable>
#include <coroutine>
#include <cstddef>
#include <cstdint>
#include <cstdlib>
#include <exception>
#include <functional>
#include <memory>
#include <mutex>
#include <queue>
#include <stdexcept>
#include <string>
#include <thread>
#include <type_traits>
#include <unordered_set>
#include <utility>
#include <vector>

namespace fb {

class thread_container;
class thread_switch_awaiter;

template <typename PivotT>
class pivot_switch_awaiter;

class thread : public fb::lua::luable
{
public:
    LUA_PROTOTYPE

    friend class thread_container;
    friend class thread_switch_awaiter;

    template <typename PivotT>
    friend class pivot_switch_awaiter;

    struct retry_exception : std::exception
    {
        const char* what() const noexcept override
        {
            return "retry requested";
        }
    };

    template <typename T>
    class builder;

public:
    template <typename ReturnType>
    using handle_func_type  = std::function<async::task<ReturnType>(fb::thread&)>;
    using handle_error_type = std::function<void(std::exception&)>;
    using timer_list        = std::vector<std::shared_ptr<timer>>;

private:
    inline static thread_local fb::thread* _current = nullptr;

private:
    uint8_t                                _index = 0;
    uint64_t                               _turn  = 0;
    std::atomic<bool>                      _exit  = false;
    std::atomic<std::chrono::milliseconds> _term  = std::chrono::milliseconds{100};
    std::thread                            _thread;

private:
    std::unordered_set<const void*>                   _ptrs;
    timer_list                                        _timers;
    std::unique_ptr<void, std::function<void(void*)>> _data;

private:
    // Held across a queue push and the empty-queue wait, so a notify cannot land before the wait starts.
    std::mutex                                          _wake_mutex;
    std::condition_variable                             _wake;
    fb::synchronized<std::queue<std::function<void()>>> _queue;
    fb::async_shared_mutex::scheduler_type              _scheduler;

public:
    thread(uint8_t index);
    ~thread();
    thread(thread&&)                  = delete;
    thread& operator= (thread&)       = delete;
    thread& operator= (const thread&) = delete;

private:
    void on_thread(uint8_t index);
    void on_idle();
    void run(const std::function<void()>& fn);
    void assert_exec() const;
    bool try_push(std::function<void()>& fn);
    void push(std::function<void()> fn);

    template <typename T>
    async::task<T> dispatch_with_retry(handle_func_type<T>&&     fn,
                                       size_t                    max_retries,
                                       async::propagation::token context = {})
    {
        auto fn_holder = std::make_shared<handle_func_type<T>>(std::move(fn));
        for (size_t attempt = 0;; ++attempt)
        {
            try
            {
                auto func = handle_func_type<T>([fn_holder](fb::thread& thread) {
                    return (*fn_holder)(thread);
                });

                if constexpr (std::is_same_v<T, void>)
                {
                    co_await this->dispatch(std::move(func), context);
                    co_return;
                }
                else
                {
                    co_return co_await this->dispatch<T>(std::move(func), context);
                }
            }
            catch (const retry_exception&)
            {
                if (attempt >= max_retries)
                    throw std::runtime_error("max retries exceeded");
            }

            co_await this->sleep(100ms);
        }
    }

    template <typename T>
    void enqueue_with_retry(handle_func_type<T>&&     fn,
                            size_t                    max_retries,
                            handle_error_type         error,
                            std::function<void()>     on_complete,
                            async::propagation::token context = {})
    {
        async::awaitable_then(
            this->dispatch_with_retry<T>(std::move(fn), max_retries, std::move(context)),
            [error = std::move(error), on_complete = std::move(on_complete)](async::awaitable_result<T> result) {
                try
                {
                    result();
                    if (on_complete)
                        on_complete();
                }
                catch (const fb::cancelled&)
                { }
                catch (std::exception& e)
                {
                    error(e);
                }
                catch (...)
                {
                    auto unknown = std::runtime_error("unknown error");
                    error(unknown);
                }
            });
    }

public:
    static handle_error_type on_error(handle_error_type handler)
    {
        if (handler)
            return handler;

        return [](std::exception&) {
        };
    }

    std::thread::id            id() const;
    uint8_t                    index() const;
    void                       join();
    void                       exit();
    template <typename T> void data(std::unique_ptr<T> value)
    {
        this->assert_exec();
        auto deleter = [](void* ptr) {
            delete static_cast<T*>(ptr);
        };

        auto* raw   = value.release();
        this->_data = std::unique_ptr<void, std::function<void(void*)>>(raw, deleter);
    }

    template <typename ReturnType> ReturnType* data() const
    {
        this->assert_exec();
        if (this->_data == nullptr)
            return nullptr;

        return static_cast<ReturnType*>(this->_data.get());
    }

public:
    // clang-format off
    std::shared_ptr<fb::timer>          settimer(fb::timer::handle_callback_type&& fn, const fb::model::timespan& duration, fb::timer::repeat_type repeat = fb::timer::repeat_type::repeat);
    [[nodiscard]] thread_switch_awaiter sleep(const fb::model::timespan& duration);
    // clang-format on
    void               term(std::chrono::milliseconds value);
    [[nodiscard]] bool post(std::function<void()> fn);
    [[nodiscard]] bool resume(std::coroutine_handle<> handle);

    [[nodiscard]] static fb::thread* current();
    [[nodiscard]] uint64_t           turn() const;

    template <typename T = void> [[nodiscard]] builder<T> new_builder()
    {
        return builder<T>(*this);
    }

    // clang-format off
    void enqueue(handle_func_type<void>&& fn, handle_error_type&& error, std::function<void()>&& callback, async::propagation::token context = {});
    // clang-format on

    template <typename ReturnType> void enqueue(handle_func_type<ReturnType>&&      fn,
                                                handle_error_type&&                 error,
                                                std::function<void(ReturnType&&)>&& callback,
                                                async::propagation::token           context = {})
    {
        auto fn_holder = std::make_shared<handle_func_type<ReturnType>>(std::move(fn));
        this->push([fn_holder = std::move(fn_holder),
                    error     = std::move(error),
                    callback  = std::move(callback),
                    context   = std::move(context),
                    this]() {
            execution_context::pending(context);
            async::awaitable_then((*fn_holder)(*this),
                                  [fn_holder, error = std::move(error), callback = std::move(callback)](
                                      async::awaitable_result<ReturnType> result) {
                                      try
                                      {
                                          if (callback)
                                              callback(result());
                                          else
                                              result();
                                      }
                                      catch (const fb::cancelled&)
                                      { }
                                      catch (std::exception& e)
                                      {
                                          error(e);
                                      }
                                      catch (...)
                                      {
                                          auto unknown = std::runtime_error("unknown error");
                                          error(unknown);
                                      }
                                  });
        });
    }

    template <typename ReturnType> async::task<ReturnType> dispatch(handle_func_type<ReturnType>&& fn,
                                                                    async::propagation::token      context = {})
    {
        auto promise   = std::make_shared<async::task_completion_source<ReturnType>>();
        auto fn_holder = std::make_shared<handle_func_type<ReturnType>>(std::move(fn));
        this->push([fn_holder = std::move(fn_holder), promise, context = std::move(context), this]() {
            execution_context::pending(context);
            async::awaitable_then((*fn_holder)(*this),
                                  [fn_holder, promise](async::awaitable_result<ReturnType> result) {
                                      try
                                      {
                                          promise->set_value(result());
                                      }
                                      catch (...)
                                      {
                                          promise->set_exception(std::current_exception());
                                      }
                                  });
        });

        return promise->task();
    }

    [[nodiscard]] async::task<void>     dispatch(handle_func_type<void>&& fn, async::propagation::token context = {});
    [[nodiscard]] thread_switch_awaiter switching();
    size_t                              queue_size() const;
    std::string                         to_string() const;
};

template <typename T>
class thread::builder
{
    friend class thread;

private:
    thread& _thread;

public:
    handle_func_type<T>       func;
    handle_error_type         on_error;
    std::function<void()>     on_complete;
    size_t                    retry_count = 0;
    async::propagation::token context;

    void enqueue()
    {
        if (this->func == nullptr)
            throw std::runtime_error("thread builder: func is not set");

        auto detached = execution_context::detach(this->context);
        auto error    = thread::on_error(std::move(this->on_error));
        auto complete = this->on_complete ? std::move(this->on_complete) : std::function<void()>{};

        if (this->retry_count > 0)
        {
            this->_thread.enqueue_with_retry<T>(std::move(this->func),
                                                this->retry_count,
                                                error,
                                                std::move(complete),
                                                std::move(detached));
        }
        else if constexpr (std::is_same_v<T, void>)
        {
            this->_thread.enqueue(std::move(this->func), std::move(error), std::move(complete), std::move(detached));
        }
        else
        {
            this->_thread.enqueue<T>(
                std::move(this->func),
                std::move(error),
                [complete = std::move(complete)](T&&) {
                    if (complete)
                        complete();
                },
                std::move(detached));
        }
    }

    [[nodiscard]] async::task<T> dispatch()
    {
        if (this->func == nullptr)
            throw std::runtime_error("thread builder: func is not set");

        auto detached = execution_context::detach(this->context);

        if (this->retry_count > 0)
        {
            return this->_thread.dispatch_with_retry<T>(std::move(this->func), this->retry_count, std::move(detached));
        }

        if constexpr (std::is_same_v<T, void>)
            return this->_thread.dispatch(std::move(this->func), std::move(detached));
        else
            return this->_thread.dispatch<T>(std::move(this->func), std::move(detached));
    }

    explicit builder(thread& owner) :
        _thread(owner)
    { }
};

// An awaiter, not a task: a task wrapper can finish on the target thread before the caller awaits it,
// and then the caller continues on its own thread. A null target resumes on the current thread.
class thread_switch_awaiter
{
public:
    enum class landing : uint8_t
    {
        TARGET,
        HOME
    };

private:
    fb::thread*         _target;
    fb::model::timespan _delay;
    landing             _landing;

public:
    explicit thread_switch_awaiter(fb::thread*                target,
                                   const fb::model::timespan& delay = {},
                                   landing                    where = landing::TARGET) noexcept :
        _target(target),
        _delay(delay),
        _landing(where)
    { }

    bool await_ready() const;
    bool await_suspend(std::coroutine_handle<> handle);
    void await_resume() const;
};

} // namespace fb

#endif // !__THREAD_H__
