-- npc: 장안성간수
local quest = require('lib.quest')

return {
    on_click = function(me, npc)
        local q = me:quest(quest.QUEST_JINHWANG)
        if q == nil or q:step() ~= 1 then
            me:dialog(npc, "....", { prev = false, next = false })
            return
        end

        ::NPC_543_0000::
        local button = me:dialog(npc, text('SCRIPT_NPC_543_3BC77917'),
            { prev = false, next = true })
        if button == DIALOG_RESULT.QUIT then
            return
        end

        ::NPC_543_0001::
        button = me:dialog(npc, text('SCRIPT_NPC_543_B7FDF883'),
            { prev = true, next = true })
        if button == DIALOG_RESULT.QUIT then
            return
        end
        if button == DIALOG_RESULT.PREV then
            goto NPC_543_0000
        end

        ::NPC_543_0002::
        local heavenly_peach_name = id2item(12416):name()
        button = me:dialog(npc, text('SCRIPT_NPC_543_D9076C42', heavenly_peach_name, heavenly_peach_name),
            { prev = true, next = true })
        if button == DIALOG_RESULT.QUIT then
            return
        end
        if button == DIALOG_RESULT.PREV then
            goto NPC_543_0001
        end

        ::NPC_543_0003::
        button = me:dialog(npc,
            text('SCRIPT_NPC_543_227CB6C9', text('MAP_NAME_14'), heavenly_peach_name),
            { prev = true, next = true })
        if button == DIALOG_RESULT.QUIT then
            return
        end
        if button == DIALOG_RESULT.PREV then
            goto NPC_543_0002
        end

        ::NPC_543_0004::
        button = me:dialog(npc, text('SCRIPT_NPC_543_9D7ADEF6', id2item(12414):name()), { prev = false, next = true })
        if button == DIALOG_RESULT.QUIT then
            return
        end

        if me:mkitem("종이쪽지", 1) == nil then
            me:dialog(npc, text('SCRIPT_NPC_543_73522C42'), { prev = false, next = false })
            return
        end

        q:step(2)
    end
}
