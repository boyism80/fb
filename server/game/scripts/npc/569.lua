-- npc: 수정노인
local enum = require('lib.enum')
local MATERIAL = "수정"
local RING_NAMES = { "수정반지1", "수정반지2", "수정반지3", "수정반지4", "수정반지5" }

return {
    on_click = function(me, npc)
        if not me:has_items(MATERIAL, 1) then
            me:dialog(npc, text('SCRIPT_NPC_569_F6432C1E', name2item(MATERIAL):name()), { prev = false, next = false })
            return
        end

        ::NPC_569_0001::
        local d = me:dialog(npc, text('SCRIPT_NPC_569_215BD67D', name2item(MATERIAL):name()), { prev = false, next = true })
        if d == DIALOG_RESULT.QUIT then
            return
        end

        ::NPC_569_0002::
        local sel, btn = me:list(npc, text('SCRIPT_NPC_569_841EAB90', name2item(MATERIAL):name(), name2item(MATERIAL):name()), {
            id2item(5049):name(),
            id2item(5050):name(),
            id2item(5051):name(),
            id2item(5052):name(),
            id2item(5053):name(),
        }, { prev = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        if btn == DIALOG_RESULT.PREV then
            goto NPC_569_0001
        end
        if sel == nil then
            return
        end
        local need_count = sel
        local reward_name = RING_NAMES[sel]

        ::NPC_569_0003::
        d = me:dialog(npc, text('SCRIPT_NPC_569_1E7DBCDF', name2item(reward_name):name()), { prev = false, next = true })
        if d == DIALOG_RESULT.QUIT then
            return
        end

        ::NPC_569_0004::
        local confirm, confirm_btn = me:list(npc,
            text('SCRIPT_NPC_569_FE129676', name2item(MATERIAL):name(), need_count, name2item(reward_name):name()),
            { text('SCRIPT_NPC_569_2BFB52C7'), text('SCRIPT_NPC_569_C74D529C') }, { prev = true })
        if confirm_btn == DIALOG_RESULT.QUIT then
            return
        end
        if confirm_btn == DIALOG_RESULT.PREV then
            goto NPC_569_0003
        end
        if confirm ~= 1 then
            me:dialog(npc, text('SCRIPT_NPC_569_29A3A71F'), { prev = false, next = false })
            return
        end

        local code = me:exchange({ ['item'] = { [MATERIAL] = need_count } },
            { ['item'] = { [reward_name] = 1 } }
        )
        if code == enum.exchange_result.LACK_COST then
            me:dialog(npc, text('SCRIPT_NPC_569_56B6A702', name2item(MATERIAL):name()), { prev = false, next = false })
            return
        end
        if code == enum.exchange_result.LACK_CAPACITY then
            me:dialog(npc, text('SCRIPT_NPC_345_41956E2D', name2item(reward_name):name()), { prev = false, next = false })
            return
        end
        me:dialog(npc, text('SCRIPT_NPC_569_FA6025B1', name2item(reward_name):name()), { prev = false, next = false })
    end
}
