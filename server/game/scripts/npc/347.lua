-- npc: 흉가NPC
local enum = require('lib.enum')
local TICKET_NAME = "교환권"

local REWARDS = {
    { count = 1, name = "녹호박", label = name2item("녹호박"):name() },
    { count = 1, name = "갈호박", label = name2item("갈호박"):name() },
    { count = 1, name = "자호박", label = name2item("자호박"):name() },
    { count = 1, name = "연갈호박", label = name2item("연갈호박"):name() },
    { count = 1, name = "연녹호박", label = name2item("연녹호박"):name() },
    { count = 1, name = "연자호박", label = name2item("연자호박"):name() },
    { count = 1, name = "연청호박", label = name2item("연청호박"):name() },
    { count = 1, name = "적호박", label = name2item("적호박"):name() },
    { count = 1, name = "청호박", label = name2item("청호박"):name() },
    { count = 10, name = "황금호박", label = text('SCRIPT_NPC_347_434FFA77', id2item(10053):name()) },
    { count = 1, name = "황호박", label = name2item("황호박"):name() },
    { count = 1, name = "회호박", label = name2item("회호박"):name() },
}

local function do_exchange(me, npc, need_count, reward_name)
    local code = me:exchange({ ['item'] = { [TICKET_NAME] = need_count } },
        { ['item'] = { [reward_name] = 1 } }
    )
    if code == enum.exchange_result.LACK_COST then
        me:dialog(npc, text('SCRIPT_NPC_345_754B39CA'), { prev = false, next = false })
        return false
    end
    if code == enum.exchange_result.LACK_CAPACITY then
        me:dialog(npc, text('SCRIPT_NPC_345_41956E2D', name2item(reward_name):name()), { prev = false, next = false })
        return false
    end
    me:dialog(npc, text('SCRIPT_NPC_345_802D3D56'), { prev = false, next = false })
    return true
end

return {
    on_click = function(me, npc)
        local labels = {}
        for i = 1, #REWARDS do
            labels[i] = REWARDS[i].label
        end
        local sel, btn = me:list(npc, text('SCRIPT_NPC_347_199CA435'), labels, { prev = false })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        if sel == nil or sel < 1 or sel > #REWARDS then
            return
        end
        local r = REWARDS[sel]
        do_exchange(me, npc, r.count, r.name)
    end
}
