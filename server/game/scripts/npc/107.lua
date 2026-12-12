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
        me:dialog(npc, text('SCRIPT_NPC_107_2229FEFB'), { prev = false, next = false })
        return
    end

    local sel, lb = me:list(npc, text('SCRIPT_NPC_107_3695D15F'),
        { '예, 실은...' }, { prev = true })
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
        me:dialog(npc, text('SCRIPT_NPC_107_CCD50D26'), { prev = false, next = false })
        return
    end
    if code == enum.exchange_result.LACK_CAPACITY then
        me:dialog(npc, text('SCRIPT_NPC_107_F224C0B8'), { prev = false, next = false })
        return
    end
    q:step(3)
    me:push_achievement(39, text('SCRIPT_NPC_107_55B3C506'), 7, 2)
end

local function dojaeyoung_herb_start(me, npc)
    ::NPC_107_0020::
    local btn = me:dialog(npc,
        '안녕하세요 ' .. me:name() .. '님. 도삭산을 탐험하고 계시군요, 도삭산은 마법에 걸린 곳이라는 소문이있는데, 그 말처럼 이상한 여러가지 현상들이 일어나는 곳이랍니다.',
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
    local sel, lb = me:list(npc, text('SCRIPT_NPC_107_AF054B69'),
        { '제가 구해드리겠습니다.', '그렇군요..' }, { prev = false })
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
    me:push_achievement(9, text('SCRIPT_NPC_107_306CEC15'), 7, 1)
    ::NPC_107_0025::
    btn = me:dialog(npc, text('SCRIPT_NPC_107_E2C0E74C', me:name()), { prev = false, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return
    end
    ::NPC_107_0026::
    btn = me:dialog(npc,
        text('SCRIPT_NPC_107_079EC100'),
        { prev = true, next = false })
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
        me:dialog(npc, text('SCRIPT_NPC_107_4AF37B31'),
            { prev = false, next = false })
        return
    end
    local btn = me:dialog(npc, text('SCRIPT_NPC_107_7FCDD486'), { prev = false, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return
    end
    local code = me:exchange({ ['item'] = { ['약초가지'] = 1, ['약초잎사귀'] = 5 } },
        { ['item'] = { ['강철의구두'] = 1 } }
    )
    if code == enum.exchange_result.LACK_COST then
        me:dialog(npc, text('SCRIPT_NPC_107_4AF37B31'),
            { prev = false, next = false })
        return
    end
    if code == enum.exchange_result.LACK_CAPACITY then
        me:dialog(npc, text('SCRIPT_NPC_107_563BB44E'), { prev = false, next = false })
        return
    end
    q:step(2)
    me:push_achievement(9, text('SCRIPT_NPC_107_21A52FAE'), 7, 1)
    me:dialog(npc, text('SCRIPT_NPC_107_BB25C9CE'), { prev = false, next = false })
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
        local options = { '황비연 퀘스트' }
        local hwangbiyeon = me:quest(quest.QUEST_HWANGBIYEON)
        local herb = me:quest(quest.QUEST_DOJAEYOUNG_HERB)
        if herb ~= nil or (hwangbiyeon ~= nil and hwangbiyeon:step() >= 2) then
            table.insert(options, '약초 퀘스트')
        end

        local selected = me:list(npc, text('SCRIPT_NPC_107_B4DE106F'), options)
        if selected == nil then
            return
        end

        local choice = options[selected]
        if choice == '황비연 퀘스트' then
            dojaeyoung_nobidocument(me, npc)
        elseif choice == '약초 퀘스트' then
            dojaeyoung_herb_quest(me, npc)
        end
    end
}
