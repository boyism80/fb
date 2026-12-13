-- npc: 수원왕
local quest = require('lib.quest')
local enum = require('lib.enum')
local function do_sub4_return_baby(me, npc)
    if not me:has_items("아기원숭이", 1) then
        me:dialog(npc, text('SCRIPT_NPC_467_0A9E002A', id2item(12098):name()), { prev = false, next = false })
        return true
    end
    ::NPC_467_0040::
    local b = me:dialog(npc, text('SCRIPT_NPC_467_06978B5C'), { prev = false, next = true })
    if b == DIALOG_RESULT.QUIT then
        return false
    end
    ::NPC_467_0041::
    b = me:dialog(npc, text('SCRIPT_NPC_467_EE6E1EF5'), { prev = true, next = true })
    if b == DIALOG_RESULT.PREV then
        goto NPC_467_0040
    end
    if b == DIALOG_RESULT.QUIT then
        return false
    end
    if not me:rmitem("아기원숭이", 1, ITEM_DELETE_TYPE.GIVE) then
        me:dialog(npc, text('SCRIPT_NPC_463_11DE086F'), { prev = false, next = false })
        return true
    end
    local q4 = me:quest(quest.QUEST_SKULL_NECKLACE_4)
    if q4 then
        q4:step(2)
    end
    return true
end

local function do_sub5_start(me, npc)
    ::NPC_467_0010::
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
    ::NPC_467_0020::
    sel, btn = me:list(npc, text('SCRIPT_NPC_463_85F5CE11'), { text('SCRIPT_NPC_463_0CB4F10A'), text('SCRIPT_NPC_463_14FE532B') }, { prev = true })
    if btn == DIALOG_RESULT.PREV then
        goto NPC_467_0010
    end
    if btn == DIALOG_RESULT.QUIT then
        return true
    end
    if sel ~= 1 then
        me:dialog(npc, text('SCRIPT_NPC_463_2A58BA5B'), { prev = false, next = false })
        return true
    end
    ::NPC_467_0030::
    local b = me:dialog(npc, text('SCRIPT_NPC_467_360F0B14'), { prev = true, next = true })
    if b == DIALOG_RESULT.PREV then
        goto NPC_467_0020
    end
    if b == DIALOG_RESULT.QUIT then
        return false
    end
    ::NPC_467_0031::
    b = me:dialog(npc, text('SCRIPT_NPC_467_8392E248'), { prev = true, next = true })
    if b == DIALOG_RESULT.PREV then
        goto NPC_467_0030
    end
    if b == DIALOG_RESULT.QUIT then
        return false
    end
    ::NPC_467_0032::
    b = me:dialog(npc, text('SCRIPT_NPC_467_C73983D2'), { prev = false, next = true })
    if b == DIALOG_RESULT.PREV then
        goto NPC_467_0031
    end
    if b == DIALOG_RESULT.QUIT then
        return false
    end
    local q5 = me:quest(quest.QUEST_SKULL_NECKLACE_5)
    if q5 == nil then
        q5 = me:start_quest(quest.QUEST_SKULL_NECKLACE_5)
        if q5 == nil then
            return true
        end
    end
    if q5 then
        q5:step(1)
    end
    return true
end

local function do_sub5_turnin(me, npc)
    if not me:has_items("원숭이편지", 1) then
        me:dialog(npc, text('SCRIPT_NPC_467_4B967A83'), { prev = false, next = false })
        return true
    end
    ::NPC_467_0050::
    local b = me:dialog(npc, text('SCRIPT_NPC_467_A9CA9E33'), { prev = false, next = true })
    if b == DIALOG_RESULT.QUIT then
        return false
    end
    ::NPC_467_0051::
    b = me:dialog(npc, text('SCRIPT_NPC_467_18B4C071'), { prev = false, next = true })
    if b == DIALOG_RESULT.PREV then
        goto NPC_467_0050
    end
    if b == DIALOG_RESULT.QUIT then
        return false
    end
    local code = me:exchange({ ['item'] = { ["원숭이편지"] = 1 } },
        { ['item'] = { ["바나나다발"] = 1 } }
    )
    if code == enum.exchange_result.LACK_COST then
        me:dialog(npc, text('SCRIPT_NPC_463_11DE086F'), { prev = false, next = false })
        return true
    end
    if code == enum.exchange_result.LACK_CAPACITY then
        me:dialog(npc, text('SCRIPT_NPC_467_27BC3EB6', id2item(10123):name()), { prev = false, next = false })
        return true
    end
    local q5 = me:quest(quest.QUEST_SKULL_NECKLACE_5)
    if q5 then
        q5:step(2)
    end
    return true
end

return {
    on_click = function(me, npc)
        local q4 = me:quest(quest.QUEST_SKULL_NECKLACE_4)
        local q5 = me:quest(quest.QUEST_SKULL_NECKLACE_5)

        if q4 and q4:step() == 1 then
            do_sub4_return_baby(me, npc)
            return
        end

        if q5 == nil or q5:step() == 0 then
            if do_sub5_start(me, npc) then
                return
            end
            return
        end

        if q5:step() == 1 then
            if do_sub5_turnin(me, npc) then
                return
            end
            return
        end

        local main_q = me:quest(quest.QUEST_SKULL_NECKLACE)
        if main_q and main_q:step() == 29 then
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
            main_q:step(30)
            return
        end

        me:dialog(npc, text('SCRIPT_NPC_119_C2CE1EEB'), { prev = false, next = false })
    end
}
