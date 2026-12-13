-- npc: 용궁NPC
local enum = require('lib.enum')
local TICKET_NAME = "교환권"

local REWARDS = {
    { count = 25, name = "인어반지", label = text('SCRIPT_NPC_350_52D1BAC8', id2item(1674):name()) },
    { count = 50, name = "진주반지", label = text('SCRIPT_NPC_350_7D134C11', id2item(1676):name()) },
    { count = 100, name = "주홍투구", label = text('SCRIPT_NPC_350_4A4C1ED8', id2item(1339):name()) },
    { count = 1250, name = "정화의방패", label = text('SCRIPT_NPC_350_606AB1ED', id2item(1015):name()) },
    { count = 1500, name = "용왕의반지", label = text('SCRIPT_NPC_350_D527C55E', id2item(1675):name()) },
    { count = 2000, name = "용왕의투구", label = text('SCRIPT_NPC_350_7EA1021C', id2item(1338):name()) },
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
        me:dialog(npc, text('SCRIPT_NPC_348_93A0DC7E', name2item(reward_name):name()),
            { prev = false, next = false })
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
        local sel, btn = me:list(npc, text('SCRIPT_NPC_345_20BB034F'), labels, { prev = false })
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
