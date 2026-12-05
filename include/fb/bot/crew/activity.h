#ifndef __FB_BOT_CREW_ACTIVITY_H__
#define __FB_BOT_CREW_ACTIVITY_H__

extern "C"
{
#include <lua/lauxlib.h>
#include <lua/lua.h>
#include <lua/lualib.h>
}

#include <map>
#include <string>
#include <vector>

namespace fb::bot::crew {

class activity
{
public:
    static constexpr const char* METATABLE = "fb.bot.crew.activity";
    static constexpr int         NOWHERE   = -1;

    struct value
    {
        enum class kind
        {
            NONE,
            FLAG,
            NUMBER,
            TEXT
        };

        kind        type   = kind::NONE;
        double      number = 0;
        std::string text;

        bool        operator== (const value& other) const;
        std::string print() const;
        void        push(lua_State* L) const;

        static value read(lua_State* L, int index);
    };

    struct term
    {
        std::string fact;
        value       expected;
    };

    struct node
    {
        std::string                    name;
        std::string                    path;
        std::vector<int>               children;
        std::vector<std::vector<term>> when;
    };

private:
    std::vector<node>            _nodes;
    std::map<std::string, value> _facts;
    std::vector<std::string>     _changed;
    int                          _current = NOWHERE;
    bool                         _dirty   = true;

public:
    activity()  = default;
    ~activity() = default;

private:
    bool holds(const node& node) const;
    int  descend() const;

public:
    int          add(lua_State* L, int index, const std::string& prefix);
    bool         set(const std::string& name, const value& fresh);
    const value& get(const std::string& name) const;
    std::string  why();

public:
    static int builtin_activity(lua_State* L);
    static int builtin_activity_gc(lua_State* L);
    static int builtin_fact(lua_State* L);
    static int builtin_read(lua_State* L);
    static int builtin_node(lua_State* L);
    static int builtin_settle(lua_State* L);
};

} // namespace fb::bot::crew

#endif
