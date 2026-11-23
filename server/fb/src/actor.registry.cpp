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

    auto made = std::make_shared<cell>(std::move(object), executor);
    if (found->second.emplace(key, made).second == false)
        throw std::logic_error("the object is already an actor");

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

void registry::erase(const void* key)
{
    auto found = this->_tables.find(fb::thread::current());
    if (found == this->_tables.end())
        return;

    found->second.erase(key);
}
