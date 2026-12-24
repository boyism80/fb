#ifndef FB_GAME_BUILTIN_MAP_H
#define FB_GAME_BUILTIN_MAP_H

#include <fb/game/map.h>

namespace fb::game::builtin {

struct map
{
    static int builtin_eq(lua_State* L);
    static int builtin_model(lua_State* L);
    static int builtin_id(lua_State* L);
    static int builtin_active(lua_State* L);
    static int builtin_width(lua_State* L);
    static int builtin_height(lua_State* L);
    static int builtin_area(lua_State* L);
    static int builtin_objects(lua_State* L);
    static int builtin_nears(lua_State* L);
    static int builtin_movable(lua_State* L);
    static int builtin_door(lua_State* L);
    static int builtin_doors(lua_State* L);
    static int builtin_contains(lua_State* L);
    static int builtin_belows(lua_State* L);
    static int builtin_tile(lua_State* L);
    static int builtin_at(lua_State* L);
    static int builtin_block(lua_State* L);
    static int builtin_bulk_update(lua_State* L);
    static int builtin_instance(lua_State* L);
    static int builtin_slot(lua_State* L);
    static int builtin_clone(lua_State* L);
    static int builtin_destroy(lua_State* L);
    static int builtin_kick(lua_State* L);
    static int builtin_set_timer(lua_State* L);
    static int builtin_cancel_timer(lua_State* L);
    static int builtin_timer(lua_State* L);
    static int builtin_spawn_mob(lua_State* L);
    static int builtin_spawnable_summon(lua_State* L);
    static int builtin_mkitem(lua_State* L);
    static int builtin_config(lua_State* L);
};

} // namespace fb::game::builtin

#endif // FB_GAME_BUILTIN_MAP_H
