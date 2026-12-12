-- npc: 만리장성잡화상11
local enum = require('lib.enum')

return {
    on_click = function(me, npc)
        local required = { ["녹비약(대)"] = 1, ["금천패"] = 1, ["금지패"] = 1, ["금인패"] = 1 }

        ::NPC_404_0000::
        local sel, btn = me:list(npc, text('SCRIPT_NPC_395_6AEC702A'), {
            text('SCRIPT_NPC_404_5903405B'),
            text('SCRIPT_NPC_395_61231FAE'),
        }, { prev = false })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        if sel == nil then
            return
        end

        if sel == 1 then
            local reward = nil
            if math.random(1, 100) <= 50 then
                reward = { ['item'] = { ["금천지인패"] = 1 } }
            end
            local code = me:exchange({ ['item'] = required }, reward)
            if code == enum.exchange_result.LACK_COST then
                if not me:has_items({ ["금천패"] = 1, ["금지패"] = 1, ["금인패"] = 1 }) then
                    me:dialog(npc, text('SCRIPT_NPC_404_F6C0D0C6'), { prev = false, next = false })
                else
                    me:dialog(npc, text('SCRIPT_NPC_404_30EFCF6D'), { prev = false, next = false })
                end
                goto NPC_404_0000
            elseif code == enum.exchange_result.LACK_CAPACITY then
                me:dialog(npc, text('SCRIPT_NPC_400_CD17AF31'), { prev = false, next = false })
                goto NPC_404_0000
            elseif reward == nil then
                me:dialog(npc, text('SCRIPT_NPC_395_EDD0591A'), { prev = false, next = false })
            else
                me:dialog(npc, text('SCRIPT_NPC_395_5788D17B'), { prev = false, next = false })
            end
        elseif sel == 2 then
            me:dialog(npc, text('SCRIPT_NPC_395_8F1C861F'), { prev = false, next = false })
        end
        goto NPC_404_0000
    end
}
