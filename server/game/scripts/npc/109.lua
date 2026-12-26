-- npc: 도재천
local quest = require('lib.quest')
local enum = require('lib.enum')

local DOCUMENTS = { 20217, 20218, 20219, 20220, 20221, 20222, 20223, 20224, 20225, 20226 }
local IMMORTAL_BOOK = 20134
local HERB_STEP_FLOOR_300_DONE = 7

local function lower_floors_done(me)
    local herb = me:quest(quest.QUEST_DOJAEYOUNG_HERB)
    if herb == nil or herb:step() < HERB_STEP_FLOOR_300_DONE then
        return false
    end

    for _, id in ipairs({ quest.QUEST_DOTAEYEON, quest.QUEST_WOOGAPUNG, quest.QUEST_HATAEHYUN, quest.QUEST_MOUNTAIN_GOD }) do
        local q = me:quest(id)
        if q == nil or not q:completed() then
            return false
        end
    end
    return true
end

local function has_all_documents(me)
    for _, id in ipairs(DOCUMENTS) do
        if me:item(id2item(id)) == nil then
            return false
        end
    end
    return true
end

local function above_floor_900(me, npc)
    ::NPC_109_0010::
    local btn = me:dialog(npc, text('SCRIPT_NPC_109_18431D50', text('MAP_NAME_976')), { prev = false, next = true, wide = true })
    if btn == DIALOG_RESULT.QUIT then
        return
    end

    ::NPC_109_0011::
    btn = me:dialog(npc, text('SCRIPT_NPC_109_88F0F7CA'), { prev = true, next = true, wide = true })
    if btn == DIALOG_RESULT.QUIT then
        return
    end
    if btn == DIALOG_RESULT.PREV then
        goto NPC_109_0010
    end

    ::NPC_109_0012::
    btn = me:dialog(npc, text('SCRIPT_NPC_109_D47DF084', text('MAP_NAME_976'), id2item(IMMORTAL_BOOK):name(), text('MAP_NAME_976')), { prev = true, next = true, wide = true })
    if btn == DIALOG_RESULT.QUIT then
        return
    end
    if btn == DIALOG_RESULT.PREV then
        goto NPC_109_0011
    end

    ::NPC_109_0013::
    btn = me:dialog(npc, text('SCRIPT_NPC_109_6766F012', text('MAP_NAME_976')), { prev = true, next = true, wide = true })
    if btn == DIALOG_RESULT.QUIT then
        return
    end
    if btn == DIALOG_RESULT.PREV then
        goto NPC_109_0012
    end

    ::NPC_109_0014::
    btn = me:dialog(npc, text('SCRIPT_NPC_109_8C1C4FB0'), { prev = true, next = true, wide = true })
    if btn == DIALOG_RESULT.QUIT then
        return
    end
    if btn == DIALOG_RESULT.PREV then
        goto NPC_109_0013
    end

    btn = me:dialog(npc, text('SCRIPT_NPC_109_70873EB7'), { prev = true, next = false, wide = true })
    if btn == DIALOG_RESULT.PREV then
        goto NPC_109_0014
    end
end

local function about_book(me, npc)
    local book_name = id2item(IMMORTAL_BOOK):name()

    ::NPC_109_0020::
    local btn = me:dialog(npc, text('SCRIPT_NPC_109_4C803CD9', text('MAP_NAME_976'), text('MAP_NAME_976')), { prev = false, next = true, wide = true })
    if btn == DIALOG_RESULT.QUIT then
        return
    end

    ::NPC_109_0021::
    btn = me:dialog(npc, text('SCRIPT_NPC_109_DD4A5558', book_name, book_name), { prev = true, next = true, wide = true })
    if btn == DIALOG_RESULT.QUIT then
        return
    end
    if btn == DIALOG_RESULT.PREV then
        goto NPC_109_0020
    end

    btn = me:dialog(npc, text('SCRIPT_NPC_109_28C9DF06', book_name, text('MAP_NAME_976')), { prev = true, next = false, wide = true })
    if btn == DIALOG_RESULT.PREV then
        goto NPC_109_0021
    end
end

local function restore_book(me, npc)
    local book = id2item(IMMORTAL_BOOK)
    local q = me:quest(quest.QUEST_DOJAECHUN)
    if q ~= nil and (q:completed() or (q:step() == 1 and me:item(book) ~= nil)) then
        me:dialog(npc, text('SCRIPT_NPC_109_2DADF3BF', text('MAP_NAME_976')), { prev = false, next = false })
        return
    end

    if not lower_floors_done(me) then
        me:dialog(npc, text('SCRIPT_NPC_109_7A23DE8B'), { prev = false, next = false })
        return
    end

    local btn = me:dialog(npc, text('SCRIPT_NPC_109_D8B85C5B'), { prev = false, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return
    end

    if not has_all_documents(me) then
        me:dialog(npc, text('SCRIPT_NPC_109_507F7CAA'), { prev = false, next = false })
        return
    end

    btn = me:dialog(npc, text('SCRIPT_NPC_109_43E1F61A'), { prev = false, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return
    end

    local sel = me:list(npc, text('SCRIPT_NPC_109_45C0EF42', book:name()), { text('SCRIPT_NPC_109_0F7EAFFC'), text('SCRIPT_NPC_109_C0BA9605') }, { prev = false })
    if sel == 2 then
        me:dialog(npc, text('SCRIPT_NPC_109_F29957F9', text('MAP_NAME_976')), { prev = false, next = false })
        return
    end
    if sel ~= 1 then
        return
    end

    ::NPC_109_0030::
    btn = me:dialog(npc, text('SCRIPT_NPC_109_95F8EB5F'), { prev = false, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return
    end

    btn = me:dialog(npc, text('SCRIPT_NPC_109_E876457D'), { prev = true, next = true, wide = true })
    if btn == DIALOG_RESULT.QUIT then
        return
    end
    if btn == DIALOG_RESULT.PREV then
        goto NPC_109_0030
    end

    q = me:start_quest(quest.QUEST_DOJAECHUN)
    if q == nil then
        me:dialog(npc, text('SCRIPT_LIB_QUEST_C6060FF7'), { prev = false, next = false })
        return
    end
    q:step(1)

    local documents = {}
    for _, id in ipairs(DOCUMENTS) do
        documents[id2item(id)] = 1
    end
    local code = me:exchange({ ['item'] = documents }, { ['item'] = { [book] = 1 } })
    if code == enum.exchange_result.LACK_CAPACITY then
        me:dialog(npc, text('SCRIPT_LIB_NPC_27BC3EB6', book:name()), { prev = false, next = false })
        return
    end
    if code ~= enum.exchange_result.OK then
        me:dialog(npc, text('SCRIPT_NPC_109_507F7CAA'), { prev = false, next = false })
        return
    end

    btn = me:dialog(book, text('SCRIPT_NPC_109_1400234A', book:name(), text('MAP_NAME_976')), { prev = false, next = true, wide = true })
    if btn == DIALOG_RESULT.QUIT then
        return
    end
    me:dialog(npc, text('SCRIPT_NPC_109_27AA6C16'), { prev = false, next = false })
end

return {
    on_click = function(me, npc)
        ::NPC_109_0001::
        local btn = me:dialog(npc, text('SCRIPT_NPC_109_806E92B0'), { prev = false, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end

        local sel, list_btn = me:list(npc, text('SCRIPT_NPC_109_D749D46A'), { text('SCRIPT_NPC_109_86D7A7C4'), text('SCRIPT_NPC_109_4F464219', id2item(IMMORTAL_BOOK):name()), text('SCRIPT_NPC_109_A03126B9') }, { prev = true })
        if list_btn == DIALOG_RESULT.PREV then
            goto NPC_109_0001
        end

        if sel == 1 then
            above_floor_900(me, npc)
        elseif sel == 2 then
            about_book(me, npc)
        elseif sel == 3 then
            restore_book(me, npc)
        end
    end
}
