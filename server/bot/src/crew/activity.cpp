#include <cmath>
#include <cstdio>
#include <fb/bot/crew/activity.h>

using namespace fb::bot::crew;

bool activity::value::operator== (const value& other) const
{
    if (this->type != other.type)
        return false;

    if (this->type == kind::NUMBER)
        return this->number == other.number;

    if (this->type == kind::TEXT)
        return this->text == other.text;

    return true;
}

std::string activity::value::print() const
{
    if (this->type == kind::NONE)
    {
        return "false";
    }
    else if (this->type == kind::FLAG)
    {
        return "true";
    }
    else if (this->type == kind::TEXT)
    {
        return this->text;
    }
    else
    {
        char buffer[32];
        if (this->number == std::floor(this->number))
            std::snprintf(buffer, sizeof(buffer), "%.0f", this->number);
        else
            std::snprintf(buffer, sizeof(buffer), "%g", this->number);

        return buffer;
    }
}

void activity::value::push(lua_State* L) const
{
    if (this->type == kind::NONE)
        lua_pushboolean(L, 0);
    else if (this->type == kind::FLAG)
        lua_pushboolean(L, 1);
    else if (this->type == kind::TEXT)
        lua_pushlstring(L, this->text.data(), this->text.size());
    else if (this->number == std::floor(this->number))
        lua_pushinteger(L, static_cast<lua_Integer>(this->number));
    else
        lua_pushnumber(L, this->number);
}

activity::value activity::value::read(lua_State* L, int index)
{
    auto result = value{};
    auto type   = lua_type(L, index);
    if (type == LUA_TBOOLEAN)
    {
        result.type = lua_toboolean(L, index) != 0 ? kind::FLAG : kind::NONE;
    }
    else if (type == LUA_TNUMBER)
    {
        result.type   = kind::NUMBER;
        result.number = lua_tonumber(L, index);
    }
    else if (type == LUA_TSTRING)
    {
        auto size   = size_t{0};
        auto text   = lua_tolstring(L, index, &size);
        result.type = kind::TEXT;
        result.text.assign(text, size);
    }

    return result;
}

bool activity::holds(const node& node) const
{
    if (node.when.empty())
        return true;

    for (const auto& terms : node.when)
    {
        auto met = true;
        for (const auto& term : terms)
        {
            if ((this->get(term.fact) == term.expected) == false)
            {
                met = false;
                break;
            }
        }

        if (met)
            return true;
    }

    return false;
}

int activity::descend() const
{
    auto current = 0;
    auto deeper  = true;
    while (deeper)
    {
        deeper = false;
        for (auto child : this->_nodes[current].children)
        {
            if (this->holds(this->_nodes[child]))
            {
                current = child;
                deeper  = true;
                break;
            }
        }
    }

    return current;
}

int activity::add(lua_State* L, int index, const std::string& prefix)
{
    auto id = static_cast<int>(this->_nodes.size());
    this->_nodes.emplace_back();

    lua_getfield(L, index, "name");
    auto name = value::read(L, -1).text;
    lua_pop(L, 1);
    this->_nodes[id].name = name;
    this->_nodes[id].path = prefix.empty() ? name : prefix + "/" + name;

    lua_getfield(L, index, "when");
    if (lua_istable(L, -1))
    {
        auto sets  = static_cast<int>(lua_rawlen(L, -1));
        auto count = sets > 0 ? sets : 1;
        for (auto i = 1; i <= count; i++)
        {
            if (sets > 0)
                lua_rawgeti(L, -1, i);
            else
                lua_pushvalue(L, -1);

            auto terms = std::vector<term>{};
            lua_pushnil(L);
            while (lua_next(L, -2) != 0)
            {
                if (lua_type(L, -2) == LUA_TSTRING)
                    terms.push_back(term{lua_tostring(L, -2), value::read(L, -1)});

                lua_pop(L, 1);
            }

            lua_pop(L, 1);
            this->_nodes[id].when.push_back(std::move(terms));
        }
    }

    lua_pop(L, 1);

    auto path     = this->_nodes[id].path;
    auto children = static_cast<int>(lua_rawlen(L, index));
    for (auto i = 1; i <= children; i++)
    {
        lua_rawgeti(L, index, i);
        auto child = this->add(L, lua_gettop(L), id == 0 ? std::string{} : path);
        lua_pop(L, 1);
        this->_nodes[id].children.push_back(child);
    }

    return id;
}

bool activity::set(const std::string& name, const value& fresh)
{
    if (this->get(name) == fresh)
        return false;

    if (fresh.type == value::kind::NONE)
        this->_facts.erase(name);
    else
        this->_facts[name] = fresh;

    auto listed = false;
    for (const auto& changed : this->_changed)
    {
        if (changed == name)
            listed = true;
    }

    if (listed == false)
        this->_changed.push_back(name);

    this->_dirty = true;
    return true;
}

const activity::value& activity::get(const std::string& name) const
{
    static const auto NONE  = value{};
    auto              found = this->_facts.find(name);
    return found == this->_facts.end() ? NONE : found->second;
}

std::string activity::why()
{
    auto result = std::string{};
    for (const auto& name : this->_changed)
    {
        if (result.empty() == false)
            result += " ";

        result += name + "=" + this->get(name).print();
    }

    this->_changed.clear();
    return result;
}

int activity::builtin_activity(lua_State* L)
{
    luaL_checktype(L, 1, LUA_TTABLE);

    auto created = new (lua_newuserdata(L, sizeof(activity))) activity();
    luaL_setmetatable(L, activity::METATABLE);
    created->add(L, 1, std::string{});
    return 1;
}

int activity::builtin_activity_gc(lua_State* L)
{
    static_cast<activity*>(luaL_checkudata(L, 1, activity::METATABLE))->~activity();
    return 0;
}

int activity::builtin_fact(lua_State* L)
{
    auto self = static_cast<activity*>(lua_touserdata(L, 1));
    lua_pushboolean(L, self->set(lua_tostring(L, 2), value::read(L, 3)));
    return 1;
}

int activity::builtin_read(lua_State* L)
{
    auto self = static_cast<activity*>(lua_touserdata(L, 1));
    self->get(lua_tostring(L, 2)).push(L);
    return 1;
}

int activity::builtin_node(lua_State* L)
{
    auto self = static_cast<activity*>(lua_touserdata(L, 1));
    if (self->_current == NOWHERE)
    {
        lua_pushnil(L);
        lua_pushboolean(L, 0);
    }
    else
    {
        const auto& node = self->_nodes[self->_current];
        lua_pushlstring(L, node.path.data(), node.path.size());
        lua_pushboolean(L, node.children.empty());
    }

    return 2;
}

int activity::builtin_settle(lua_State* L)
{
    auto self   = static_cast<activity*>(lua_touserdata(L, 1));
    auto hooked = lua_isfunction(L, 2);
    auto limit  = static_cast<int>(self->_nodes.size());
    auto rounds = 0;
    auto stable = true;
    while (self->_dirty && stable)
    {
        self->_dirty = false;

        auto next = self->descend();
        if (next == self->_current)
        {
            self->_changed.clear();
        }
        else if (rounds == limit)
        {
            stable = false;
        }
        else
        {
            auto from      = self->_current;
            self->_current = next;
            rounds++;
            if (hooked)
            {
                lua_pushvalue(L, 2);
                lua_pushlstring(L, self->_nodes[next].path.data(), self->_nodes[next].path.size());
                if (from == NOWHERE)
                    lua_pushnil(L);
                else
                    lua_pushlstring(L, self->_nodes[from].path.data(), self->_nodes[from].path.size());

                {
                    auto why = self->why();
                    lua_pushlstring(L, why.data(), why.size());
                }

                lua_call(L, 3, 0);
            }
            else
            {
                self->_changed.clear();
            }
        }
    }

    lua_pushinteger(L, rounds);
    lua_pushboolean(L, stable);
    return 2;
}
