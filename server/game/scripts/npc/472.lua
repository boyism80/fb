-- npc: 진봉쇄장군
local quest = require('lib.quest')
local function do_sub3_give_medicine(me, npc)
    local sel, btn = me:list(npc, text('SCRIPT_NPC_472_EB99D7F0'), { text('SCRIPT_NPC_472_8E302033') }, { prev = false })
    if btn == DIALOG_RESULT.QUIT or sel ~= 1 then
        return true
    end
    ::NPC_472_0010::
    local b = me:dialog(npc, text('SCRIPT_NPC_472_4BC98538', id2item(12092):name()), { prev = false, next = true })
    if b == DIALOG_RESULT.QUIT then
        return false
    end
    b = me:dialog(npc, text('SCRIPT_NPC_472_C2621FF5'), { prev = false, next = true })
    if b == DIALOG_RESULT.QUIT then
        return false
    end
    if me:mkitem("좌황활력환", 1) == nil then
        me:dialog(npc, text('SCRIPT_NPC_126_35B1EBEE'), { prev = false, next = false })
        return false
    end
    local q = me:quest(quest.QUEST_SKULL_NECKLACE_3)
    if q then
        q:step(2)
    end
    return true
end

return {
    on_click = function(me, npc)
        local q3 = me:quest(quest.QUEST_SKULL_NECKLACE_3)

        if q3 and q3:step() == 1 then
            if do_sub3_give_medicine(me, npc) then
                return
            end
            return
        end

        local main_q = me:quest(quest.QUEST_SKULL_NECKLACE)
        if main_q then
            local s = main_q:step()
            if s == 4 then
                ::NPC_472_0020::
                local b = me:dialog(npc, text('SCRIPT_NPC_472_151F1950', id2item(12092):name()), { prev = false, next = true })
                if b == DIALOG_RESULT.QUIT then
                    return
                end
                b = me:dialog(npc, text('SCRIPT_NPC_472_A97CC059'), { prev = false, next = true })
                if b == DIALOG_RESULT.QUIT then
                    return
                end
                main_q:step(5)
                return
            end
            if s == 5 then
                me:dialog(npc, text('SCRIPT_NPC_472_845049ED'), { prev = false, next = false })
                return
            end
            if s == 6 then
                if not me:has_items("원숭이의편지", 1) then
                    me:dialog(npc, text('SCRIPT_NPC_472_0A9E002A', id2item(12099):name()), { prev = false, next = false })
                    return
                end
                ::NPC_472_0030::
                local b = me:dialog(npc, text('SCRIPT_NPC_472_97CE2BF0'), { prev = false, next = true })
                if b == DIALOG_RESULT.QUIT then
                    return
                end
                ::NPC_472_0031::
                b = me:dialog(npc, text('SCRIPT_NPC_472_A1A801B3'),
                    { prev = true, next = true })
                if b == DIALOG_RESULT.QUIT then
                    return
                end
                if b == DIALOG_RESULT.PREV then
                    goto NPC_472_0030
                end
                b = me:dialog(npc, text('SCRIPT_NPC_472_546FF3C0', id2item(12092):name()), { prev = false, next = true })
                if b == DIALOG_RESULT.QUIT then
                    return
                end
                if not me:rmitem("원숭이의편지", 1, ITEM_DELETE_TYPE.GIVE) then
                    me:dialog(npc, text('SCRIPT_NPC_463_11DE086F'), { prev = false, next = false })
                    return
                end
                main_q:step(7)
                return
            end
            if s == 7 then
                me:dialog(npc, text('SCRIPT_NPC_472_546FF3C0', id2item(12092):name()), { prev = false, next = false })
                return
            end
        end

        me:dialog(npc, text('SCRIPT_NPC_119_C2CE1EEB'), { prev = false, next = false })
    end
}
