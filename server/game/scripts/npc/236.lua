-- npc: 남천좌상

local quest = require('lib.quest')
local enum = require('lib.enum')

return {
    on_click = function(me, npc)
        local BONE_COUNT = 500
        local q = me:quest(quest.QUEST_HOO_KILL)

        local hou_bone_name = id2item(10179):name()
        if q == nil then
            ::NPC_236_0001::
            local btn = me:dialog(npc,
                text('SCRIPT_NPC_236_C9F92C23'),
                { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            ::NPC_236_0002::
            btn = me:dialog(npc, text('SCRIPT_NPC_236_E7B18E57'), { prev = true, next = true })
            if btn == DIALOG_RESULT.PREV then
                goto NPC_236_0001
            end
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            ::NPC_236_0012::
            local sel = me:list(npc, text('SCRIPT_NPC_236_5F7229F6'), { text('SCRIPT_NPC_236_FE1DA7C0'), text('SCRIPT_NPC_236_EBDE4ABD') },
                { prev = false })
            if sel == nil or sel ~= 1 then
                return
            end
            ::NPC_236_0003::
            btn = me:dialog(npc,
                text('SCRIPT_NPC_236_C5D900B0', BONE_COUNT),
                { prev = true, next = true })
            if btn == DIALOG_RESULT.PREV then
                goto NPC_236_0012
            end
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            ::NPC_236_0004::
            btn = me:dialog(npc,
                text('SCRIPT_NPC_236_C4D3D329', BONE_COUNT, BONE_COUNT, BONE_COUNT, hou_bone_name),
                { prev = true, next = true })
            if btn == DIALOG_RESULT.PREV then
                goto NPC_236_0003
            end
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            q = me:start_quest(quest.QUEST_HOO_KILL)
            if q == nil then
                me:dialog(npc, text('SCRIPT_LIB_QUEST_C6060FF7'), { prev = false, next = false })
                return
            end
            q:step(1)
            me:push_achievement(38, text('SCRIPT_NPC_236_7E5C1EF4'), 7, 1)
            return
        end

        if q:completed() then
            me:dialog(npc, text('SCRIPT_NPC_236_1E7CBDC0', me:name()), { prev = false, next = false })
            return
        end

        if q:step() == 1 then
            local btn
            if not me:has_items('후의뼈', BONE_COUNT) then
                me:dialog(npc, text('SCRIPT_NPC_236_7F2AB0EF', BONE_COUNT, BONE_COUNT, hou_bone_name, hou_bone_name),
                    { prev = false, next = false })
                return
            end
            ::NPC_236_0005::
            btn = me:dialog(npc,
                text('SCRIPT_NPC_236_607C5C4B', BONE_COUNT, id2mob(537):name()),
                { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            ::NPC_236_0006::
            btn = me:dialog(npc, text('SCRIPT_NPC_236_54A8A022', id2mob(537):name()), { prev = true, next = true })
            if btn == DIALOG_RESULT.PREV then
                goto NPC_236_0005
            end
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            local sel = me:list(npc, text('SCRIPT_NPC_236_BB3DBF73', id2item(10261):name()), { text('SCRIPT_NPC_236_FDBE7093'), text('SCRIPT_NPC_236_6C09C7B6') },
                { prev = false })
            if sel == nil or sel ~= 1 then
                return
            end
            if not me:rmitem('후의뼈', BONE_COUNT, ITEM_DELETE_TYPE.GIVE) then
                return
            end
            q:step(2)
            me:push_achievement(38, text('SCRIPT_NPC_236_FA9CC728', id2item(10261):name()), 7, 1)
            ::NPC_236_0007::
            btn = me:dialog(npc, text('SCRIPT_NPC_236_D21241BA', hou_bone_name), { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            ::NPC_236_0008::
            btn = me:dialog(npc, text('SCRIPT_NPC_236_5E339F47'), { prev = true, next = false })
            if btn == DIALOG_RESULT.PREV then
                goto NPC_236_0007
            end
            return
        end

        if q:step() == 2 then
            local btn
            if not me:has_items('마계천신의뼈', 1) then
                me:dialog(npc, text('SCRIPT_NPC_236_9CE6C037', id2item(10261):name()), { prev = false, next = false })
                return
            end
            ::NPC_236_0009::
            btn = me:dialog(npc, text('SCRIPT_NPC_236_2F23F8B3', id2item(10261):name()), { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            ::NPC_236_0010::
            btn = me:dialog(npc, text('SCRIPT_NPC_236_D9EFF68A'), { prev = true, next = true })
            if btn == DIALOG_RESULT.PREV then
                goto NPC_236_0009
            end
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            ::NPC_236_0011::
            local sesi_helmet_name = id2item(1378):name()
            btn = me:dialog(npc,
                text('SCRIPT_NPC_236_8A33913E', sesi_helmet_name, sesi_helmet_name),
                { prev = true, next = true })
            if btn == DIALOG_RESULT.PREV then
                goto NPC_236_0010
            end
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            btn = me:dialog(npc, text('SCRIPT_NPC_236_D24F5A01'), { prev = true, next = true })
            if btn == DIALOG_RESULT.PREV then
                goto NPC_236_0011
            end
            if btn == DIALOG_RESULT.QUIT then
                return
            end

            local code = me:exchange({ ['item'] = { ['마계천신의뼈'] = 1 } },
                { ['item'] = { ['강철투구'] = 1 } }
            )
            if code == enum.exchange_result.LACK_COST then
                me:dialog(npc, text('SCRIPT_NPC_236_15C898CC', id2item(10261):name()), { prev = false, next = false })
                return
            end
            if code == enum.exchange_result.LACK_CAPACITY then
                me:dialog(npc, text('SCRIPT_NPC_236_5E49A0C5', id2item(1389):name()), { prev = false, next = false })
                return
            end
            q:complete()
            me:push_achievement(38, text('SCRIPT_NPC_236_BF3A565B'), 6, 1)
            return
        end
    end
}
