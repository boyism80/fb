-- npc: 백호왕NPC
local enum = require('lib.enum')
local TICKET_NAME = "교환권"

local REWARDS = {
    { count = 2, name = "건괘", label = text('SCRIPT_NPC_348_38456C40') },
    { count = 2, name = "곤괘", label = text('SCRIPT_NPC_348_D06800A2') },
    { count = 3, name = "감괘", label = text('SCRIPT_NPC_348_800681E5') },
    { count = 3, name = "진괘", label = text('SCRIPT_NPC_348_D748FE58') },
    { count = 4, name = "리괘", label = text('SCRIPT_NPC_348_2E4F4BE0') },
    { count = 4, name = "선괘", label = text('SCRIPT_NPC_348_10F1ECA1') },
    { count = 4, name = "태괘", label = text('SCRIPT_NPC_348_B304F37A') },
    { count = 16, name = "간괘", label = text('SCRIPT_NPC_348_04058058') },
    { count = 10, name = "용의비늘", label = text('SCRIPT_NPC_348_434FFA77', id2item(20043):name()) },
}

local function do_exchange(me, npc, need_count, reward_name, reward_count)
    local code = me:exchange({ ['item'] = { [TICKET_NAME] = need_count } },
        { ['item'] = { [reward_name] = reward_count } }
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
        do_exchange(me, npc, r.count, r.name, r.count)
    end
}
