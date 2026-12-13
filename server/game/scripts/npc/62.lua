-- npc: 방물장수
local quest = require('lib.quest')
local enum = require('lib.enum')

local WATER_BOTTLE_PRICE = 150000
local VOUCHER_NAME = '물병보관증'
local BOTTLE_NAME = '물병'

return {
    on_click = function(me, npc)
        local q = me:quest(quest.QUEST_WATER_BOTTLE)

        if q == nil then
            local btn = me:dialog(npc, text('SCRIPT_NPC_62_9444324F'), { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            local sel = me:list(npc, text('SCRIPT_NPC_62_D3C484B4'), { text('MESSAGE_YES'), text('MESSAGE_NO') }, { prev = false })
            if sel == nil or sel ~= 1 then
                return
            end
            if me:mkitem(VOUCHER_NAME, 1) == nil then
                me:dialog(npc, text('SCRIPT_NPC_62_27BC3EB6', id2item(10244):name()), { prev = false, next = false })
                return
            end
            q = me:start_quest(quest.QUEST_WATER_BOTTLE)
            if q == nil then
                me:dialog(npc, text('SCRIPT_LIB_COMMAND_DA988D5F'), { prev = false, next = false })
                return
            end
            me:dialog(npc, text('SCRIPT_NPC_62_9365E36A'), { prev = false, next = false })
            return
        end

        if q:completed() then
            me:dialog(npc, text('SCRIPT_NPC_62_D1232F72'), { prev = false, next = false })
            return
        end

        local btn = me:dialog(npc, text('SCRIPT_NPC_62_38D56EFE'), { prev = false, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end

        local code = me:exchange({ ['item'] = { [VOUCHER_NAME] = 1 }, ['money'] = WATER_BOTTLE_PRICE },
            { ['item'] = { [BOTTLE_NAME] = 1 } }
        )
        if code == enum.exchange_result.LACK_COST then
            if not me:has_items(VOUCHER_NAME, 1) then
                me:dialog(npc, text('SCRIPT_NPC_62_EB42A914', id2item(10244):name()), { prev = false, next = false })
            else
                me:dialog(npc, text('SCRIPT_NPC_62_EA47C35C'), { prev = false, next = false })
            end
            return
        end
        if code == enum.exchange_result.LACK_CAPACITY then
            me:dialog(npc, text('SCRIPT_NPC_62_31CD43A6'), { prev = false, next = false })
            return
        end
        q:complete()
        me:dialog(npc, text('SCRIPT_NPC_62_5EFE8301'), { prev = false, next = false })
    end
}
