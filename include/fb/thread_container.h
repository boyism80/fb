#ifndef __THREAD_CONTAINER_H__
#define __THREAD_CONTAINER_H__

#include <async/propagation.h>
#include <async/task.h>
#include <fb/execution_context.h>
#include <fb/thread.h>
#include <fb/thread_switchable.h>
#include <fb/timer.h>

#include <boost/asio.hpp>

#include <coroutine>
#include <cstddef>
#include <cstdint>
#include <cstdlib>
#include <functional>
#include <memory>
#include <optional>
#include <stdexcept>
#include <thread>
#include <tuple>
#include <type_traits>
#include <unordered_map>
#include <utility>

namespace fb {

class server;

class thread_container
{
public:
    using unique_thread           = std::unique_ptr<fb::thread>;
    using unique_thread_container = std::unordered_map<std::thread::id, unique_thread>;
    using unique_id_list          = std::unique_ptr<std::thread::id[]>;
    using iterator                = unique_thread_container::iterator;
    using const_iterator          = unique_thread_container::const_iterator;

private:
    fb::async_executor&     _executor;
    unique_thread_container _logic_threads;
    unique_id_list          _keys;

public:
    thread_container(fb::async_executor& executor, uint32_t count);
    thread_container(const thread_container&)             = delete;
    thread_container(thread_container&&)                  = delete;
    thread_container& operator= (thread_container&)       = delete;
    thread_container& operator= (const thread_container&) = delete;
    ~thread_container();

    fb::thread*       at(uint8_t index) const;
    fb::thread*       at(std::thread::id id) const;
    fb::thread*       operator[] (uint8_t index) const;
    fb::thread*       operator[] (std::thread::id id) const;
    fb::thread*       modular(uint32_t id) const;
    fb::thread*       current();
    const fb::thread* current() const;
    uint8_t           count() const;
    size_t            size() const;
    bool              empty() const;
    bool              valid(uint8_t index) const;
    bool              valid(const fb::thread& thread) const;
    bool              valid(thread* thread) const;

    void        settimer(std::function<async::task<void>(const fb::model::datetime&, std::thread::id)>&& fn, const fb::model::timespan& duration);
    void        exit();
    void        join();
    fb::thread* least_loaded() const;

    iterator       begin();
    iterator       end();
    const_iterator begin() const;
    const_iterator end() const;
    const_iterator cbegin() const;
    const_iterator cend() const;
};

} // namespace fb

#endif // !__THREAD_CONTAINER_H__
