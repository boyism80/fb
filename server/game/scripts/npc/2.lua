-- npc: 랑구륜
local quest = require('lib.quest')
local enum = require('lib.enum')

local function ranggyuryun_palgu(me, npc)
    local EIGHT_TRIGRAMS = { '건괘', '곤괘', '진괘', '감괘', '리괘', '태괘', '선괘', '간괘' }
    local btn, sel

    ::NPC_2_0001::
    btn = me:dialog(npc, text('SCRIPT_NPC_2_7DB2C3B1'), { prev = false, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return
    end
    ::NPC_2_0010::
    btn = me:dialog(npc, text('SCRIPT_NPC_2_712CD9EF'), { prev = true, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return
    end
    if btn == DIALOG_RESULT.PREV then
        goto NPC_2_0001
    end
    sel = me:list(npc, text('SCRIPT_NPC_2_0C7E8A43'), { text('MESSAGE_YES_CASUAL'), text('SCRIPT_NPC_2_D3F4EC23') })
    if sel == nil then
        return
    end
    if sel == 2 then
        me:dialog(npc, text('SCRIPT_NPC_2_DCFA4ABB'), { prev = false, next = false })
        return
    end
    if sel ~= 1 then
        return
    end
    local materials = {}
    for i = 1, 8 do
        materials[EIGHT_TRIGRAMS[i]] = 1
    end
    if not me:has_items(materials) then
        me:dialog(npc, text('SCRIPT_NPC_2_54D46225'), { prev = false, next = false })
        return
    end
    ::NPC_2_0020::
    btn = me:dialog(npc, text('SCRIPT_NPC_2_F1225775'), { prev = true, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return
    end
    if btn == DIALOG_RESULT.PREV then
        goto NPC_2_0010
    end
    ::NPC_2_0021::
    btn = me:dialog(npc, text('SCRIPT_NPC_2_3F58A4C3'), { prev = false, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return
    end
    local code = me:exchange({ ['item'] = materials },
        { ['item'] = { ['팔괘'] = 1 } }
    )
    if code == enum.exchange_result.LACK_COST then
        me:dialog(npc, text('SCRIPT_NPC_2_D91CC76A'), { prev = false, next = false })
        return
    end
    if code == enum.exchange_result.LACK_CAPACITY then
        me:dialog(npc, text('SCRIPT_NPC_2_0A9A4098'), { prev = false, next = false })
        return
    end
end

local function ranggyuryun_pure_water(me, npc)
    local ACHIEVEMENT_CLEAR = 23
    local q = me:quest(quest.QUEST_CLEAR_SHIELD)
    local btn, sel

    if q == nil or (q:step() ~= 1 and q:step() ~= 2) then
        me:dialog(npc, text('SCRIPT_NPC_2_0E8D3A00'), { prev = false, next = false })
        return
    end

    if q:step() == 1 then
        sel = me:list(npc, ' ', { text('SCRIPT_NPC_2_192C16FE') })
        if sel == nil or sel ~= 1 then return end
        sel = me:list(npc, text('SCRIPT_NPC_2_EF78CCD2'), { text('SCRIPT_NPC_2_DEA559FE') })
        if sel == nil or sel ~= 1 then return end
        sel = me:list(npc, text('SCRIPT_NPC_2_D2F8727A'), { text('SCRIPT_NPC_2_8695F51E'), text('SCRIPT_NPC_2_671122DF') })
        if sel == nil or sel ~= 1 then return end
        q:step(2)
        me:push_achievement(ACHIEVEMENT_CLEAR, text('SCRIPT_NPC_2_7682C3C8'), 7, 1)
        me:dialog(npc, text('SCRIPT_NPC_2_AB14499B'), { prev = false, next = false })
        return
    end

    if q:step() == 2 then
        local materials = { ['홍옥'] = 3 }
        if not me:has_items(materials) then
            me:dialog(npc, text('SCRIPT_NPC_2_BB4B9828'), { prev = false, next = false })
            return
        end
        btn = me:dialog(npc, text('SCRIPT_NPC_2_4E046144'), { prev = false, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        local code = me:exchange({ ['item'] = materials },
            { ['item'] = { ['정화비서'] = 1 } }
        )
        if code == enum.exchange_result.LACK_COST then
            me:dialog(npc, text('SCRIPT_NPC_2_BB4B9828'), { prev = false, next = false })
            return
        end
        if code == enum.exchange_result.LACK_CAPACITY then
            me:dialog(npc, text('SCRIPT_NPC_2_43EC8614'), { prev = false, next = false })
            return
        end
        q:step(3)
        me:push_achievement(ACHIEVEMENT_CLEAR, text('SCRIPT_NPC_2_852DE34E'), 7, 1)
        ::NPC_2_0030::
        btn = me:dialog(npc, text('SCRIPT_NPC_2_B666BA5D'), { prev = false, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        btn = me:dialog(npc, text('SCRIPT_NPC_2_EE11A1D5'), { prev = false, next = false })
        return
    end
end

local function ranggyuryun_golden_amber(me, npc)
    local btn = me:dialog(npc, text('SCRIPT_NPC_2_7E35ECB0'), { prev = false, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return
    end
    if not me:has_items('황금호박별', 1) then
        me:dialog(npc, text('SCRIPT_NPC_2_37EDE38E'), { prev = false, next = false })
    end
end

return {
    on_click = function(me, npc)
        local sel, btn = me:pursuit(npc, '안녕하세요. 어떻게 오셨나요?', { '팔괘', '순수한물', '황금호박무기만들기' })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        if sel == 1 then
            ranggyuryun_palgu(me, npc)
            return
        end
        if sel == 2 then
            ranggyuryun_pure_water(me, npc)
            return
        end
        if sel == 3 then
            ranggyuryun_golden_amber(me, npc)
        end
    end
}
