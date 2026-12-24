-- npc: 고구려무도가
local quest = require('lib.quest')

return {
    on_click = function(me, npc)
        local q = me:quest(quest.QUEST_MARTIAL)
        local btn

        if q == nil then
            ::NPC_175_0001::
            btn = me:dialog(npc, text('SCRIPT_NPC_175_05B055FC', text('MAP_NAME_12187')),
                { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            ::NPC_175_0002::
            btn = me:dialog(npc,
                text('SCRIPT_NPC_175_B913BB13'),
                { prev = true, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            if btn == DIALOG_RESULT.PREV then
                goto NPC_175_0001
            end
            local sel, lb = me:list(npc, text('SCRIPT_NPC_175_A9C4D2B9'),
                { text('SCRIPT_NPC_175_EC8AD457'), text('SCRIPT_NPC_175_F4E82829') })
            if lb == DIALOG_RESULT.QUIT then
                return
            end
            if sel == nil or sel ~= 1 then
                return
            end
            q = me:start_quest(quest.QUEST_MARTIAL)
            if q == nil then
                me:dialog(npc, text('SCRIPT_LIB_QUEST_C6060FF7'), { prev = false, next = false })
                return
            end
            q:step(1)
            me:push_achievement(26, text('SCRIPT_NPC_175_5DF4753C', id2npc(175):name()), 7, 1)
            me:dialog(npc, text('SCRIPT_NPC_175_F959B041'), { prev = false, next = false })
            return
        end

        if q:step() == 0 then
            ::NPC_175_0003::
            btn = me:dialog(npc, text('SCRIPT_NPC_175_05B055FC', text('MAP_NAME_12187')),
                { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            ::NPC_175_0004::
            btn = me:dialog(npc,
                text('SCRIPT_NPC_175_B913BB13'),
                { prev = true, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            if btn == DIALOG_RESULT.PREV then
                goto NPC_175_0003
            end
            local sel, lb = me:list(npc, text('SCRIPT_NPC_175_A9C4D2B9'),
                { text('SCRIPT_NPC_175_EC8AD457'), text('SCRIPT_NPC_175_F4E82829') })
            if lb == DIALOG_RESULT.QUIT then
                return
            end
            if sel == nil or sel ~= 1 then
                return
            end
            q:step(1)
            me:push_achievement(26, text('SCRIPT_NPC_175_5DF4753C', id2npc(175):name()), 7, 1)
            me:dialog(npc, text('SCRIPT_NPC_175_F959B041'), { prev = false, next = false })
            return
        end

        if q:step() < 4 then
            local has_baekyeoljang = false
            for _, sp in pairs(me:spells() or {}) do
                if sp:model():named('백열장') then
                    has_baekyeoljang = true
                    break
                end
            end
            if not has_baekyeoljang then
                me:dialog(npc, text('SCRIPT_NPC_175_A40A9453', text('MAP_NAME_12187')), { prev = false, next = false })
                return
            end
            ::NPC_175_0005::
            btn = me:dialog(npc, text('SCRIPT_NPC_175_29DAB079', text('MAP_NAME_12187')), { prev = false, next = true, wide = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            ::NPC_175_0006::
            btn = me:dialog(npc,
                text('SCRIPT_NPC_175_D4A0B227'),
                { prev = true, next = true, wide = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            if btn == DIALOG_RESULT.PREV then
                goto NPC_175_0005
            end
            btn = me:dialog(npc,
                text('SCRIPT_NPC_175_61809200'),
                { prev = false, next = true, wide = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            if me:mkitem('청동손목보호대', 1) == nil then
                me:dialog(npc, text('SCRIPT_NPC_113_73BF16CB', id2item(1788):name()),
                    { prev = false, next = false, wide = true })
                return
            end
            q:step(4)
            me:dialog(npc, text('SCRIPT_NPC_175_F8FEBB04'), { prev = false, next = false })
            return
        end

        me:dialog(npc, text('SCRIPT_NPC_175_BAAEA225', text('MAP_NAME_12187')), { prev = false, next = false })
    end
}
