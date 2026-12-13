-- npc: 조왕의동생
local quest = require('lib.quest')
local enum = require('lib.enum')

return {
    on_click = function(me, npc)
        local q = me:quest(quest.QUEST_JOWANG)

        if q == nil then
            ::NPC_183_0001::
            local btn = me:dialog(npc, text('SCRIPT_NPC_183_12561342'), { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            ::NPC_183_0002::
            btn = me:dialog(npc, text('SCRIPT_NPC_183_EE78842F'),
                { prev = true, next = true })
            if btn == DIALOG_RESULT.PREV then
                goto NPC_183_0001
            end
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            ::NPC_183_0003::
            btn = me:dialog(npc, text('SCRIPT_NPC_183_DE55C17A'), { prev = true, next = true })
            if btn == DIALOG_RESULT.PREV then
                goto NPC_183_0002
            end
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            local sel = me:list(npc, text('SCRIPT_NPC_183_44174D8F'), { text('SCRIPT_NPC_183_C160C39C'), text('SCRIPT_NPC_183_CC46D3B8') },
                { prev = false })
            if sel == nil then
                return
            end
            if sel ~= 1 then
                me:dialog(npc, text('SCRIPT_NPC_183_3AB47C9C'), { prev = false, next = false })
                return
            end
            local q = me:start_quest(quest.QUEST_JOWANG)
            if q == nil then
                me:dialog(npc, text('SCRIPT_LIB_QUEST_C6060FF7'), { prev = false, next = false })
                return
            end
            me:push_achievement(31, text('SCRIPT_NPC_183_5DF4753C', id2npc(183):name()), 7, 1)
            me:dialog(npc, text('SCRIPT_NPC_183_B8904108', text('MAP_NAME_862')),
                { prev = false, next = false })
            return
        end

        if q:completed() then
            me:dialog(npc, text('SCRIPT_NPC_183_13817B21'), { prev = false, next = false })
            return
        end

        local btn
        if q:step() ~= 3 or not me:has_items('화기삼동충초돈유합', 1) then
            ::NPC_183_0005::
            btn = me:dialog(npc, text('SCRIPT_NPC_183_67E296F9', id2item(10246):name()), { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            btn = me:dialog(npc, text('SCRIPT_NPC_183_46F67360', text('MAP_NAME_862')), { prev = true, next = false })
            if btn == DIALOG_RESULT.PREV then
                goto NPC_183_0005
            end
            return
        end
        ::NPC_183_0007::
        btn = me:dialog(npc, text('SCRIPT_NPC_183_9CAACE2C'), { prev = false, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        btn = me:dialog(npc, text('SCRIPT_NPC_183_1E16A510'), { prev = false, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        local code = me:exchange({ ['item'] = { ['화기삼동충초돈유합'] = 1 } },
            { ['item'] = { ['자양강장요리'] = 1 } }
        )
        if code == enum.exchange_result.LACK_COST then
            me:dialog(npc, text('SCRIPT_NPC_183_67E296F9', id2item(10246):name()), { prev = false, next = false })
            return
        end
        if code == enum.exchange_result.LACK_CAPACITY then
            me:dialog(npc, text('SCRIPT_NPC_183_5E49A0C5', id2item(10247):name()), { prev = false, next = false })
            return
        end
        q:complete()
        me:push_achievement(31, text('SCRIPT_NPC_183_490DF2F0', id2item(10246):name()), 6, 1)
    end
}
