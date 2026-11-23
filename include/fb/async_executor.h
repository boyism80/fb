#ifndef __ASYNC_EXECUTOR_H__
#define __ASYNC_EXECUTOR_H__

#include <async/awaitable_then.h>
#include <async/propagation.h>
#include <fb/actor/registry.h>
#include <fb/cancelled.h>
#include <fb/context.h>
#include <fb/execution_context.h>
#include <fb/hash.h>
#include <fb/logger.h>
#include <fb/synchronized.h>
#include <fb/thread_container.h>

#include <boost/asio.hpp>

#include <atomic>
#include <chrono>
#include <cstdint>
#include <cstdlib>
#include <exception>
#include <format>
#include <functional>
#include <memory>
#include <stdexcept>
#include <string>
#include <string_view>
#include <thread>
#include <utility>
#include <vector>

namespace fb {

class async_executor : public std::enable_shared_from_this<async_executor>
{
public:
    using boost_timers = std::vector<std::shared_ptr<boost::asio::deadline_timer>>;

private:
    using super = std::enable_shared_from_this<async_executor>;

protected:
    boost_timers      _timers;
    std::atomic<bool> _running = false;

public:
    boost::asio::io_context& io_context;

public:
    thread_container    threads;
    fb::actor::registry actors;

protected:
    async_executor(boost::asio::io_context& io_context, std::string_view name, uint32_t thread_count);

public:
    virtual ~async_executor() = default;

public:
    bool running() const
    {
        return this->_running;
    }

protected:
    template <typename Fn>
    static async::task<void> enter(Fn&& fn)
    {
        auto frame = execution_context::create();
        frame->slot(context::local::slot_id(), context{.transaction_id = mint_transaction_id()});
        auto guard = async::propagation::scoped_guard{execution_context::token(std::move(frame))};
        return fn();
    }

    template <typename Class>
    void bind_timer(async::task<void> (Class::*fn)(void), std::chrono::steady_clock::duration interval)
    {
        // Use weak_ptr for safe object reference
        auto weak_this = std::weak_ptr<Class>(std::static_pointer_cast<Class>(this->shared_from_this()));

        // Get executor
        auto exec = this->io_context.get_executor();

        // Spawn coroutine with improved safety
        boost::asio::co_spawn(
            exec,
            [weak_this, fn, interval]() -> boost::asio::awaitable<void> {
                boost::asio::steady_timer timer(co_await boost::asio::this_coro::executor);

                while (true)
                {
                    timer.expires_after(interval);
                    co_await timer.async_wait(boost::asio::use_awaitable);

                    // Check if object is still alive
                    auto shared_this = weak_this.lock();
                    if (!shared_this)
                        break; // Object has been destroyed, stop timer

                    // Check if async_executor is still running
                    if (!shared_this->_running)
                        break;

                    // The callback task may suspend; keep the executor alive until it completes.
                    async::awaitable_then(async_executor::enter([&]() {
                                              return (shared_this.get()->*fn)();
                                          }),
                                          [shared_this](async::awaitable_result<void> result) {
                                              try
                                              {
                                                  result();
                                              }
                                              catch (const fb::cancelled&)
                                              { }
                                              catch (const std::exception& e)
                                              {
                                                  fb::logger::warn(std::format("Timer callback error: {}", e.what()));
                                              }
                                              catch (...)
                                              {
                                                  fb::logger::warn("Timer callback error: Unknown exception");
                                              }
                                          });
                }
            },
            boost::asio::detached);
    }

    void bind_thread_timer(std::function<async::task<void>(const fb::model::datetime&, std::thread::id)>&& fn,
                           const std::chrono::steady_clock::duration&                                      duration)
    {
        auto weak_this = this->weak_from_this();
        this->threads.settimer(
            [weak_this, fn = std::move(fn)](const fb::model::datetime& now, std::thread::id id) -> async::task<void> {
                auto shared_this = weak_this.lock();
                if (shared_this == nullptr || shared_this->_running == false)
                    co_return;

                co_await async_executor::enter([&]() {
                    return fn(now, id);
                });
            },
            duration);
    }

    template <typename HandlerType>
    void bind_thread_timer(const std::chrono::steady_clock::duration& duration)
    {
        using server_type = typename HandlerType::server_type;

        auto weak_this = this->weak_from_this();
        this->threads.settimer(
            [weak_this](const fb::model::datetime&, std::thread::id id) -> async::task<void> {
                auto shared_this = weak_this.lock();
                if (!shared_this || shared_this->_running == false)
                    co_return;

                auto server  = std::static_pointer_cast<server_type>(shared_this);
                auto handler = std::make_shared<HandlerType>(*server);
                co_await async_executor::enter([&]() {
                    return handler->handle(server->now(), id);
                });
            },
            duration);
    }

    template <typename HandlerType>
    void bind_timer(std::chrono::steady_clock::duration interval)
    {
        using server_type = typename HandlerType::server_type;
        this->bind_timer(
            [this]() -> async::task<void> {
                auto handler = std::make_shared<HandlerType>(static_cast<server_type&>(*this));
                co_await handler->handle();
            },
            interval);
    }

    void bind_timer(std::function<async::task<void>()>&& fn, std::chrono::steady_clock::duration interval)
    {
        // Use weak_ptr for safe object reference
        auto weak_this = this->weak_from_this();

        // Get executor
        auto exec = this->io_context.get_executor();

        // Spawn coroutine with improved safety
        boost::asio::co_spawn(
            exec,
            [weak_this, fn = std::move(fn), interval]() -> boost::asio::awaitable<void> {
                boost::asio::steady_timer timer(co_await boost::asio::this_coro::executor);

                while (true)
                {
                    timer.expires_after(interval);
                    co_await timer.async_wait(boost::asio::use_awaitable);

                    // Check if object is still alive
                    auto shared_this = weak_this.lock();
                    if (!shared_this)
                        break; // Object has been destroyed, stop timer

                    // Check if async_executor is still running
                    if (!shared_this->_running)
                        break;

                    // The callback task may suspend; keep the executor alive until it completes.
                    async::awaitable_then(async_executor::enter(fn),
                                          [shared_this](async::awaitable_result<void> result) {
                                              try
                                              {
                                                  result();
                                              }
                                              catch (const fb::cancelled&)
                                              { }
                                              catch (const std::exception& e)
                                              {
                                                  fb::logger::warn(std::format("Timer callback error: {}", e.what()));
                                              }
                                              catch (...)
                                              {
                                                  fb::logger::warn("Timer callback error: Unknown exception");
                                              }
                                          });
                }
            },
            boost::asio::detached);
    }

public:
    std::string ipv4(std::string_view ip) const
    {
        try
        {
            auto resolver = boost::asio::ip::tcp::resolver(this->io_context);
            auto results  = resolver.resolve(std::string(ip), "0");

            for (const auto& entry : results)
            {
                auto addr = entry.endpoint().address();
                if (addr.is_v4())
                    return addr.to_string();
            }

            throw std::runtime_error(std::format("Failed to resolve IPv4 address for: {}", ip));
        }
        catch (const std::exception& e)
        {
            throw std::runtime_error(std::format("Error resolving address: {}", e.what()));
        }
    }

public:
    virtual void exit();

public:
    operator boost::asio::io_context& () const;
};

} // namespace fb

#endif // !__ASYNC_EXECUTOR_H__