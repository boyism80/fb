#include <fb/actor/registry.h>

#include <fb/execution_context.h>
#include <fb/logger.h>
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

    auto listed = std::weak_ptr<void>(object);
    auto made   = std::make_shared<cell>(std::move(object), executor);
    found->second.emplace(key, made);
    {
        auto lock = std::unique_lock(this->_index_mutex);
        if (this->_index.size() >= this->_sweep)
        {
            std::erase_if(this->_index, [](const auto& item) {
                return item.second.object.expired();
            });

            this->_sweep = this->_index.size() * 2 + 1;
        }

        this->_index.insert_or_assign(key, entry{std::move(listed), made});
    }

    return made;
}

std::shared_ptr<cell> registry::indexed(const void* key, const std::shared_ptr<void>& object) const
{
    auto lock  = std::shared_lock(this->_index_mutex);
    auto found = this->_index.find(key);
    if (found == this->_index.end())
        return nullptr;

    auto& listed = found->second.object;
    if (listed.owner_before(object) || object.owner_before(listed))
        return nullptr;

    return found->second.owner;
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

    auto moving = this->lookup(key);
    if (moving != nullptr)
    {
        auto frame = execution_context::active();
        if (frame == nullptr || frame->actor() != moving || frame->homed() == false)
            fb::logger::fatal("an actor is moved by a flow that is not its own");
    }

    return migration(*this, std::move(moving), key, destination);
}

registry::migration::migration(registry& owner, std::shared_ptr<cell> moving, const void* key, fb::thread& destination) :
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
    auto origin = fb::thread::current();
    if (origin == nullptr)
        return this->hand_over(handle);

    origin->defer([this, handle]() {
        if (this->hand_over(handle) == false)
            handle.resume();
    });

    return true;
}

bool registry::migration::hand_over(std::coroutine_handle<> handle)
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
