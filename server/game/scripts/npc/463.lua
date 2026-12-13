-- npc: 대원왕
local quest = require('lib.quest')
local enum = require('lib.enum')
local function do_sub7_cure(me, npc)
    if not me:has_items("아픈아기원숭이", 1) then
        me:dialog(npc, text('SCRIPT_NPC_463_0A9E002A', id2item(12090):name()), { prev = false, next = false })
        return true
    end
    local b = me:dialog(npc, text('SCRIPT_NPC_463_9D5D5D78'),
        { prev = false, next = true })
    if b == DIALOG_RESULT.QUIT then
        return false
    end
    b = me:dialog(npc, text('SCRIPT_NPC_463_665CAA4B', id2npc(463):name()), { prev = true, next = true })
    if b == DIALOG_RESULT.PREV then
        return false
    end
    if b == DIALOG_RESULT.QUIT or not b then
        return false
    end
    b = me:dialog(npc, text('SCRIPT_NPC_463_20837955'), { prev = true, next = true })
    if b == DIALOG_RESULT.PREV then
        return false
    end
    if b == DIALOG_RESULT.QUIT or not b then
        return false
    end
    local code = me:exchange({ ['item'] = { ["아픈아기원숭이"] = 1 } },
        { ['item'] = { ["건강한아기원숭이"] = 1 } }
    )
    if code == enum.exchange_result.LACK_COST then
        me:dialog(npc, text('SCRIPT_NPC_463_11DE086F'), { prev = false, next = false })
        return true
    elseif code == enum.exchange_result.LACK_CAPACITY then
        me:dialog(npc, text('SCRIPT_NPC_463_51EBE817', id2item(12091):name()), { prev = false, next = false })
        return true
    end
    local q7 = me:quest(quest.QUEST_SKULL_NECKLACE_7)
    if q7 then
        q7:step(2)
    end
    return true
end

local function do_sub1_start(me, npc)
    local b = me:dialog(npc, text('SCRIPT_NPC_463_F1D26922'), { prev = false, next = true })
    if b == DIALOG_RESULT.QUIT then
        return false
    end
    b = me:dialog(npc, text('SCRIPT_NPC_463_6B7C29DD'), { prev = true, next = true })
    if b == DIALOG_RESULT.PREV then
        return false
    end
    if b == DIALOG_RESULT.QUIT or not b then
        return false
    end
    ::NPC_463_0011::
    b = me:dialog(npc, text('SCRIPT_NPC_463_FCE64F13'), { prev = true, next = true })
    if b == DIALOG_RESULT.PREV then
        return false
    end
    if b == DIALOG_RESULT.QUIT or not b then
        return false
    end
    ::NPC_463_0012::
    local sel, btn = me:list(npc, text('SCRIPT_NPC_463_B50887B4'), { text('SCRIPT_NPC_463_EDA067AF'), text('SCRIPT_NPC_463_39CB9FF7'), text('SCRIPT_NPC_463_7D066E2F') },
        { prev = true })
    if btn == DIALOG_RESULT.PREV then
        goto NPC_463_0011
    end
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
        goto NPC_463_0012
    end
    if btn == DIALOG_RESULT.QUIT then
        return true
    end
    if sel ~= 1 then
        me:dialog(npc, text('SCRIPT_NPC_463_2A58BA5B'), { prev = false, next = false })
        return true
    end
    b = me:dialog(npc, text('SCRIPT_NPC_463_275B4106'), { prev = true, next = true })
    if b == DIALOG_RESULT.PREV then
        return false
    end
    if b == DIALOG_RESULT.QUIT or not b then
        return false
    end
    b = me:dialog(npc, text('SCRIPT_NPC_463_44B636C6'), { prev = true, next = true })
    if b == DIALOG_RESULT.PREV then
        return false
    end
    if b == DIALOG_RESULT.QUIT or not b then
        return false
    end
    b = me:dialog(npc, text('SCRIPT_NPC_463_74CFE29E'), { prev = true, next = true })
    if b == DIALOG_RESULT.PREV then
        return false
    end
    if b == DIALOG_RESULT.QUIT or not b then
        return false
    end
    local q1 = me:quest(quest.QUEST_SKULL_NECKLACE_1)
    if q1 == nil then
        q1 = me:start_quest(quest.QUEST_SKULL_NECKLACE_1)
        if q1 == nil then
            me:dialog(npc, text('SCRIPT_LIB_COMMAND_DA988D5F'), { prev = false, next = false })
            return true
        end
    end
    if q1 then
        q1:step(1)
    end
    return true
end

local function do_sub1_turnin(me, npc)
    if not me:has_items("깨끗한얼음", 1) then
        me:dialog(npc, text('SCRIPT_NPC_463_F8811AC8'), { prev = false, next = false })
        return true
    end
    local b = me:dialog(npc, text('SCRIPT_NPC_463_D1BBF89D'), { prev = false, next = true })
    if b == DIALOG_RESULT.QUIT then
        return false
    end
    b = me:dialog(npc, text('SCRIPT_NPC_463_81D2309D'), { prev = true, next = true })
    if b == DIALOG_RESULT.PREV then
        return false
    end
    if b == DIALOG_RESULT.QUIT or not b then
        return false
    end
    b = me:dialog(npc, text('SCRIPT_NPC_463_C606A0D0'), { prev = true, next = true })
    if b == DIALOG_RESULT.PREV then
        return false
    end
    if b == DIALOG_RESULT.QUIT or not b then
        return false
    end
    local code = me:exchange({ ['item'] = { ["깨끗한얼음"] = 1 } },
        { ['item'] = { ["오도독망고과편"] = 1 } }
    )
    if code == enum.exchange_result.LACK_COST then
        me:dialog(npc, text('SCRIPT_NPC_463_11DE086F'), { prev = false, next = false })
        return true
    elseif code == enum.exchange_result.LACK_CAPACITY then
        me:dialog(npc, text('SCRIPT_NPC_463_9EA56727', id2item(3061):name()), { prev = false, next = false })
        return true
    end
    local q1 = me:quest(quest.QUEST_SKULL_NECKLACE_1)
    if q1 then
        q1:step(2)
    end
    return true
end

return {
    on_click = function(me, npc)
        local q7 = me:quest(quest.QUEST_SKULL_NECKLACE_7)
        local q1 = me:quest(quest.QUEST_SKULL_NECKLACE_1)

        if q7 and q7:step() == 1 then
            do_sub7_cure(me, npc)
            return
        end

        if q1 == nil or q1:step() == 0 then
            if do_sub1_start(me, npc) then
                return
            end
            return
        end

        if q1 and q1:step() == 1 then
            if do_sub1_turnin(me, npc) then
                return
            end
            return
        end

        local main_q = me:quest(quest.QUEST_SKULL_NECKLACE)
        if main_q then
            local s = main_q:step()
            if s == 8 then
                ::NPC_463_0001::
                local b = me:dialog(npc, text('SCRIPT_NPC_463_932B163C', id2npc(474):name()), { prev = false, next = true })
                if b == DIALOG_RESULT.QUIT then
                    return
                end
                ::NPC_463_0002::
                b = me:dialog(npc, text('SCRIPT_NPC_463_1453A0A7'),
                    { prev = true, next = true })
                if b == DIALOG_RESULT.QUIT then
                    return
                end
                if b == DIALOG_RESULT.PREV then
                    goto NPC_463_0001
                end
                ::NPC_463_0003::
                b = me:dialog(npc, text('SCRIPT_NPC_463_77E7698A'),
                    { prev = true, next = true })
                if b == DIALOG_RESULT.QUIT then
                    return
                end
                if b == DIALOG_RESULT.PREV then
                    goto NPC_463_0002
                end
                main_q:step(9)
                return
            end
            if s == 9 then
                me:dialog(npc, text('SCRIPT_NPC_463_FBF12CB8', id2npc(474):name()), { prev = false, next = false })
                return
            end
            if s == 12 then
                if not me:has_items("창힐독본", 1) then
                    me:dialog(npc, text('SCRIPT_NPC_463_58F30FEB', id2item(14006):name()), { prev = false, next = false })
                    return
                end
                ::NPC_463_0004::
                local b = me:dialog(npc, text('SCRIPT_NPC_463_1E5B9307', id2item(14006):name()),
                    { prev = false, next = true })
                if b == DIALOG_RESULT.QUIT then
                    return
                end
                ::NPC_463_0005::
                b = me:dialog(npc, text('SCRIPT_NPC_463_20B45B46'), { prev = true, next = true })
                if b == DIALOG_RESULT.QUIT then
                    return
                end
                if b == DIALOG_RESULT.PREV then
                    goto NPC_463_0004
                end
                ::NPC_463_0006::
                b = me:dialog(npc, text('SCRIPT_NPC_463_E63247FB', id2item(12097):name()), { prev = true, next = true })
                if b == DIALOG_RESULT.QUIT then
                    return
                end
                if b == DIALOG_RESULT.PREV then
                    goto NPC_463_0005
                end
                if not me:rmitem("창힐독본", 1, ITEM_DELETE_TYPE.GIVE) then
                    me:dialog(npc, text('SCRIPT_NPC_463_11DE086F'), { prev = false, next = false })
                    return
                end
                main_q:step(13)
                return
            end
            if s == 13 then
                if not me:has_items("진원비전탕", 2) then
                    me:dialog(npc, text('SCRIPT_NPC_463_B34EE24B', id2item(12097):name()),
                        { prev = false, next = false })
                    return
                end
                ::NPC_463_0007::
                local b = me:dialog(npc, text('SCRIPT_NPC_463_1A1CC854'),
                    { prev = false, next = true })
                if b == DIALOG_RESULT.QUIT then
                    return
                end
                ::NPC_463_0008::
                b = me:dialog(npc, text('SCRIPT_NPC_463_D1DE1717', id2npc(474):name()),
                    { prev = true, next = true })
                if b == DIALOG_RESULT.QUIT then
                    return
                end
                if b == DIALOG_RESULT.PREV then
                    goto NPC_463_0007
                end
                if not me:rmitem("진원비전탕", 1, ITEM_DELETE_TYPE.GIVE) then
                    me:dialog(npc, text('SCRIPT_NPC_463_11DE086F'), { prev = false, next = false })
                    return
                end
                main_q:step(14)
                return
            end
            if s == 14 then
                me:dialog(npc, text('SCRIPT_NPC_463_03DA769E', id2npc(474):name()), { prev = false, next = false })
                return
            end
            if s == 27 then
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
                main_q:step(28)
                return
            end
        end

        me:dialog(npc, text('SCRIPT_NPC_119_C2CE1EEB'), { prev = false, next = false })
    end
}
