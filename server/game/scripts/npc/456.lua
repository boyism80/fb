-- npc: 사냥이벤트도우미
local server = require('lib.server')

local function hunt_event_open()
    local dt = datetime()
    local hour_ok = (dt.hour == nil or dt.hour == 20)
    return dt.month == 2 and (dt.day == 4 or dt.day == 5 or dt.day == 6) and hour_ok
end

local function run_hunt_event_entry(me, npc)
    local btn = me:dialog(npc, text('SCRIPT_NPC_456_7536A3D7', text('MAP_NAME_14401')), { prev = false, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return
    end
    btn = me:dialog(npc, text('SCRIPT_NPC_456_2DB6F2E0'), { prev = false, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return
    end
    btn = me:dialog(npc, text('SCRIPT_NPC_456_311F2FA6'), { prev = false, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return
    end

    local sel, list_btn = me:list(npc, text('SCRIPT_NPC_456_BDFA0A32', text('MAP_NAME_14401'), id2item(4000):name()), { text('MESSAGE_YES'), text('MESSAGE_NO') }, { prev = false })
    if list_btn == DIALOG_RESULT.QUIT then
        return
    end
    if sel == 2 then
        me:dialog(npc, text('SCRIPT_NPC_339_56B5F46A'), { prev = false, next = false })
        return
    end

    if not me:has_items("노란비서", 1) then
        me:dialog(npc, text('SCRIPT_NPC_338_181E6719', id2item(4000):name()), { prev = false, next = false })
        return
    end
    local event_map = id2map(14405)
    local fallback = id2map(14)
    if event_map == nil and fallback == nil then
        me:dialog(npc, text('SCRIPT_NPC_338_1562EA1A'), { prev = false, next = false })
        return
    end
    if me:role() < ROLE.ADMIN and not hunt_event_open() then
        me:dialog(npc, text('SCRIPT_NPC_456_F09E40B3'), { prev = false, next = false })
        return
    end
    local cost = server.item_cost('scripts/npc/456.lua', "노란비서")
    if event_map ~= nil then
        me:map(event_map, math.random(2, 199), math.random(2, 199), cost)
    else
        me:map(fallback, math.random(70, 80), math.random(138, 145), cost)
    end
end

local function run_hunt_event_admin(me, npc)
    run_hunt_event_entry(me, npc)
end

local function run_hunt_event_user(me, npc)
    if not hunt_event_open() then
        me:dialog(npc, text('SCRIPT_NPC_456_F09E40B3'), { prev = false, next = false })
        return
    end
    if me:level() < 99 then
        me:dialog(npc, text('SCRIPT_NPC_456_3FC35F1E'), { prev = false, next = false })
        return
    end
    run_hunt_event_entry(me, npc)
end

return {
    on_click = function(me, npc)
        local is_admin = (me:role() >= ROLE.ADMIN)
        if is_admin then
            run_hunt_event_admin(me, npc)
        else
            run_hunt_event_user(me, npc)
        end
    end,

    on_before_warp = function(me, name, count, delete_type)
        return server.pay_item(me, name, count, delete_type)
    end,
}
