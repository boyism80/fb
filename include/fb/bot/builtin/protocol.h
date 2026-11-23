#ifndef FB_BOT_BUILTIN_PROTOCOL_H
#define FB_BOT_BUILTIN_PROTOCOL_H

struct lua_State;

namespace fb::bot::builtin {

struct protocol
{
    static int builtin_open(lua_State* L);
    static int builtin_open_response(lua_State* L);
};

} // namespace fb::bot::builtin

#endif // FB_BOT_BUILTIN_PROTOCOL_H
