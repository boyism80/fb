-- npc: 도재영
local quest = require('lib.quest')
local enum = require('lib.enum')

local function dojaeyoung_nobidocument(me, npc)
    ::NPC_107_0000::
    local selected = me:list(npc, text('SCRIPT_NPC_107_70C84A7B'), { text('SCRIPT_NPC_107_340FF5A6'), text('SCRIPT_NPC_107_49DAA39A') })
    if selected == nil then
        return
    end

    if selected == 2 then
        return
    end

    local q = me:quest(quest.QUEST_HWANGBIYEON)
    if q == nil then
        me:dialog(npc, text('SCRIPT_NPC_107_125A4AA2'), { prev = false, next = false })
        return
    end
    if q:step() ~= 2 then
        me:dialog(npc, text('SCRIPT_NPC_107_125A4AA2'), { prev = false, next = false })
        return
    end
    if not me:has_items('노비문서', 1) then
        me:dialog(npc, text('SCRIPT_NPC_107_24319C26', id2item(20252):name()), { prev = false, next = false })
        return
    end

    local sel, lb = me:list(npc, text('SCRIPT_NPC_107_3695D15F'),
        { text('SCRIPT_NPC_107_9FFB9D71') }, { prev = true })
    if lb == DIALOG_RESULT.PREV then
        goto NPC_107_0000
    end
    if lb == DIALOG_RESULT.QUIT or sel ~= 1 then
        return
    end
    ::NPC_107_0001::
    local btn = me:dialog(npc,
        text('SCRIPT_NPC_107_DA4127E5'),
        { prev = false, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return
    end
    ::NPC_107_0010::
    btn = me:dialog(npc, text('SCRIPT_NPC_107_CFFA7210'),
        { prev = true, next = true })
    if btn == DIALOG_RESULT.PREV then
        goto NPC_107_0001
    end
    if btn == DIALOG_RESULT.QUIT then
        return
    end
    sel, lb = me:list(npc, text('SCRIPT_NPC_107_BAB7D7AC'), { '.....' }, { prev = false })
    if lb == DIALOG_RESULT.QUIT or sel ~= 1 then
        return
    end
    ::NPC_107_0011::
    btn = me:dialog(npc, text('SCRIPT_NPC_107_272A4314'), { prev = true, next = true })
    if btn == DIALOG_RESULT.PREV then
        goto NPC_107_0010
    end
    if btn == DIALOG_RESULT.QUIT then
        return
    end
    ::NPC_107_0012::
    btn = me:dialog(npc,
        text('SCRIPT_NPC_107_843E1236'),
        { prev = false, next = true })
    if btn == DIALOG_RESULT.PREV then
        goto NPC_107_0011
    end
    if btn == DIALOG_RESULT.QUIT then
        return
    end
    local code = me:exchange({ ['item'] = { ['노비문서'] = 1 } },
        { ['item'] = { ['보패'] = 1 } }
    )
    if code == enum.exchange_result.LACK_COST then
        me:dialog(npc, text('SCRIPT_NPC_107_15C898CC', id2item(20252):name()), { prev = false, next = false })
        return
    end
    if code == enum.exchange_result.LACK_CAPACITY then
        me:dialog(npc, text('SCRIPT_NPC_107_F224C0B8'), { prev = false, next = false })
        return
    end
    q:step(3)
    me:push_achievement(39, text('SCRIPT_NPC_107_E5F9DA48', id2npc(232):name()), 7, 2)
end

local function dojaeyoung_herb_start(me, npc)
    ::NPC_107_0020::
    local btn = me:dialog(npc,
        text('SCRIPT_NPC_107_1F668A31', me:name(), text('MAP_NAME_976'), text('MAP_NAME_976')),
        { prev = false, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return
    end
    ::NPC_107_0021::
    btn = me:dialog(npc, text('SCRIPT_NPC_107_7F9C881A'), { prev = true, next = true })
    if btn == DIALOG_RESULT.PREV then
        goto NPC_107_0020
    end
    if btn == DIALOG_RESULT.QUIT then
        return
    end
    ::NPC_107_0022::
    local sel, lb = me:list(npc, text('SCRIPT_NPC_107_CD72F2AD', text('MAP_NAME_976')),
        { text('SCRIPT_NPC_107_7E0E4AE6'), text('SCRIPT_NPC_107_D0804220') }, { prev = false })
    if lb == DIALOG_RESULT.QUIT then
        return
    end
    if lb == DIALOG_RESULT.PREV then
        goto NPC_107_0021
    end
    if sel == 2 then
        me:dialog(npc, text('SCRIPT_NPC_107_BB3EA297'), { prev = false, next = false })
        return
    end
    if sel ~= 1 then
        return
    end
    local q = me:start_quest(quest.QUEST_DOJAEYOUNG_HERB)
    if q == nil then
        me:dialog(npc, text('SCRIPT_LIB_QUEST_C6060FF7'), { prev = false, next = false })
        return
    end
    q:step(1)
    me:push_achievement(9, text('SCRIPT_NPC_107_96C2C521', id2npc(107):name()), 7, 1)
    ::NPC_107_0025::
    btn = me:dialog(npc, text('SCRIPT_NPC_107_E2C0E74C', me:name()), { prev = false, next = true, wide = true })
    if btn == DIALOG_RESULT.QUIT then
        return
    end
    ::NPC_107_0026::
    btn = me:dialog(npc,
        text('SCRIPT_NPC_107_7DCADDF8', text('MAP_NAME_976'), id2item(10187):name(), id2item(10186):name()),
        { prev = true, next = false, wide = true })
    if btn == DIALOG_RESULT.PREV then
        goto NPC_107_0025
    end
end

local function dojaeyoung_herb_turnin(me, npc)
    local q = me:quest(quest.QUEST_DOJAEYOUNG_HERB)
    if q == nil or q:step() ~= 1 then
        return
    end
    if not me:has_items({ ['약초잎사귀'] = 5, ['약초가지'] = 1 }) then
        me:dialog(npc, text('SCRIPT_NPC_107_52CD2746', id2item(10187):name(), id2item(10186):name()),
            { prev = false, next = false })
        return
    end
    local btn = me:dialog(npc, text('SCRIPT_NPC_107_BBBD5FFA', id2item(10187):name(), id2item(10186):name()), { prev = false, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return
    end
    local code = me:exchange({ ['item'] = { ['약초가지'] = 1, ['약초잎사귀'] = 5 } },
        { ['item'] = { ['강철의구두'] = 1 } }
    )
    if code == enum.exchange_result.LACK_COST then
        me:dialog(npc, text('SCRIPT_NPC_107_52CD2746', id2item(10187):name(), id2item(10186):name()),
            { prev = false, next = false })
        return
    end
    if code == enum.exchange_result.LACK_CAPACITY then
        me:dialog(npc, text('SCRIPT_NPC_107_51EBE817', id2item(2122):name()), { prev = false, next = false })
        return
    end
    q:step(2)
    me:push_achievement(9, text('SCRIPT_NPC_107_29F858FC', text('MAP_NAME_976')), 7, 1)
    me:dialog(npc, text('SCRIPT_NPC_107_BA777FA2', id2item(2122):name(), text('MAP_NAME_976')), { prev = false, next = false })
end

local function dojaeyoung_herb_quest(me, npc)
    local q = me:quest(quest.QUEST_DOJAEYOUNG_HERB)

    if q == nil then
        dojaeyoung_herb_start(me, npc)
        return
    end
    if q:step() == 0 then
        dojaeyoung_herb_start(me, npc)
        return
    end
    if q:step() == 1 then
        dojaeyoung_herb_turnin(me, npc)
        return
    end
    me:dialog(npc, text('SCRIPT_NPC_107_3E1DADB5'), { prev = false, next = false })
end

return {
    on_click = function(me, npc)
        local options = { text('SCRIPT_NPC_107_0EB7C978') }
        local hwangbiyeon = me:quest(quest.QUEST_HWANGBIYEON)
        local herb = me:quest(quest.QUEST_DOJAEYOUNG_HERB)
        if herb ~= nil or (hwangbiyeon ~= nil and hwangbiyeon:step() >= 2) then
            table.insert(options, text('SCRIPT_NPC_107_1980DB6E'))
        end

        local selected = me:list(npc, text('SCRIPT_NPC_107_B4DE106F'), options)
        if selected == nil then
            return
        end

        local choice = options[selected]
        if choice == text('SCRIPT_NPC_107_0EB7C978') then
            dojaeyoung_nobidocument(me, npc)
        elseif choice == text('SCRIPT_NPC_107_1980DB6E') then
            dojaeyoung_herb_quest(me, npc)
        end
    end
}
