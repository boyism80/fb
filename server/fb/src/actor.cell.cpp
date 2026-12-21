#include <fb/actor/cell.h>

#include <fb/logger.h>
#include <fb/thread.h>

#include <utility>

using namespace fb::actor;

stale_access::stale_access() :
    std::logic_error("actor handle used outside the turn or executor it was taken on")
{
    try
    {
        fb::logger::fatal("thread mismatch: {}", this->what());
    }
    catch (...)
    { }
}

cell::cell(std::shared_ptr<void> object, fb::thread& executor) :
    _object(std::move(object)),
    _executor(&executor)
{ }

bool cell::here() const
{
    return this->running() && this->arrived();
}

bool cell::arrived() const
{
    return this->_moving == nullptr && this->_executor == fb::thread::current();
}

bool cell::running() const
{
    return this->_status == status::RUNNING;
}

bool cell::stopping() const
{
    return this->_status == status::STOPPING;
}

bool cell::finished() const
{
    return this->_status == status::STOPPED;
}

fb::thread* cell::executor() const
{
    auto moving = this->_moving.load();
    if (moving != nullptr)
        return moving;

    return this->_executor.load();
}

bool cell::resume(std::coroutine_handle<> handle)
{
    return this->executor()->post([self = this->shared_from_this(), handle]() {
        if (self->arrived() || self->resume(handle) == false)
            handle.resume();
    });
}

void cell::depart(fb::thread& destination)
{
    this->_moving = &destination;
}

void cell::land()
{
    this->_executor = this->_moving.load();
    this->_moving   = nullptr;
}

void cell::stay()
{
    this->_moving = nullptr;
}

bool cell::stop()
{
    auto expected = status::RUNNING;
    return this->_status.compare_exchange_strong(expected, status::STOPPING);
}

void cell::finish()
{
    auto waiting = std::vector<waiter>{};
    {
        auto lock     = std::lock_guard(this->_waiting_mutex);
        this->_status = status::STOPPED;
        waiting.swap(this->_waiting);
    }

    this->_object.reset();

    for (auto& entry : waiting)
    {
        entry->set_value();
    }
}

async::task<void> cell::stopped()
{
    auto entry = std::make_shared<async::task_completion_source<void>>();
    {
        auto lock = std::lock_guard(this->_waiting_mutex);
        if (this->_status == status::STOPPED)
            entry->set_value();
        else
            this->_waiting.push_back(entry);
    }

    return entry->task();
}
