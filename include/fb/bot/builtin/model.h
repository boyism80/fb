#ifndef FB_BOT_BUILTIN_MODEL_H
#define FB_BOT_BUILTIN_MODEL_H

struct lua_State;

namespace fb::bot::builtin {

struct model
{
    static int builtin_name2map(lua_State* L);
    static int builtin_id2map(lua_State* L);
    static int builtin_map_id(lua_State* L);
    static int builtin_map_name(lua_State* L);
    static int builtin_map_root(lua_State* L);
    static int builtin_map_revive(lua_State* L);
    static int builtin_promotions(lua_State* L);
    static int builtin_world_destination(lua_State* L);
    static int builtin_equipment_items(lua_State* L);
    static int builtin_recipes(lua_State* L);
    static int builtin_open(lua_State* L);
    static int builtin_text(lua_State* L);
};

} // namespace fb::bot::builtin

#endif // FB_BOT_BUILTIN_MODEL_H
