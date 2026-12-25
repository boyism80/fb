-- npc: 도삭산신선
local quest = require('lib.quest')

return {
    on_click = function(me, npc)
        local q = me:quest(quest.QUEST_DOJAECHUN)
        local at_step_one = (q and q:step() == 1)

        if not at_step_one then
            local msg = text('SCRIPT_NPC_369_D9C8F9F1', me:name())
            local button = me:dialog(npc, msg, { prev = false, next = false })
            if button == DIALOG_RESULT.QUIT then
                return
            end
            return
        end

        if not me:has_items("신선의책", 1) then
            me:dialog(npc, "....", { prev = false, next = false })
            return
        end

        ::NPC_369_0000::
        local immortal_book_name = id2item(20134):name()
        local button = me:dialog(npc, text('SCRIPT_NPC_369_FCD4A307', immortal_book_name, text('MAP_NAME_976'), immortal_book_name),
            { prev = false, next = true, wide = true })
        if button == DIALOG_RESULT.QUIT then
            return
        end

        ::NPC_369_0001::
        button = me:dialog(npc, text('SCRIPT_NPC_369_96CB4C7C', immortal_book_name), { prev = true, next = true, wide = true })
        if button == DIALOG_RESULT.QUIT then
            return
        end
        if button == DIALOG_RESULT.PREV then
            goto NPC_369_0000
        end

        button = me:dialog(npc, text('SCRIPT_NPC_369_9755DCFC', text('MAP_NAME_976')), { prev = false, next = true, wide = true })
        if button == DIALOG_RESULT.QUIT then
            return
        end

        local map = id2map(14503)
        if map then
            me:map(map, { 6, 11 })
        end
    end
}
