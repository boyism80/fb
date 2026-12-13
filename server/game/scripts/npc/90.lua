-- npc: 천성현
local quest = require('lib.quest')
local enum = require('lib.enum')
local npc_lib = require('lib.npc')

return {
    on_click = function(me, npc)
        local sel, btn = me:pursuit(npc, text('SCRIPT_NPC_90_4F604C01'), { text('SCRIPT_NPC_90_A955EB53') })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        if sel ~= 1 then
            return
        end

        if me:promotion() < 1 then
            me:dialog(npc, text('SCRIPT_NPC_90_7CB263F3'), { prev = false, next = false })
            return
        end

        local q = me:quest(quest.QUEST_PROMOTION_3RD)
        if q == nil then
            sel = me:list(npc, text('SCRIPT_NPC_90_1EEFD670'), {
                text('SCRIPT_NPC_90_BE27D8BF'),
                text('SCRIPT_NPC_90_E8B30BA7'),
            })
            if sel == nil then
                return
            end
            if sel ~= 1 then
                return
            end

            if me:dialog(npc, text('SCRIPT_NPC_90_A61F11FE'), { prev = false, next = true }) == DIALOG_RESULT.QUIT then
                return
            end
            if me:dialog(npc, text('SCRIPT_NPC_90_CB72E2DD'), { prev = false, next = true }) == DIALOG_RESULT.QUIT then
                return
            end
            if me:dialog(npc, text('SCRIPT_NPC_90_748D5DF2'), { prev = false, next = true }) == DIALOG_RESULT.QUIT then
                return
            end
            if me:dialog(npc, text('SCRIPT_NPC_90_5A3A3A3D', text('MAP_NAME_1763')), { prev = false, next = true }) == DIALOG_RESULT.QUIT then
                return
            end

            sel = me:list(npc, text('SCRIPT_NPC_90_FA76F83C'), { text('SCRIPT_NPC_90_2AD532EC') })
            if sel == nil or sel ~= 1 then
                return
            end

            if me:dialog(npc, text('SCRIPT_NPC_90_B7CD1F49'), { prev = false, next = true }) == DIALOG_RESULT.QUIT then
                return
            end

            local q = me:quest(quest.QUEST_PROMOTION_3RD)
            if me:has_items('승급의서장', 1) or (q and q:step() >= 1) then
                me:dialog(npc, text('SCRIPT_NPC_90_4FBA3793'), { prev = false, next = false })
                return
            end
            if me:mkitem('승급의서장', 1) == nil then
                me:dialog(npc, text('SCRIPT_NPC_90_226D7A63'), { prev = false, next = false })
                return
            end
            q = me:start_quest(quest.QUEST_PROMOTION_3RD)
            if q then
                q:step(1)
            end

            if me:dialog(npc, text('SCRIPT_NPC_90_B820D16F'), { prev = false, next = false }) == DIALOG_RESULT.QUIT then
                return
            end
            if me:dialog(npc, text('SCRIPT_NPC_90_DF03D1EA', text('MAP_NAME_1763')), { prev = false, next = false }) == DIALOG_RESULT.QUIT then
                return
            end
            if me:dialog(npc, text('SCRIPT_NPC_90_03EB04E5'), { prev = false, next = false }) == DIALOG_RESULT.QUIT then
                return
            end
            if me:dialog(npc, text('SCRIPT_NPC_90_9DA5DB4D'), { prev = false, next = false }) == DIALOG_RESULT.QUIT then
                return
            end
            return
        end

        if q:completed() then
            if me:promotion() < 3 then
                npc_lib.reissue_quest_item(me, npc, '천성현의증표', { ['암흑왕의봉인'] = 1 }, id2item(20159):name())
            end
            return
        end


        if q:step() == 1 then
            local materials = { ['고대마법서\'상'] = 1, ['고대마법서\'하'] = 1 }
            if not me:has_items(materials) then
                me:dialog(npc, text('SCRIPT_NPC_90_C6265BDD'), { prev = false, next = false })
                return
            end

            if not me:rmitem(materials, ITEM_DELETE_TYPE.GIVE) then
                me:dialog(npc, text('SCRIPT_NPC_90_517D18E5'), { prev = false, next = false })
                return
            end
            q:step(2)

            local dialogs = {
                text('SCRIPT_NPC_90_2BFA224F', text('MAP_NAME_1763')),
                text('SCRIPT_NPC_90_00409133'),
                text('SCRIPT_NPC_90_A6676110'),
                text('SCRIPT_NPC_90_84C4EF07'),
                text('SCRIPT_NPC_90_3B0B8AF1'),
                text('SCRIPT_NPC_90_6ABD68ED'),
                text('SCRIPT_NPC_90_9DA74D5A'),
                text('SCRIPT_NPC_90_F1A858BE', text('MAP_NAME_1763'), id2mob(1048):name()),
                text('SCRIPT_NPC_90_B20A7249'),
                text('SCRIPT_NPC_90_2F8E1D9F'),
                text('SCRIPT_NPC_90_641433C7'),
                text('SCRIPT_NPC_90_1D23375A'),
            }
            for _, msg in ipairs(dialogs) do
                if me:dialog(npc, msg, { prev = false, next = true }) == DIALOG_RESULT.QUIT then
                    return
                end
            end
        end

        if q:step() == 2 then
            local materials = { ['암흑왕의봉인'] = 1 }
            if not me:has_items(materials) then
                me:dialog(npc, text('SCRIPT_NPC_90_6948B92B', id2item(20159):name()), { prev = false, next = false })
                return
            end

            if me:dialog(npc, text('SCRIPT_NPC_90_B4A9A1C0'), { prev = false, next = false }) == DIALOG_RESULT.QUIT then
                return
            end

            local code = me:exchange({ ['item'] = materials },
                { ['item'] = { ['천성현의증표'] = 1 } }
            )
            if code == enum.exchange_result.LACK_COST then
                me:dialog(npc, text('SCRIPT_NPC_90_28EE970E', id2item(20159):name()), { prev = false, next = false })
                return
            end
            if code == enum.exchange_result.LACK_CAPACITY then
                me:dialog(npc, text('SCRIPT_NPC_90_226D7A63'), { prev = false, next = false })
                return
            end
            q:complete()

            if me:dialog(npc, text('SCRIPT_NPC_90_8B52A81A'), { prev = false, next = false }) == DIALOG_RESULT.QUIT then
                return
            end
            if me:dialog(npc, text('SCRIPT_NPC_90_8F8A940C'), { prev = false, next = false }) == DIALOG_RESULT.QUIT then
                return
            end
        end
    end
}
