-- npc: 중원왕
local quest = require('lib.quest')
local function do_sub4_start(me, npc)
    ::NPC_466_0005::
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
    ::NPC_466_0006::
    sel, btn = me:list(npc, text('SCRIPT_NPC_463_85F5CE11'), { text('SCRIPT_NPC_463_0CB4F10A'), text('SCRIPT_NPC_463_14FE532B') }, { prev = true })
    if btn == DIALOG_RESULT.PREV then
        goto NPC_466_0005
    end
    if btn == DIALOG_RESULT.QUIT then
        return true
    end
    if sel ~= 1 then
        me:dialog(npc, text('SCRIPT_NPC_463_2A58BA5B'), { prev = false, next = false })
        return true
    end
    ::NPC_466_0001::
    local b = me:dialog(npc, text('SCRIPT_NPC_466_9DC255DB'), { prev = true, next = true })
    if b == DIALOG_RESULT.QUIT then
        return false
    end
    if b == DIALOG_RESULT.PREV then
        goto NPC_466_0006
    end
    ::NPC_466_0002::
    b = me:dialog(npc, text('SCRIPT_NPC_466_B3C1DAF0'), { prev = true, next = true })
    if b == DIALOG_RESULT.QUIT then
        return false
    end
    if b == DIALOG_RESULT.PREV then
        goto NPC_466_0001
    end
    if me:mkitem("아기원숭이", 1) == nil then
        me:dialog(npc, text('SCRIPT_NPC_126_35B1EBEE'), { prev = false, next = false })
        return false
    end
    local q = me:quest(quest.QUEST_SKULL_NECKLACE_4)
    if q == nil then
        q = me:start_quest(quest.QUEST_SKULL_NECKLACE_4)
        if q == nil then
            return true
        end
    end
    if q then
        q:step(1)
    end
    return true
end

local function do_sub4_complete(me, npc)
    ::NPC_466_0003::
    local b = me:dialog(npc, text('SCRIPT_NPC_466_78D321AA'),
        { prev = false, next = true })
    if b == DIALOG_RESULT.QUIT then
        return false
    end
    ::NPC_466_0004::
    b = me:dialog(npc, text('SCRIPT_NPC_466_F1C3571F'), { prev = true, next = true })
    if b == DIALOG_RESULT.QUIT then
        return false
    end
    if b == DIALOG_RESULT.PREV then
        goto NPC_466_0003
    end
    if me:mkitem("진원창", 1) == nil then
        me:dialog(npc, text('SCRIPT_NPC_126_35B1EBEE'), { prev = false, next = false })
        return false
    end
    local q = me:quest(quest.QUEST_SKULL_NECKLACE_4)
    if q then
        q:step(3)
    end
    return true
end

return {
    on_click = function(me, npc)
        local q4 = me:quest(quest.QUEST_SKULL_NECKLACE_4)

        if q4 == nil or q4:step() == 0 then
            if do_sub4_start(me, npc) then
                return
            end
            return
        end

        if q4:step() == 1 then
            me:dialog(npc, text('SCRIPT_NPC_466_2B5C076C'), { prev = false, next = false })
            return
        end

        if q4:step() == 2 then
            if do_sub4_complete(me, npc) then
                return
            end
            return
        end

        local main_q = me:quest(quest.QUEST_SKULL_NECKLACE)
        if main_q and main_q:step() == 34 then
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
            main_q:step(35)
            return
        end

        me:dialog(npc, text('SCRIPT_NPC_119_C2CE1EEB'), { prev = false, next = false })
    end
}
