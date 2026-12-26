#ifndef FB_BOT_BUILTIN_BRAIN_H
#define FB_BOT_BUILTIN_BRAIN_H

#include <fb/bot/brain/brain.h>

#include <string>
#include <string_view>

struct lua_State;

namespace Json {
class Value;
}

namespace fb::bot::builtin {

struct brain
{
    static int builtin_state(lua_State* L);
    static int builtin_clock(lua_State* L);
    static int builtin_states(lua_State* L);
    static int builtin_progress(lua_State* L);
    static int builtin_npc(lua_State* L);
    static int builtin_ally(lua_State* L);
    static int builtin_active(lua_State* L);
    static int builtin_observe(lua_State* L);
    static int builtin_route(lua_State* L);
    static int builtin_reach(lua_State* L);
    static int builtin_yield(lua_State* L);
    static int builtin_warp_at(lua_State* L);
    static int builtin_untangle(lua_State* L);
    static int builtin_direct(lua_State* L);
    static int builtin_directed(lua_State* L);
    static int builtin_present(lua_State* L);
    static int builtin_presences(lua_State* L);
    static int builtin_seek(lua_State* L);
    static int builtin_seekers(lua_State* L);
    static int builtin_join(lua_State* L);
    static int builtin_settle(lua_State* L);
    static int builtin_forsake(lua_State* L);
    static int builtin_pact(lua_State* L);
    static int builtin_reserved(lua_State* L);
    static int builtin_region(lua_State* L);
    static int builtin_walk(lua_State* L);
    static int builtin_remember(lua_State* L);
    static int builtin_npcs(lua_State* L);
    static int builtin_talk(lua_State* L);
    static int builtin_death(lua_State* L);
    static int builtin_bury(lua_State* L);
    static int builtin_inventory(lua_State* L);
    static int builtin_loot(lua_State* L);
    static int builtin_sync(lua_State* L);
    static int builtin_watch(lua_State* L);
    static int builtin_items(lua_State* L);
    static int builtin_activities(lua_State* L);
    static int builtin_idle(lua_State* L);
    static int builtin_idling(lua_State* L);
    static int builtin_falls(lua_State* L);
    static int builtin_grid(lua_State* L);
    static int builtin_links(lua_State* L);
    static int builtin_steps(lua_State* L);
    static int builtin_worn(lua_State* L);
    static int builtin_mend(lua_State* L);
    static int builtin_item(lua_State* L);
    static int builtin_occupy(lua_State* L);
    static int builtin_demands(lua_State* L);
    static int builtin_post(lua_State* L);
    static int builtin_roster(lua_State* L);
    static int builtin_recall(lua_State* L);
    static int builtin_mobs(lua_State* L);
    static int builtin_prey(lua_State* L);
    static int builtin_herd(lua_State* L);
    static int builtin_hoard(lua_State* L);
    static int builtin_picked(lua_State* L);
    static int builtin_casting(lua_State* L);
    static int builtin_laid(lua_State* L);
    static int builtin_dealt(lua_State* L);
    static int builtin_occupied(lua_State* L);
    static int builtin_cast(lua_State* L);
    static int builtin_face(lua_State* L);
    static int builtin_step(lua_State* L);
    static int builtin_unlatch(lua_State* L);
    static int builtin_swing(lua_State* L);
    static int builtin_use(lua_State* L);
    static int builtin_jump(lua_State* L);
    static int builtin_leaps(lua_State* L);
    static int builtin_distances(lua_State* L);
    static int builtin_estimate(lua_State* L);

private:
    static fb::bot::brain::destination read_destination(lua_State* L, int index);
    static fb::bot::brain::detour      read_detour(lua_State* L, int index);
    static void                        push_mob(lua_State* L, const fb::model::mob& model);
};

} // namespace fb::bot::builtin

#endif
