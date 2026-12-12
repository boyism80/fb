-- npc: 돈유합의달인
local quest = require('lib.quest')
local enum = require('lib.enum')

return {
    on_click = function(me, npc)
        local q = me:quest(quest.QUEST_JOWANG)
        local btn

        if q == nil then
            me:dialog(npc, text('SCRIPT_NPC_184_8B9C5165'), { prev = false, next = false })
            return
        end

        if q:completed() then
            me:dialog(npc, text('SCRIPT_NPC_184_8F20A066'), { prev = false, next = false })
            return
        end

        if q:step() == 0 then
            local sel = me:list(npc, text('SCRIPT_NPC_184_C14C396E'), { text('SCRIPT_NPC_184_7EA05C45'), text('SCRIPT_NPC_184_6D16F422') })
            if sel == nil then
                return
            end
            if sel ~= 1 then
                me:dialog(npc, text('SCRIPT_NPC_184_FB71D4D5'), { prev = false, next = false })
                return
            end
            ::NPC_184_0001::
            local btn = me:dialog(npc,
                text('SCRIPT_NPC_184_2E7AE3B5'),
                { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            ::NPC_184_0010::
            btn = me:dialog(npc, text('SCRIPT_NPC_184_B2EF9C7C'), { prev = false, next = true })
            if btn == DIALOG_RESULT.PREV then
                goto NPC_184_0001
            end
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            q:step(1)
            me:push_achievement(31, text('SCRIPT_NPC_184_F2E7BE47'), 7, 1)
            return
        end

        if q:step() == 1 then
            local materials = { ['동충하초'] = 1, ['인삼'] = 1 }
            if not me:has_items(materials) then
                me:dialog(npc, text('SCRIPT_NPC_184_C099BE39'), { prev = false, next = false })
                return
            end
            ::NPC_184_0020::
            btn = me:dialog(npc, text('SCRIPT_NPC_184_78066749'), { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            ::NPC_184_0021::
            btn = me:dialog(npc,
                text('SCRIPT_NPC_184_04B9C2BF'),
                { prev = true, next = true })
            if btn == DIALOG_RESULT.PREV then
                goto NPC_184_0020
            end
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            ::NPC_184_0022::
            btn = me:dialog(npc,
                text('SCRIPT_NPC_184_23F05DF7'),
                { prev = false, next = true })
            if btn == DIALOG_RESULT.PREV then
                goto NPC_184_0021
            end
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            if not me:rmitem(materials, ITEM_DELETE_TYPE.GIVE) then
                return
            end
            q:step(2)
            me:push_achievement(31, text('SCRIPT_NPC_184_3FDBE8A4'), 7, 1)
            return
        end

        if q:step() == 3 and me:has_items('화기삼동충초돈유합', 1) then
            me:dialog(npc, text('SCRIPT_NPC_184_D15B3174'), { prev = false, next = false })
            return
        end

        if q:step() == 2 or q:step() == 3 then
            local materials = { ['동충하초'] = 1, ['인삼'] = 1, ['비둘기고기'] = 1, ['구기자'] = 1 }
            if not me:has_items(materials) then
                me:dialog(npc, text('SCRIPT_NPC_184_C9D6D586'), { prev = false, next = false })
                return
            end
            ::NPC_184_0030::
            btn = me:dialog(npc, text('SCRIPT_NPC_184_EDFEC570'), { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            ::NPC_184_0031::
            local code = me:exchange({ ['item'] = materials },
                { ['item'] = { ['화기삼동충초돈유합'] = 1 } }
            )
            if code == enum.exchange_result.LACK_COST then
                me:dialog(npc, text('SCRIPT_NPC_184_179FE82D'), { prev = false, next = false })
                return
            end
            if code == enum.exchange_result.LACK_CAPACITY then
                me:dialog(npc, text('SCRIPT_NPC_184_F3A0B4AB'), { prev = false, next = false })
                return
            end
            if q:step() == 2 then
                q:step(3)
                me:push_achievement(31, text('SCRIPT_NPC_184_7286FD58'), 7, 1)
            end
            me:dialog(npc, text('SCRIPT_NPC_184_F675D646'), { prev = false, next = false })
            return
        end
    end
}
