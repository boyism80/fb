-- npc: 크리스탈노인
local enum = require('lib.enum')
local MATERIAL = "크리스탈"
local RING_NAMES = { "크리스탈반지1", "크리스탈반지2", "크리스탈반지3", "크리스탈반지4", "크리스탈반지5" }

return {
    on_click = function(me, npc)
        if not me:has_items(MATERIAL, 1) then
            me:dialog(npc, text('SCRIPT_NPC_569_F6432C1E', name2item(MATERIAL):name()), { prev = false, next = false })
            return
        end

        ::NPC_570_0001::
        local d = me:dialog(npc, text('SCRIPT_NPC_569_215BD67D', name2item(MATERIAL):name()), { prev = false, next = true })
        if d == DIALOG_RESULT.QUIT then
            return
        end

        ::NPC_570_0002::
        local sel, btn = me:list(npc, text('SCRIPT_NPC_569_841EAB90', name2item(MATERIAL):name(), name2item(MATERIAL):name()), {
            id2item(5054):name(),
            id2item(5055):name(),
            id2item(5056):name(),
            id2item(5057):name(),
            id2item(5058):name(),
        }, { prev = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        if btn == DIALOG_RESULT.PREV then
            goto NPC_570_0001
        end
        if sel == nil then
            return
        end
        local need_count = sel
        local reward_name = RING_NAMES[sel]

        ::NPC_570_0003::
        d = me:dialog(npc, text('SCRIPT_NPC_569_1E7DBCDF', name2item(reward_name):name()), { prev = false, next = true })
        if d == DIALOG_RESULT.QUIT then
            return
        end

        ::NPC_570_0004::
        local confirm, confirm_btn = me:list(npc,
            text('SCRIPT_NPC_570_FE129676', name2item(MATERIAL):name(), need_count, name2item(reward_name):name()),
            { text('SCRIPT_NPC_570_2BFB52C7'), text('SCRIPT_NPC_570_C74D529C') }, { prev = true })
        if confirm_btn == DIALOG_RESULT.QUIT then
            return
        end
        if confirm_btn == DIALOG_RESULT.PREV then
            goto NPC_570_0003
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
