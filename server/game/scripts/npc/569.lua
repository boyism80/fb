-- npc: 수정노인
local enum = require('lib.enum')
local MATERIAL = "수정"
local RING_NAMES = { "수정반지1", "수정반지2", "수정반지3", "수정반지4", "수정반지5" }

return {
    on_click = function(me, npc)
        if not me:has_items(MATERIAL, 1) then
            me:dialog(npc, text('SCRIPT_NPC_569_F6432C1E', MATERIAL), { prev = false, next = false })
            return
        end

        ::NPC_569_0001::
        local d = me:dialog(npc, text('SCRIPT_NPC_569_215BD67D', MATERIAL), { prev = false, next = true })
        if d == DIALOG_RESULT.QUIT then
            return
        end

        ::NPC_569_0002::
        local sel, btn = me:list(npc, text('SCRIPT_NPC_569_841EAB90', MATERIAL, MATERIAL), {
            text('SCRIPT_NPC_569_7D173B1D'),
            text('SCRIPT_NPC_569_E6E4767F'),
            text('SCRIPT_NPC_569_135ADB7D'),
            text('SCRIPT_NPC_569_B9B6B83E'),
            text('SCRIPT_NPC_569_69A8069D'),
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
        d = me:dialog(npc, text('SCRIPT_NPC_569_1E7DBCDF', reward_name), { prev = false, next = true })
        if d == DIALOG_RESULT.QUIT then
            return
        end

        ::NPC_569_0004::
        local confirm, confirm_btn = me:list(npc,
            "내게 " .. MATERIAL .. "을 " .. need_count .. "개 준다면 " .. reward_name .. "를 만들어주지... 어떻게 하겠는가?",
            { "만들어주세요.", "아니요...괜찮습니다." }, { prev = true })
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
            me:dialog(npc, text('SCRIPT_NPC_569_56B6A702', MATERIAL), { prev = false, next = false })
            return
        end
        if code == enum.exchange_result.LACK_CAPACITY then
            me:dialog(npc, text('SCRIPT_NPC_345_41956E2D', reward_name), { prev = false, next = false })
            return
        end
        me:dialog(npc, text('SCRIPT_NPC_569_FA6025B1', reward_name), { prev = false, next = false })
    end
}
