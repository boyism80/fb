-- npc: 어전NPC
local enum = require('lib.enum')
local TICKET_NAME = "교환권"

local REWARDS = {
    { count = 100, name = "어전의칼", label = text('SCRIPT_NPC_349_4A4C1ED8', id2item(20056):name()) },
    { count = 50, name = "도깨비가죽", label = text('SCRIPT_NPC_349_7D134C11', id2item(20106):name()) },
    { count = 25, name = "하선녀의실타래", label = text('SCRIPT_NPC_349_52D1BAC8', id2item(20060):name()) },
    { count = 50, name = "불의수정", label = text('SCRIPT_NPC_349_7D134C11', id2item(20053):name()) },
    { count = 1500, name = "유성지의보패", label = text('SCRIPT_NPC_349_D527C55E', id2item(20055):name()) },
    { count = 2000, name = "해골왕의뼈", label = text('SCRIPT_NPC_349_7EA1021C', id2item(20054):name()) },
    { count = 20, name = "이가닌자의독", label = text('SCRIPT_NPC_349_86C374E0', id2item(20064):name()) },
    { count = 20, name = "이가닌자의보패", label = text('SCRIPT_NPC_349_86C374E0', id2item(20065):name()) },
    { count = 20, name = "흑룡철심", label = text('SCRIPT_NPC_349_86C374E0', id2item(20062):name()) },
    { count = 20, name = "수리검", label = text('SCRIPT_NPC_349_86C374E0', id2item(20061):name()) },
    { count = 20, name = "검조각", label = text('SCRIPT_NPC_349_86C374E0', id2item(20063):name()) },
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
