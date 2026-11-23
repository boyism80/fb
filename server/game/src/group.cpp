#include <fb/game/group.h>

#include <fb/game/character.h>
#include <fb/game/server.h>
#include <fb/protocol/flatbuffer/protocol.h>

#include <algorithm>
#include <cstdint>
#include <memory>
#include <string>
#include <string_view>
#include <tuple>
#include <type_traits>
#include <unordered_map>
#include <utility>
#include <vector>

using namespace fb::game;
using namespace fb::protocol::internal::request;

group::group(server&                         server,
             uint64_t                        id,
             std::string_view                master,
             const std::vector<std::string>& members,
             uint64_t                        revision) :
    _server(server),
    _id(id),
    _master(std::string(master)),
    _members(members),
    _revision(revision)
{ }

group::group(group&& g) :
    _server(g._server),
    _id(g._id),
    _master(g._master),
    _members(std::move(g._members)),
    _active_members(std::move(g._active_members)),
    _revision(g._revision)
{ }

bool group::enter(character& ch)
{
    if (this->contains(ch.name()) == false)
        return false;

    // A live entry is the online character, so a duplicate session must not replace it.
    auto found = this->_active_members.find(ch.id);
    if (found == this->_active_members.end() || found->second.address.expired())
    {
        auto address = character::container::address(ch.shared_from_this_as<character>());
        this->_active_members.insert_or_assign(ch.id, active_member{ch.name(), std::move(address)});
    }

    return true;
}

void group::detach(const character_ref& ch)
{
    std::erase_if(this->_active_members, [&ch](const auto& entry) {
        return entry.second.address.expired() || entry.second.address == ch;
    });
}

void group::add_member(std::string_view name)
{
    auto name_str = std::string(name);
    // Prevent duplicate entries
    for (auto& member : this->_members)
    {
        if (member == name_str)
            return;
    }

    this->_members.push_back(name_str);
}

void group::remove_member(std::string_view name)
{
    auto name_str = std::string(name);
    this->_members.erase(std::remove_if(this->_members.begin(),
                                        this->_members.end(),
                                        [&name_str](const std::string& member) {
                                            return member == name_str;
                                        }),
                         this->_members.end());
}

uint64_t group::id() const
{
    return this->_id;
}

const std::string& group::master() const
{
    return this->_master;
}

std::vector<group::character_ref> group::characters() const
{
    auto result = std::vector<character_ref>{};
    result.reserve(this->_active_members.size());
    for (const auto& [id, member] : this->_active_members)
    {
        if (member.address.expired() == false)
            result.push_back(member.address);
    }

    return result;
}

std::vector<std::string> group::members() const
{
    return std::vector<std::string>(this->_members);
}

bool group::contains(std::string_view name) const
{
    return std::find(this->_members.begin(), this->_members.end(), name) != this->_members.end();
}

uint64_t group::revision() const
{
    return this->_revision;
}

std::vector<group::character_ref> group::reload(const group& fresh)
{
    this->_master   = fresh._master;
    this->_members  = fresh._members;
    this->_revision = fresh._revision;

    auto removed = std::vector<character_ref>{};
    for (auto i = this->_active_members.begin(); i != this->_active_members.end();)
    {
        if (i->second.address.expired() == false && this->contains(i->second.name) == false)
        {
            removed.push_back(i->second.address);
            i = this->_active_members.erase(i);
        }
        else
        {
            ++i;
        }
    }

    return removed;
}

std::vector<std::weak_ptr<character>> group::nears(const fb::game::map& map, const fb::model::point16_t& position) const
{
    // Find all characters near the position
    auto nears  = map.nears(position, OBJECT_TYPE::CHARACTER); // same thread
    auto result = std::vector<std::weak_ptr<character>>();

    // Filter only group members
    for (auto& obj : nears)
    {
        auto ch    = std::static_pointer_cast<fb::game::character>(obj);
        auto found = this->_active_members.find(ch->id);
        if (found != this->_active_members.end() && found->second.address == *ch)
            result.push_back(ch);
    }

    return result;
}
