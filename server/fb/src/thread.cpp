#include <fb/thread.h>

#include <fb/cancelled.h>
#include <fb/execution_context.h>
#include <fb/logger.h>
#include <fb/turn_watch.h>

#include <chrono>
#include <cstddef>
#include <cstdint>
#include <coroutine>
#include <cstdlib>
#include <exception>
#include <format>
#include <functional>
#include <memory>
#include <sstream>
#include <stdexcept>
#include <string>
#include <thread>
#include <utility>

fb::thread::thread(uint8_t index) :
    _index(index),
    _scheduler([this](std::function<void()> fn) {
        this->push(std::move(fn));
    })

{
    this->_thread = std::thread(std::bind(&fb::thread::on_thread, this, std::placeholders::_1), index);
}

fb::thread::~thread()
{
    this->exit();
}

void fb::thread::on_thread(uint8_t index)
{
    async_shared_mutex::thread_scheduler = &this->_scheduler;
    fb::thread::_current                 = this;

    auto next_idle = fb::model::datetime::utc_now() + this->_term.load();
    while (this->_exit == false)
    {
        std::function<void()> func;

        {
            std::unique_lock<std::mutex> wake(this->_wake_mutex);
            auto                         ready = [this]() {
                auto guard = this->_queue.enter_read();
                return guard.value().empty() == false || this->_exit.load();
            };

            auto now = fb::model::datetime::utc_now();
            if (ready() == false && now < next_idle)
            {
                auto remaining = next_idle - now;
                this->_wake.wait_for(wake, std::chrono::milliseconds(remaining.total_milliseconds()), ready);
            }

            if (this->_exit)
                break;

            auto  guard = this->_queue.enter_write();
            auto& queue = guard.value();
            if (queue.empty() == false)
            {
                func = std::move(queue.front());
                queue.pop();
            }
        }

        auto now = fb::model::datetime::utc_now();
        if (func != nullptr && now < next_idle)
        {
            this->run(func);
        }
        else if (func != nullptr)
        {
            this->on_idle();
            next_idle = fb::model::datetime::utc_now() + this->_term.load();
            this->run(func);
        }
        else
        {
            this->on_idle();
            next_idle  += this->_term.load();
            auto after  = fb::model::datetime::utc_now();
            if (next_idle <= after)
                next_idle = after + this->_term.load();
        }
    }

    // exit() leaves the queue behind. Callbacks still in it, including lock wakeups, run before join.
    while (true)
    {
        std::function<void()> func;
        {
            std::lock_guard<std::mutex> wake(this->_wake_mutex);
            auto                        guard = this->_queue.enter_write();
            auto&                       queue = guard.value();
            if (queue.empty())
                break;

            func = std::move(queue.front());
            queue.pop();
        }

        this->run(func);
    }
}

void fb::thread::run(const std::function<void()>& fn)
{
    ++this->_turn;
    fn();
    execution_context::active(nullptr);
}

bool fb::thread::try_push(std::function<void()>& fn)
{
    std::lock_guard<std::mutex> wake(this->_wake_mutex);
    if (this->_exit)
        return false;

    auto guard = this->_queue.enter_write();
    guard.value().push(std::move(fn));
    this->_wake.notify_one();
    return true;
}

void fb::thread::push(std::function<void()> fn)
{
    // on_thread has left its loop. Run the callback here so a lock waiter still resumes.
    if (this->try_push(fn) == false)
        fn();
}

fb::thread* fb::thread::current()
{
    return fb::thread::_current;
}

uint64_t fb::thread::turn() const
{
    return this->_turn;
}

fb::turn_watch::turn_watch() :
    _thread(fb::thread::current()),
    _turn(_thread != nullptr ? _thread->turn() : 0)
{ }

fb::turn_watch::turn_watch(turn_watch&& other) noexcept :
    _thread(std::exchange(other._thread, nullptr)),
    _turn(other._turn)
{ }

fb::turn_watch::~turn_watch()
{
    if (this->_thread == nullptr)
        return;

    if (this->_thread == fb::thread::current() && this->_thread->turn() == this->_turn)
        return;

    try
    {
        fb::logger::fatal("a lock was held across a wait");
    }
    catch (...)
    { }
}

bool fb::thread::post(std::function<void()> fn)
{
    return this->try_push(fn);
}

bool fb::thread::resume(std::coroutine_handle<> handle)
{
    return this->post([handle]() {
        handle.resume();
    });
}

void fb::thread::on_idle()
{
    auto now = fb::model::datetime::utc_now();
    for (int i = static_cast<int>(this->_timers.size()) - 1; i >= 0; i--)
    {
        auto timer = this->_timers[i];
        if (timer->canceled())
        {
            this->_timers.erase(this->_timers.begin() + i);
            continue;
        }

        if (timer->running())
            continue;

        if (now < timer->begin + timer->duration)
            continue;

        if (timer->try_begin_run() == false)
            continue;

        if (timer->repeat == fb::timer::repeat_type::repeat)
            timer->begin = now;

        auto index = this->_index;
        ++this->_turn;
        execution_context::pending(timer->context);

        // Invoke timer->fn in place and keep this shared_ptr until the task
        // finishes. Copying the std::function and dropping it at the end of this
        // iteration frees coroutine-lambda captures while lua/script_timer is
        // still suspended (ASan heap-use-after-free).
        async::awaitable_then(timer->fn(now, this->_thread.get_id()), [timer, index](auto result) {
            try
            {
                result();
            }
            catch (std::exception& e)
            {
                fb::logger::fatal("timer error in thread {} : {}", index, e.what());
            }
            catch (...)
            {
                fb::logger::fatal("timer error in thread {} : unknown exception", index);
            }

            timer->end_run();
        });

        execution_context::active(nullptr);

        if (timer->repeat == fb::timer::repeat_type::once)
        {
            this->_timers.erase(this->_timers.begin() + i);
        }
    }
}

void fb::thread::assert_exec() const
{
    if (std::this_thread::get_id() != this->id())
        throw std::runtime_error("cannot push pointer value. thread mismatched.");
}

void fb::thread::join()
{
    if (this->_thread.joinable() == false)
        return;

    // Joining itself throws, and detaching would let on_thread() keep reading this destroyed object.
    // acceptor::run() joins logic threads on every exit path, so reaching this is a bug; crash loudly.
    if (this->_thread.get_id() == std::this_thread::get_id())
    {
        fb::logger::fatal("thread {}: join requested from the thread itself; aborting", this->_index);
        std::abort();
    }

    this->_thread.join();
}

void fb::thread::exit()
{
    std::lock_guard<std::mutex> wake(this->_wake_mutex);
    if (this->_exit)
        return;

    this->_exit = true;
    this->_wake.notify_one();
}

std::shared_ptr<fb::timer> fb::thread::settimer(fb::timer::handle_callback_type&& fn,
                                                const fb::model::timespan&        duration,
                                                fb::timer::repeat_type            repeat)
{
    if (this->id() != std::this_thread::get_id())
    {
        throw std::runtime_error(std::format("cannot set timer. thread mismatched. stacktrace : {}",
                                             boost::stacktrace::to_string(boost::stacktrace::stacktrace())));
    }

    auto snapshot = execution_context::detach({});
    auto ptr      = new fb::timer(
        [this, fn](const fb::model::datetime&, std::thread::id) -> async::task<void> {
            auto index    = this->_index;
            auto callback = fn;
            try
            {
                co_await callback(fb::model::datetime::utc_now(), this->_thread.get_id());
            }
            catch (const fb::cancelled&)
            { }
            catch (std::exception& e)
            {
                fb::logger::fatal("timer error in thread {} : {}", index, e.what());
            }
            catch (...)
            {
                fb::logger::fatal("timer error in thread {} : unknown exception", index);
            }

            co_return;
        },
        duration,
        repeat,
        std::move(snapshot));

    auto shared_ptr = std::shared_ptr<fb::timer>(ptr);
    this->_timers.push_back(shared_ptr);
    return shared_ptr;
}

fb::thread_switch_awaiter fb::thread::sleep(const fb::model::timespan& delay)
{
    return fb::thread_switch_awaiter(this, delay, fb::thread_switch_awaiter::landing::HOME);
}

void fb::thread::term(std::chrono::milliseconds value)
{
    this->_term = value;
}

void fb::thread::enqueue(handle_func_type<void>&&  fn,
                         handle_error_type&&       error,
                         std::function<void()>&&   callback,
                         async::propagation::token context)
{
    auto fn_holder = std::make_shared<handle_func_type<void>>(std::move(fn));
    this->push([fn_holder = std::move(fn_holder),
                error     = std::move(error),
                callback  = std::move(callback),
                context   = std::move(context),
                this]() {
        execution_context::pending(context);
        async::awaitable_then((*fn_holder)(*this),
                              [fn_holder, error = std::move(error), callback = std::move(callback)](
                                  async::awaitable_result<void> result) {
                                  try
                                  {
                                      result();
                                      if (callback)
                                          callback();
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

async::task<void> fb::thread::dispatch(handle_func_type<void>&& fn, async::propagation::token context)
{
    auto promise   = std::make_shared<async::task_completion_source<void>>();
    auto fn_holder = std::make_shared<handle_func_type<void>>(std::move(fn));
    auto start     = [fn_holder, promise, this]() {
        async::awaitable_then((*fn_holder)(*this), [fn_holder, promise](async::awaitable_result<void> result) {
            try
            {
                result();
                promise->set_value();
            }
            catch (...)
            {
                promise->set_exception(std::current_exception());
            }
        });
    };

    if (this->id() == std::this_thread::get_id())
    {
        auto guard = async::propagation::scoped_guard{execution_context::token(context)};
        start();
    }
    else
    {
        this->push([start, context = std::move(context)]() {
            execution_context::pending(context);
            start();
        });
    }

    return promise->task();
}

fb::thread_switch_awaiter fb::thread::switching()
{
    return fb::thread_switch_awaiter(this);
}

bool fb::thread_switch_awaiter::await_ready() const
{
    execution_context::checkpoint();
    if (this->_target == nullptr)
        return true;

    return this->_delay.total_milliseconds() <= 0 && this->_target->id() == std::this_thread::get_id();
}

bool fb::thread_switch_awaiter::await_suspend(std::coroutine_handle<> handle)
{
    // The timer list belongs to the target thread, so the timer is set from there.
    auto target = this->_target;
    auto delay  = this->_delay;
    auto waiter = this->_landing == landing::HOME ? execution_context::token() : async::propagation::token{};
    auto fn     = std::function<void()>([target, delay, waiter, handle]() {
        auto resume = [waiter, handle]() {
            if (waiter == nullptr || async::propagation::resume_elsewhere(waiter, handle) == false)
                handle.resume();
        };

        if (delay.total_milliseconds() <= 0)
        {
            resume();
        }
        else
        {
            target->settimer(
                [resume](auto&, auto) -> async::task<void> {
                    resume();
                    co_return;
                },
                delay,
                fb::timer::repeat_type::once);
        }
    });

    return target->try_push(fn);
}

void fb::thread_switch_awaiter::await_resume() const
{
    execution_context::checkpoint();
}

std::thread::id fb::thread::id() const
{
    return this->_thread.get_id();
}

uint8_t fb::thread::index() const
{
    return this->_index;
}

size_t fb::thread::queue_size() const
{
    auto guard = this->_queue.enter_read();
    return guard.value().size();
}

std::string fb::thread::to_string() const
{
    std::ostringstream oss;
    oss << "thread[" << static_cast<int>(this->_index) << ":" << this->_thread.get_id() << "]";
    return oss.str();
}