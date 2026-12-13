-- npc: 소원왕
local quest = require('lib.quest')
local function do_sub2_start(me, npc)
    ::NPC_464_0001::
    local b = me:dialog(npc, text('SCRIPT_NPC_464_A5A6B71A'), { prev = false, next = true })
    if b == DIALOG_RESULT.QUIT then
        return false
    end
    ::NPC_464_0010::
    b = me:dialog(npc, text('SCRIPT_NPC_464_AC6BF311', id2npc(465):name()), { prev = true, next = true })
    if b == DIALOG_RESULT.PREV then
        goto NPC_464_0001
    end
    if b == DIALOG_RESULT.QUIT then
        return false
    end
    ::NPC_464_0011::
    b = me:dialog(npc, text('SCRIPT_NPC_464_59A7CF92', id2npc(465):name()), { prev = false, next = true })
    if b == DIALOG_RESULT.PREV then
        goto NPC_464_0010
    end
    if b == DIALOG_RESULT.QUIT then
        return false
    end
    if me:mkitem("원숭이편지", 1) == nil then
        me:dialog(npc, text('SCRIPT_NPC_126_35B1EBEE'), { prev = false, next = false })
        return false
    end
    local q = me:quest(quest.QUEST_SKULL_NECKLACE_2)
    if q == nil then
        q = me:start_quest(quest.QUEST_SKULL_NECKLACE_2)
        if q == nil then
            return true
        end
    end
    if q then
        q:step(1)
    end
    return true
end

local function do_sub2_complete(me, npc)
    ::NPC_464_0020::
    local b = me:dialog(npc, text('SCRIPT_NPC_464_52155B5F'), { prev = false, next = true })
    if b == DIALOG_RESULT.QUIT then
        return false
    end
    ::NPC_464_0021::
    b = me:dialog(npc, text('SCRIPT_NPC_464_DB6AAC9D'), { prev = false, next = true })
    if b == DIALOG_RESULT.PREV then
        goto NPC_464_0020
    end
    if b == DIALOG_RESULT.QUIT then
        return false
    end
    if me:mkitem("비철단도", 1) == nil then
        me:dialog(npc, text('SCRIPT_NPC_126_35B1EBEE'), { prev = false, next = false })
        return false
    end
    local q = me:quest(quest.QUEST_SKULL_NECKLACE_2)
    if q then
        q:step(3)
    end
    return true
end

return {
    on_click = function(me, npc)
        local q2 = me:quest(quest.QUEST_SKULL_NECKLACE_2)

        if q2 == nil or q2:step() == 0 then
            if do_sub2_start(me, npc) then
                return
            end
            return
        end

        if q2:step() == 1 then
            me:dialog(npc, text('SCRIPT_NPC_464_59A7CF92', id2npc(465):name()), { prev = false, next = false })
            return
        end

        if q2:step() == 2 then
            if do_sub2_complete(me, npc) then
                return
            end
            return
        end

        local main_q = me:quest(quest.QUEST_SKULL_NECKLACE)
        if main_q and main_q:step() == 33 then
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
            main_q:step(34)
            return
        end

        me:dialog(npc, text('SCRIPT_NPC_119_C2CE1EEB'), { prev = false, next = false })
    end
}
