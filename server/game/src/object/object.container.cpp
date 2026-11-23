#include <fb/game/map.h>
#include <fb/game/object.h>
#include <fb/logger.h>
#include <fb/thread.h>

#include <cstdint>
#include <memory>
#include <stdexcept>

using namespace fb::game;

object::container::container(fb::game::map& map) :
    owner(map)
{ }

uint32_t object::container::allocate_seq()
{
    // Use reusable sequence if available
    if (!this->_available_seq.empty())
    {
        auto seq = this->_available_seq.front();
        this->_available_seq.pop();
        return seq;
    }

    // Generate new sequence if no reusable sequence available
    for (int i = this->_oid; i < 0xFFFF; i++)
    {
        if (this->_ptrs.find(i) != this->_ptrs.end())
            continue;

        this->_oid = i + 1;
        return i;
    }

    for (int i = 1; i < this->_oid; i++)
    {
        if (this->_ptrs.find(i) != this->_ptrs.end())
            continue;

        this->_oid = i + 1;
        return i;
    }

    fb::logger::warn("map {} has no free object id ({} objects)", this->owner.model().id, this->_ptrs.size());
    return 0xFFFF;
}

object::container::iterator::iterator(ptrs::const_iterator it) :
    _it(it)
{ }

std::pair<uint32_t, fb::actor::local<fb::game::object>> object::container::iterator::operator* () const
{
    return {this->_it->first, fb::actor::local<fb::game::object>(this->_it->second)};
}

object::container::iterator& object::container::iterator::operator++ ()
{
    ++this->_it;
    return *this;
}

bool object::container::iterator::operator== (const iterator& other) const
{
    return this->_it == other._it;
}

object::container::iterator object::container::begin() const
{
    return iterator(this->_ptrs.cbegin());
}

object::container::iterator object::container::end() const
{
    return iterator(this->_ptrs.cend());
}

uint32_t object::container::size() const
{
    return this->_ptrs.size();
}

fb::actor::local<fb::game::object> object::container::at(uint32_t i)
{
    return fb::actor::local<fb::game::object>(this->_ptrs.at(i));
}

void object::container::push(fb::game::object& obj)
{
    auto seq = this->allocate_seq();
    obj.oid(seq);

    this->_ptrs.insert({seq, std::static_pointer_cast<fb::game::object>(obj.shared_from_this())});
}

fb::game::object& object::container::pop(uint32_t seq)
{
    auto raw = this->try_pop(seq);
    if (raw == nullptr)
        throw std::runtime_error("empty ptr");

    return *raw;
}

fb::game::object& object::container::pop(fb::game::object& obj)
{
    return this->pop(obj.oid());
}

fb::game::object* object::container::try_pop(uint32_t seq)
{
    if (this->_ptrs.find(seq) == this->_ptrs.end())
        return nullptr;

    auto& ptr    = this->_ptrs.at(seq);
    auto  raw    = ptr.get();
    auto  thread = raw->thread();

    ptr.reset();
    this->_ptrs.erase(seq);

    // Instance maps are ephemeral: no delayed oid hold. Source maps keep the 5s delay
    // so clients do not reuse the same oid while the leave animation is finishing.
    if (this->owner.is_instance())
    {
        this->_available_seq.push(seq);
    }
    else
    {
        auto detached = async::propagation::scoped_guard{fb::execution_context::detach({})};
        async::awaitable_then(thread->sleep(5s), [this, seq](auto result) {
            this->_available_seq.push(seq);
        });
    }

    return raw;
}

fb::game::object* object::container::try_pop(fb::game::object& obj)
{
    return this->try_pop(obj.oid());
}

fb::actor::local<fb::game::object> object::container::operator[] (uint32_t seq)
{
    auto found = this->_ptrs.find(seq);
    if (found == this->_ptrs.end())
        return fb::actor::local<fb::game::object>(nullptr);

    return fb::actor::local<fb::game::object>(found->second);
}

void object::container::foreach (OBJECT_TYPE type, const object::container::handle_predicate_type& fn)
{
    for (auto& [seq, obj] : this->_ptrs)
    {
        if (obj->is(type) == false)
            continue;

        if (fn(*obj) == false)
            break;
    }
}

bool object::container::contains(const std::shared_ptr<fb::game::object>& x) const
{
    for (auto& [seq, obj] : this->_ptrs)
    {
        if (obj == x)
            return true;
    }

    return false;
}

bool object::container::contains(uint32_t fd) const
{
    for (auto& [seq, obj] : this->_ptrs)
    {
        if (obj->oid() == fd)
            return true;
    }

    return false;
}