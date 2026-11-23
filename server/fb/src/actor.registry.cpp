#include <fb/actor/registry.h>

#include <fb/thread.h>

#include <mutex>
#include <shared_mutex>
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
    {
        auto lock         = std::unique_lock(this->_index_mutex);
        this->_index[key] = made;
    }

    return made;
}

std::weak_ptr<cell> registry::indexed(const void* key) const
{
    auto lock  = std::shared_lock(this->_index_mutex);
    auto found = this->_index.find(key);
    if (found == this->_index.end())
        return std::weak_ptr<cell>{};
    else
        return found->second;
}

void registry::forget(const void* key)
{
    auto lock = std::unique_lock(this->_index_mutex);
    this->_index.erase(key);
}

std::shared_ptr<cell> registry::find(const void* key) const
{
    auto found = this->lookup(key);
    if (found == nullptr || found->running() == false)
        return nullptr;

    return found;
}

std::shared_ptr<cell> registry::lookup(const void* key) const
{
    auto found = this->_tables.find(fb::thread::current());
    if (found == this->_tables.end())
        return nullptr;

    auto entry = found->second.find(key);
    if (entry == found->second.end())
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
    if (&destination == fb::thread::current())
        return migration{};
    else
        return migration(*this, this->lookup(key), key, destination);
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
    return this->_destination == nullptr;
}

bool registry::migration::await_suspend(std::coroutine_handle<> handle)
{
    if (this->_cell == nullptr)
        return this->_destination->resume(handle);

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
