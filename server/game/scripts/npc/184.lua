-- npc: 돈유합의달인
local quest = require('lib.quest')
local enum = require('lib.enum')

return {
    on_click = function(me, npc)
        local q = me:quest(quest.QUEST_JOWANG)
        local btn

        if q == nil then
            me:dialog(npc, text('SCRIPT_NPC_184_6F348A5D', text('MAP_NAME_862')), { prev = false, next = false })
            return
        end

        if q:completed() then
            me:dialog(npc, text('SCRIPT_NPC_184_8F20A066'), { prev = false, next = false })
            return
        end

        if q:step() == 0 then
            local sel = me:list(npc, text('SCRIPT_NPC_184_C14C396E'), { text('SCRIPT_NPC_184_FCBD97DD', id2item(10246):name()), text('SCRIPT_NPC_184_6D16F422') })
            if sel == nil then
                return
            end
            if sel ~= 1 then
                me:dialog(npc, text('SCRIPT_NPC_184_FB71D4D5'), { prev = false, next = false })
                return
            end
            ::NPC_184_0001::
            local btn = me:dialog(npc,
                text('SCRIPT_NPC_184_290A202E', id2item(3103):name()),
                { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            ::NPC_184_0010::
            btn = me:dialog(npc, text('SCRIPT_NPC_184_AF46F8B6', id2item(3103):name(), text('MAP_NAME_672'), text('MAP_NAME_671')), { prev = false, next = true })
            if btn == DIALOG_RESULT.PREV then
                goto NPC_184_0001
            end
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            q:step(1)
            me:push_achievement(31, text('SCRIPT_NPC_184_E7A938E3', id2npc(184):name()), 7, 1)
            return
        end

        if q:step() == 1 then
            local materials = { ['동충하초'] = 1, ['인삼'] = 1 }
            if not me:has_items(materials) then
                me:dialog(npc, text('SCRIPT_NPC_184_25C085D0', id2item(3103):name(), text('MAP_NAME_672'), text('MAP_NAME_671')), { prev = false, next = false })
                return
            end
            ::NPC_184_0020::
            btn = me:dialog(npc, text('SCRIPT_NPC_184_78066749'), { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            ::NPC_184_0021::
            btn = me:dialog(npc,
                text('SCRIPT_NPC_184_FD02960B', id2item(10246):name(), id2item(3102):name(), id2item(3103):name(), id2item(3101):name()),
                { prev = true, next = true })
            if btn == DIALOG_RESULT.PREV then
                goto NPC_184_0020
            end
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            ::NPC_184_0022::
            btn = me:dialog(npc,
                text('SCRIPT_NPC_184_CD3736FA', id2item(3103):name(), id2item(3102):name(), id2item(3101):name()),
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
            me:push_achievement(31, text('SCRIPT_NPC_184_4FE44E96', id2npc(184):name()), 7, 1)
            return
        end

        if q:step() == 3 and me:has_items('화기삼동충초돈유합', 1) then
            me:dialog(npc, text('SCRIPT_NPC_184_3389F0BC', id2item(10246):name(), id2npc(183):name()), { prev = false, next = false })
            return
        end

        if q:step() == 2 or q:step() == 3 then
            local materials = { ['동충하초'] = 1, ['인삼'] = 1, ['비둘기고기'] = 1, ['구기자'] = 1 }
            if not me:has_items(materials) then
                me:dialog(npc, text('SCRIPT_NPC_184_C7B48556', id2item(3103):name(), id2item(3102):name(), id2item(3101):name()), { prev = false, next = false })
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
                me:dialog(npc, text('SCRIPT_NPC_184_27BC3EB6', id2item(10246):name()), { prev = false, next = false })
                return
            end
            if q:step() == 2 then
                q:step(3)
                me:push_achievement(31, text('SCRIPT_NPC_184_1A4EC9BD', id2npc(184):name()), 7, 1)
            end
            me:dialog(npc, text('SCRIPT_NPC_184_F675D646'), { prev = false, next = false })
            return
        end
    end
}
