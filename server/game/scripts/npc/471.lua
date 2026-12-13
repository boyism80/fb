-- npc: 목원왕
local quest = require('lib.quest')
local function do_sub9_start(me, npc)
    ::NPC_471_0006::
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
    ::NPC_471_0007::
    sel, btn = me:list(npc, text('SCRIPT_NPC_463_85F5CE11'), { text('SCRIPT_NPC_463_0CB4F10A'), text('SCRIPT_NPC_463_14FE532B') }, { prev = true })
    if btn == DIALOG_RESULT.PREV then
        goto NPC_471_0006
    end
    if btn == DIALOG_RESULT.QUIT then
        return true
    end
    if sel ~= 1 then
        me:dialog(npc, text('SCRIPT_NPC_463_2A58BA5B'), { prev = false, next = false })
        return true
    end
    ::NPC_471_0001::
    local b = me:dialog(npc, text('SCRIPT_NPC_471_8C319F0E'), { prev = true, next = true })
    if b == DIALOG_RESULT.QUIT then
        return false
    end
    if b == DIALOG_RESULT.PREV then
        goto NPC_471_0007
    end
    ::NPC_471_0002::
    b = me:dialog(npc, text('SCRIPT_NPC_471_BB6B24F4'), { prev = true, next = true })
    if b == DIALOG_RESULT.QUIT then
        return false
    end
    if b == DIALOG_RESULT.PREV then
        goto NPC_471_0001
    end
    ::NPC_471_0003::
    b = me:dialog(npc, text('SCRIPT_NPC_471_A22D6F6D', id2npc(469):name()), { prev = true, next = true })
    if b == DIALOG_RESULT.QUIT then
        return false
    end
    if b == DIALOG_RESULT.PREV then
        goto NPC_471_0002
    end
    if me:mkitem("특제원숭이술", 1) == nil then
        me:dialog(npc, text('SCRIPT_NPC_126_35B1EBEE'), { prev = false, next = false })
        return false
    end
    local q9 = me:quest(quest.QUEST_SKULL_NECKLACE_9)
    if q9 == nil then
        q9 = me:start_quest(quest.QUEST_SKULL_NECKLACE_9)
        if q9 == nil then
            return true
        end
    end
    if q9 then
        q9:step(1)
    end
    return true
end

local function do_sub9_complete(me, npc)
    ::NPC_471_0004::
    local b = me:dialog(npc, text('SCRIPT_NPC_471_DBD71E51'), { prev = false, next = true })
    if b == DIALOG_RESULT.QUIT then
        return false
    end
    ::NPC_471_0005::
    b = me:dialog(npc, text('SCRIPT_NPC_471_108197F3'), { prev = true, next = true })
    if b == DIALOG_RESULT.QUIT then
        return false
    end
    if b == DIALOG_RESULT.PREV then
        goto NPC_471_0004
    end
    if me:mkitem("거울방패", 1) == nil then
        me:dialog(npc, text('SCRIPT_NPC_126_35B1EBEE'), { prev = false, next = false })
        return false
    end
    local q9 = me:quest(quest.QUEST_SKULL_NECKLACE_9)
    if q9 then
        q9:step(3)
    end
    return true
end

return {
    on_click = function(me, npc)
        local q9 = me:quest(quest.QUEST_SKULL_NECKLACE_9)

        if q9 == nil or q9:step() == 0 then
            if do_sub9_start(me, npc) then
                return
            end
            return
        end

        if q9:step() == 1 then
            me:dialog(npc, text('SCRIPT_NPC_471_BD53CA0C', id2npc(469):name()), { prev = false, next = false })
            return
        end

        if q9:step() == 2 then
            if do_sub9_complete(me, npc) then
                return
            end
            return
        end

        local main_q = me:quest(quest.QUEST_SKULL_NECKLACE)
        if main_q and main_q:step() == 32 then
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
            main_q:step(33)
            return
        end

        me:dialog(npc, text('SCRIPT_NPC_119_C2CE1EEB'), { prev = false, next = false })
    end
}
