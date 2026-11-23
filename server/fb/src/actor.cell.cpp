#include <fb/actor/cell.h>

#include <fb/thread.h>

#include <utility>

using namespace fb::actor;

stale_access::stale_access() :
    std::logic_error("actor handle used outside the turn or executor it was taken on")
{ }

cell::cell(std::shared_ptr<void> object, fb::thread& executor) :
    _object(std::move(object)),
    _executor(&executor)
{ }

bool cell::here() const
{
    return this->_status == status::RUNNING && this->_moving == nullptr && this->_executor == fb::thread::current();
}

fb::thread* cell::executor() const
{
    auto moving = this->_moving.load();
    if (moving != nullptr)
        return moving;

    return this->_executor.load();
}
