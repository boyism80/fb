-- npc: 화원왕
local quest = require('lib.quest')
local enum = require('lib.enum')
local function do_sub9_receive_wine(me, npc)
    if not me:has_items("특제원숭이술", 1) then
        me:dialog(npc, text('SCRIPT_NPC_469_0A9E002A', id2item(12094):name()), { prev = false, next = false })
        return true
    end
    local b = me:dialog(npc, text('SCRIPT_NPC_469_AE2D7C5A', id2npc(471):name()),
        { prev = false, next = true })
    if b == DIALOG_RESULT.QUIT then
        return false
    end
    b = me:dialog(npc, text('SCRIPT_NPC_469_24840B0E'),
        { prev = true, next = true })
    if b == DIALOG_RESULT.PREV or b == DIALOG_RESULT.QUIT then
        return false
    end
    if not me:rmitem("특제원숭이술", 1, ITEM_DELETE_TYPE.GIVE) then
        me:dialog(npc, text('SCRIPT_NPC_463_11DE086F'), { prev = false, next = false })
        return true
    end
    local q9 = me:quest(quest.QUEST_SKULL_NECKLACE_9)
    if q9 then
        q9:step(2)
    end
    return true
end

local function do_sub7_start(me, npc)
    ::NPC_469_0006::
    local sel, btn = me:list(npc, text('SCRIPT_NPC_463_B50887B4'), { text('SCRIPT_NPC_463_EDA067AF'), text('SCRIPT_NPC_463_39CB9FF7'), text('SCRIPT_NPC_463_7D066E2F') },
        { prev = false })
    if btn == DIALOG_RESULT.QUIT then
        return false
    end
    if sel == 1 then
        me:dialog(npc, text('SCRIPT_NPC_463_00364A74'), { prev = false, next = false })
        return true
    end
    if sel == 2 then
        me:dialog(npc, text('SCRIPT_NPC_463_53A4C430'), { prev = false, next = false })
        return true
    end
    sel, btn = me:list(npc, text('SCRIPT_NPC_463_85F5CE11'), { text('SCRIPT_NPC_463_0CB4F10A'), text('SCRIPT_NPC_463_14FE532B') }, { prev = true })
    if btn == DIALOG_RESULT.PREV then
        goto NPC_469_0006
    end
    if btn == DIALOG_RESULT.QUIT then
        return true
    end
    if sel ~= 1 then
        me:dialog(npc, text('SCRIPT_NPC_463_2A58BA5B'), { prev = false, next = false })
        return true
    end
    local b = me:dialog(npc, text('SCRIPT_NPC_469_FE8BECBE'), { prev = true, next = true })
    if b == DIALOG_RESULT.PREV or b == DIALOG_RESULT.QUIT then
        return false
    end
    b = me:dialog(npc, text('SCRIPT_NPC_469_C0663153'), { prev = true, next = true })
    if b == DIALOG_RESULT.PREV or b == DIALOG_RESULT.QUIT then
        return false
    end
    b = me:dialog(npc, text('SCRIPT_NPC_469_5372A239'), { prev = true, next = true })
    if b == DIALOG_RESULT.PREV or b == DIALOG_RESULT.QUIT then
        return false
    end
    if me:mkitem("아픈아기원숭이", 1) == nil then
        me:dialog(npc, text('SCRIPT_NPC_126_35B1EBEE'), { prev = false, next = false })
        return false
    end
    local q7 = me:quest(quest.QUEST_SKULL_NECKLACE_7)
    if q7 == nil then
        q7 = me:start_quest(quest.QUEST_SKULL_NECKLACE_7)
        if q7 == nil then
            return true
        end
    end
    if q7 then
        q7:step(1)
    end
    return true
end

local function do_sub7_complete(me, npc)
    if not me:has_items("건강한아기원숭이", 1) then
        me:dialog(npc, text('SCRIPT_NPC_469_C262C346', id2item(12091):name()), { prev = false, next = false })
        return true
    end
    local b = me:dialog(npc, text('SCRIPT_NPC_469_5E4FCFFF'), { prev = false, next = true })
    if b == DIALOG_RESULT.QUIT then
        return false
    end
    b = me:dialog(npc, text('SCRIPT_NPC_469_AFE38ED4'), { prev = true, next = true })
    if b == DIALOG_RESULT.PREV or b == DIALOG_RESULT.QUIT then
        return false
    end
    local code = me:exchange({ ['item'] = { ["건강한아기원숭이"] = 1 } },
        { ['item'] = { ["초코바나나"] = 1 } }
    )
    if code == enum.exchange_result.LACK_COST then
        me:dialog(npc, text('SCRIPT_NPC_463_11DE086F'), { prev = false, next = false })
        return true
    elseif code == enum.exchange_result.LACK_CAPACITY then
        me:dialog(npc, text('SCRIPT_NPC_469_51EBE817', id2item(3000):name()), { prev = false, next = false })
        return true
    end
    local q7 = me:quest(quest.QUEST_SKULL_NECKLACE_7)
    if q7 then
        q7:step(3)
    end
    return true
end

return {
    on_click = function(me, npc)
        local q9 = me:quest(quest.QUEST_SKULL_NECKLACE_9)
        local q7 = me:quest(quest.QUEST_SKULL_NECKLACE_7)

        if q9 and q9:step() == 1 then
            do_sub9_receive_wine(me, npc)
            return
        end

        if q7 == nil or q7:step() == 0 then
            if do_sub7_start(me, npc) then
                return
            end
            return
        end

        if q7:step() == 1 then
            me:dialog(npc, text('SCRIPT_NPC_469_AEA150D7'), { prev = false, next = false })
            return
        end

        if q7:step() == 2 then
            if do_sub7_complete(me, npc) then
                return
            end
            return
        end

        local main_q = me:quest(quest.QUEST_SKULL_NECKLACE)
        if main_q then
            local s = main_q:step()
            if s == 23 then
                ::NPC_469_0001::
                local b = me:dialog(npc, text('SCRIPT_NPC_469_3DEC71DD', id2npc(474):name()), { prev = false, next = true })
                if b == DIALOG_RESULT.QUIT then
                    return
                end
                ::NPC_469_0002::
                b = me:dialog(npc, text('SCRIPT_NPC_469_6A2C6AAE'),
                    { prev = true, next = true })
                if b == DIALOG_RESULT.QUIT then
                    return
                end
                if b == DIALOG_RESULT.PREV then
                    goto NPC_469_0001
                end
                ::NPC_469_0003::
                b = me:dialog(npc, text('SCRIPT_NPC_469_FD2D0D2A'),
                    { prev = true, next = true })
                if b == DIALOG_RESULT.QUIT then
                    return
                end
                if b == DIALOG_RESULT.PREV then
                    goto NPC_469_0002
                end
                ::NPC_469_0004::
                b = me:dialog(npc, text('SCRIPT_NPC_469_1B6F606F', id2item(14005):name()),
                    { prev = true, next = true })
                if b == DIALOG_RESULT.QUIT then
                    return
                end
                if b == DIALOG_RESULT.PREV then
                    goto NPC_469_0003
                end
                ::NPC_469_0005::
                b = me:dialog(npc, text('SCRIPT_NPC_469_A44F9223', id2npc(474):name()),
                    { prev = true, next = true })
                if b == DIALOG_RESULT.QUIT then
                    return
                end
                if b == DIALOG_RESULT.PREV then
                    goto NPC_469_0004
                end
                main_q:step(24)
                return
            end
            if s == 24 then
                me:dialog(npc, text('SCRIPT_NPC_469_A7E5C2DA', id2npc(474):name()), { prev = false, next = false })
                return
            end
            if s == 26 then
                if not me:has_items("마른갈대", 1) then
                    me:dialog(npc, text('SCRIPT_NPC_463_85631015', id2item(14005):name()), { prev = false, next = false })
                    return
                end
                local b = me:dialog(npc, text('SCRIPT_NPC_463_ABAC38D9'), { prev = false, next = true })
                if b == DIALOG_RESULT.QUIT then
                    return
                end
                if not me:rmitem("마른갈대", 1, ITEM_DELETE_TYPE.GIVE) then
                    me:dialog(npc, text('SCRIPT_NPC_463_11DE086F'), { prev = false, next = false })
                    return
                end
                main_q:step(27)
                return
            end
        end

        me:dialog(npc, text('SCRIPT_NPC_119_C2CE1EEB'), { prev = false, next = false })
    end
}
