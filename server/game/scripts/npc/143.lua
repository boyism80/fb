-- npc: 중국공주
local quest = require('lib.quest')
local enum = require('lib.enum')

return {
    on_click = function(me, npc)
        local q = me:quest(quest.QUEST_PRINCESS_RING)

        if q == nil then
            ::NPC_143_0001::
            local btn = me:dialog(npc,
                text('SCRIPT_NPC_143_D6E8C089'),
                { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            ::NPC_143_0002::
            btn = me:dialog(npc, text('SCRIPT_NPC_143_EE526362'), { prev = true, next = true })
            if btn == DIALOG_RESULT.PREV then
                goto NPC_143_0001
            end
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            ::NPC_143_0003::
            local sel = me:list(npc, text('SCRIPT_NPC_143_FF9BFBD5'), { text('SCRIPT_NPC_143_6D7C20EB'), text('SCRIPT_NPC_143_BFF36BFF') },
                { prev = false })
            if sel == nil or sel == 2 then
                if sel == 2 then
                    me:dialog(npc, text('SCRIPT_NPC_143_7C3D2A11'), { prev = false, next = false })
                end
                return
            end
            btn = me:dialog(npc, text('SCRIPT_NPC_143_3DD2ADE7'), { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            local q = me:start_quest(quest.QUEST_PRINCESS_RING)
            if q == nil then
                me:dialog(npc, text('SCRIPT_LIB_QUEST_C6060FF7'), { prev = false, next = false })
                return
            end
            me:push_achievement(3, text('SCRIPT_NPC_143_546601ED', id2npc(143):name()), 7, 1)
            return
        end

        if q:completed() then
            me:dialog(npc, text('SCRIPT_NPC_143_2910CC58'), { prev = false, next = false })
            return
        end

        if not me:has_items('공주의반지', 1) then
            me:dialog(npc, text('SCRIPT_NPC_143_1BF35A8A'), { prev = false, next = false })
            return
        end
        local btn = me:dialog(npc, text('SCRIPT_NPC_143_9AE58AE1'), { prev = false, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        local code = me:exchange({ ['item'] = { ['공주의반지'] = 1 } },
            { ['item'] = { ['청옥반지'] = 1 } }
        )
        if code == enum.exchange_result.LACK_COST then
            me:dialog(npc, text('SCRIPT_NPC_143_1BF35A8A'), { prev = false, next = false })
            return
        end
        if code == enum.exchange_result.LACK_CAPACITY then
            me:dialog(npc, text('SCRIPT_NPC_143_5E49A0C5', id2item(10233):name()), { prev = false, next = false })
            return
        end
        q:complete()
        me:push_achievement(3, text('SCRIPT_NPC_143_71FD5A1B'), 7, 1)
    end
}
