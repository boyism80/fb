-- npc: 사냥도우미
local quest = require('lib.quest')

return {
    on_click = function(me, npc)
        local q = me:quest(quest.QUEST_BEGINNER_PATH)
        if q == nil then
            me:dialog(npc, text('SCRIPT_NPC_277_D83B7C00', id2npc(276):name()), { prev = false, next = false })
            return
        end

        if q:completed() then
            me:dialog(npc, text('SCRIPT_NPC_277_4A8F1D01'), { prev = false, next = false })
            return
        end

        local step = q:step()
        if step >= 6 then
            me:dialog(npc, text('SCRIPT_NPC_277_4A8F1D01'), { prev = false, next = false })
            return
        end

        if step < 3 then
            me:dialog(npc, text('SCRIPT_NPC_277_D83B7C00', id2npc(276):name()), { prev = false, next = false })
            return
        end

        if step == 3 then
            ::NPC_277_0001::
            local button = me:dialog(npc, text('SCRIPT_NPC_277_B4A689E7', me:name(), id2npc(277):name()),
                { prev = false, next = true })
            if button == DIALOG_RESULT.QUIT then
                return
            end

            ::NPC_277_0010::
            button = me:dialog(npc, text('SCRIPT_NPC_277_B2749046'),
                { prev = true, next = true })
            if button == DIALOG_RESULT.QUIT then
                return
            end
            if button == DIALOG_RESULT.PREV then
                goto NPC_277_0001
            end

            ::NPC_277_0011::
            button = me:dialog(npc, text('SCRIPT_NPC_277_70ED7697'),
                { prev = true, next = true })
            if button == DIALOG_RESULT.QUIT then
                return
            end
            if button == DIALOG_RESULT.PREV then
                goto NPC_277_0010
            end

            ::NPC_277_0012::
            button = me:dialog(npc, text('SCRIPT_NPC_277_8F5653B8', id2mob(1):name()), { prev = false, next = true })
            if button == DIALOG_RESULT.QUIT then
                return
            end
            if button == DIALOG_RESULT.PREV then
                goto NPC_277_0011
            end

            if me:mkitem("목도", 1) == nil then
                me:dialog(npc, text('SCRIPT_NPC_277_B0540901'), { prev = false, next = false })
                return
            end
            q:step(4)
            me:dialog(npc, text('SCRIPT_NPC_277_98699760'), { prev = false, next = false })
            return
        end

        local sel, btn = me:list(npc, text('SCRIPT_NPC_277_D322E8E4', id2mob(1):name()), { text('SCRIPT_NPC_277_477BEE77'), text('SCRIPT_NPC_277_A297F30D') }, { prev = false })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        if sel == nil or sel == 2 then
            me:dialog(npc, text('SCRIPT_NPC_277_D98C459B', id2mob(1):name()), { prev = false, next = false })
            return
        end

        local btn = me:dialog(npc, text('SCRIPT_NPC_277_CFE2A97B', id2mob(1):name()), { prev = false, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end

        local armor = (me:gender() == GENDER.FEMALE) and "초보자용여자갑주" or "초보자용남자갑주"
        if me:mkitem(armor, 1) == nil then
            me:dialog(npc, text('SCRIPT_NPC_277_F8E225C3'), { prev = false, next = false })
            return
        end
        q:step(6)
        me:add_exp(200)

        local btn = me:dialog(npc, text('SCRIPT_NPC_277_B4FB5D8F'),
            { prev = false, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        local btn = me:dialog(npc, text('SCRIPT_NPC_277_948BA1C7'),
            { prev = false, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        me:dialog(npc, text('SCRIPT_NPC_277_47116C17'), { prev = false, next = false })
    end
}
