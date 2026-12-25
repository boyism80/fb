-- npc: 도깨비NPC
local enum = require('lib.enum')
local TICKET_NAME = "교환권"
local TICKET_COUNT = 10
local REWARDS = {
    "가시철단도",
    "환두대도",
    "대마령봉",
    "삼촉현창",
}

local function do_exchange(me, npc, reward_name)
    local code = me:exchange({ ['item'] = { [TICKET_NAME] = TICKET_COUNT } },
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
        local sel, btn = me:list(npc, text('SCRIPT_NPC_345_20BB034F'), {
            text('SCRIPT_NPC_346_EED8902A', id2item(75):name()),
            text('SCRIPT_NPC_346_EED8902A', id2item(40):name()),
            text('SCRIPT_NPC_346_EED8902A', id2item(48):name()),
            text('SCRIPT_NPC_346_EED8902A', id2item(51):name()),
        }, { prev = false })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        if sel == nil or sel < 1 or sel > #REWARDS then
            return
        end
        do_exchange(me, npc, REWARDS[sel])
    end
}
