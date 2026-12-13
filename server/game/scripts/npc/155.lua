-- npc: 수선도사
local quest = require('lib.quest')
local enum = require('lib.enum')

return {
    on_click = function(me, npc)
        local q = me:quest(quest.QUEST_CROCODILE_BLOOD)
        if q == nil then
            ::NPC_155_0001::
            local button = me:dialog(npc, text('SCRIPT_NPC_155_2D57066E', id2npc(186):name(), text('MAP_NAME_670')),
                { prev = false, next = true })
            if button == DIALOG_RESULT.QUIT then
                return
            end

            ::NPC_155_0010::
            button = me:dialog(npc, text('SCRIPT_NPC_155_4EC98651', text('MAP_NAME_670')),
                { prev = true, next = true })
            if button == DIALOG_RESULT.PREV then
                goto NPC_155_0001
            end
            if button == DIALOG_RESULT.QUIT then
                return
            end

            ::NPC_155_0011::
            button = me:dialog(npc, text('SCRIPT_NPC_155_B08F8EBB'),
                { prev = true, next = true })
            if button == DIALOG_RESULT.PREV then
                goto NPC_155_0010
            end
            if button == DIALOG_RESULT.QUIT then
                return
            end

            ::NPC_155_0012::
            button = me:dialog(npc, text('SCRIPT_NPC_155_AF82D54F'),
                { prev = true, next = true })
            if button == DIALOG_RESULT.PREV then
                goto NPC_155_0011
            end
            if button == DIALOG_RESULT.QUIT then
                return
            end

            ::NPC_155_0013::
            local selected, button = me:list(npc, text('SCRIPT_NPC_155_24E06FA7'), { text('SCRIPT_NPC_155_230EEA59'), text('SCRIPT_NPC_155_AC261098') },
                { prev = false })
            if button == DIALOG_RESULT.PREV then
                goto NPC_155_0012
            end
            if button == DIALOG_RESULT.QUIT then
                return
            end

            if selected == 2 then
                me:dialog(npc, text('SCRIPT_NPC_155_7A35B3FF', text('MAP_NAME_670')), { prev = false, next = false })
                return
            end

            button = me:dialog(npc, text('SCRIPT_NPC_155_8BF321F7'), { prev = false, next = true })
            if button == DIALOG_RESULT.QUIT then
                return
            end

            if me:level() < 70 then
                me:dialog(npc, text('SCRIPT_NPC_155_327301E0'), { prev = false, next = false })
                return
            end

            local q = me:start_quest(quest.QUEST_CROCODILE_BLOOD)
            if q == nil then
                me:dialog(npc, text('SCRIPT_LIB_QUEST_C6060FF7'), { prev = false, next = false })
                return
            end
            me:push_achievement(155, text('SCRIPT_NPC_155_E86164A5', id2item(10235):name()), 7, 8)

            ::NPC_155_0020::
            button = me:dialog(npc, text('SCRIPT_NPC_155_3AA5CB8A'), { prev = false, next = true })
            if button == DIALOG_RESULT.QUIT then
                return
            end

            ::NPC_155_0021::
            button = me:dialog(npc, text('SCRIPT_NPC_155_25E1C0B0', text('MAP_NAME_670')),
                { prev = true, next = true })
            if button == DIALOG_RESULT.PREV then
                goto NPC_155_0020
            end
            if button == DIALOG_RESULT.QUIT then
                return
            end

            ::NPC_155_0022::
            button = me:dialog(npc, text('SCRIPT_NPC_155_1EB399AA', id2item(10235):name()),
                { prev = true, next = true })
            if button == DIALOG_RESULT.PREV then
                goto NPC_155_0021
            end
            if button == DIALOG_RESULT.QUIT then
                return
            end

            ::NPC_155_0023::
            button = me:dialog(npc, text('SCRIPT_NPC_155_20C1A244'), { prev = true, next = false })
            if button == DIALOG_RESULT.PREV then
                goto NPC_155_0022
            end
            if button == DIALOG_RESULT.QUIT then
                return
            end
        else
            if q:completed() then
                me:dialog(npc, text('SCRIPT_NPC_155_64CD0029', text('MAP_NAME_670')), { prev = false, next = false })
                return
            end

            local items = me:items('악어의피')
            ::NPC_155_0030::
            if #items < 3 then
                local button = me:dialog(npc, text('SCRIPT_NPC_155_1FA52F92', id2item(10235):name()),
                    { prev = false, next = true })
                if button == DIALOG_RESULT.QUIT then
                    return
                end

                button = me:dialog(npc, text('SCRIPT_NPC_155_2092E69B'), { prev = true, next = false })
                if button == DIALOG_RESULT.PREV then
                    goto NPC_155_0030
                end
                if button == DIALOG_RESULT.QUIT then
                    return
                end
            else
                local code = me:exchange({ ['item'] = { ['악어의피'] = 3 } },
                    { ['item'] = { ['수선도사의머리띠'] = 1 } }
                )
                if code == enum.exchange_result.LACK_COST then
                    goto NPC_155_0030
                end
                if code == enum.exchange_result.LACK_CAPACITY then
                    me:dialog(npc, text('SCRIPT_NPC_155_30B6A9DE'), { prev = false, next = false })
                    return
                end
                me:push_achievement(155, text('SCRIPT_NPC_155_1A4EC9BD', id2npc(155):name()), 6, 8)
                q:complete()

                local button = me:dialog(npc, text('SCRIPT_NPC_155_813559ED', text('MAP_NAME_670')),
                    { prev = false, next = false })
                if button == DIALOG_RESULT.QUIT then
                    return
                end
            end
        end
    end
}
