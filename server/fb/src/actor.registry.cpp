#include <fb/actor/registry.h>

#include <fb/thread.h>

#include <stdexcept>
#include <utility>

using namespace fb::actor;

registry::registry(const std::vector<fb::thread*>& executors)
{
    for (auto executor : executors)
    {
        this->_tables.emplace(executor, table{});
    }
}

std::shared_ptr<cell> registry::add(const void* key, std::shared_ptr<void> object, fb::thread& executor)
{
    if (fb::thread::current() != &executor)
        throw std::logic_error("an actor is spawned on the executor that owns it");

    auto found = this->_tables.find(&executor);
    if (found == this->_tables.end())
        throw std::logic_error("the executor is not registered for actors");

    if (found->second.contains(key))
        throw std::logic_error("the object is already an actor");

    auto made = std::make_shared<cell>(std::move(object), executor);
    found->second.emplace(key, made);
    return made;
}

std::shared_ptr<cell> registry::find(const void* key) const
{
    auto found = this->_tables.find(fb::thread::current());
    if (found == this->_tables.end())
        return nullptr;

    auto entry = found->second.find(key);
    if (entry == found->second.end() || entry->second->running() == false)
        return nullptr;

    return entry->second;
}

void registry::insert(const void* key, std::shared_ptr<cell> entry)
{
    auto found = this->_tables.find(fb::thread::current());
    if (found == this->_tables.end())
        throw std::logic_error("the executor is not registered for actors");

    found->second.insert_or_assign(key, std::move(entry));
}

void registry::erase(const void* key)
{
    auto found = this->_tables.find(fb::thread::current());
    if (found == this->_tables.end())
        return;

    found->second.erase(key);
}

registry::migration registry::move(const void* key, fb::thread& destination)
{
    auto moving = this->find(key);
    if (&destination == fb::thread::current())
        return migration{};

    if (moving == nullptr)
        throw std::logic_error("only an actor can move to another executor");

    auto frame = execution_context::active();
    if (frame != nullptr && frame->actor() != moving && (frame->actor() != nullptr || frame->home() != nullptr))
        throw std::logic_error("an actor is moved by its own flow");

    return migration(*this, std::move(moving), key, destination);
}

registry::migration::migration(registry&             owner,
                               std::shared_ptr<cell> moving,
                               const void*           key,
                               fb::thread&           destination) :
    _registry(&owner),
    _cell(std::move(moving)),
    _key(key),
    _destination(&destination)
{ }

bool registry::migration::await_ready() const
{
    return this->_cell == nullptr;
}

bool registry::migration::await_suspend(std::coroutine_handle<> handle)
{
    this->_registry->erase(this->_key);
    this->_cell->depart(*this->_destination);
    this->_moved = true;
    if (this->_destination->resume(handle))
        return true;

    this->_moved = false;
    this->_cell->stay();
    this->_registry->insert(this->_key, this->_cell);
    return false;
}

void registry::migration::await_resume()
{
    if (this->_moved == false)
        return;

    this->_registry->insert(this->_key, this->_cell);
    this->_cell->land();
}
