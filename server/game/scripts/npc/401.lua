-- npc: 만리장성잡화상08
local enum = require('lib.enum')

return {
    on_click = function(me, npc)
        local required = { ["녹비약(중)"] = 1, ["은천패"] = 1, ["은지패"] = 1, ["은인패"] = 1 }

        ::NPC_401_0000::
        local sel, btn = me:list(npc, text('SCRIPT_NPC_395_6AEC702A'), {
            text('SCRIPT_NPC_401_A6BFD478'),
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
            if math.random(1, 100) <= 60 then
                reward = { ['item'] = { ["은천지인패"] = 1 } }
            end
            local code = me:exchange({ ['item'] = required }, reward)
            if code == enum.exchange_result.LACK_COST then
                if not me:has_items({ ["은천패"] = 1, ["은지패"] = 1, ["은인패"] = 1 }) then
                    me:dialog(npc, text('SCRIPT_NPC_401_DA2C0189'), { prev = false, next = false })
                else
                    me:dialog(npc, text('SCRIPT_NPC_401_292B30DC'), { prev = false, next = false })
                end
                goto NPC_401_0000
            elseif code == enum.exchange_result.LACK_CAPACITY then
                me:dialog(npc, text('SCRIPT_NPC_401_5FC24E2D'), { prev = false, next = false })
                goto NPC_401_0000
            elseif reward == nil then
                me:dialog(npc, text('SCRIPT_NPC_395_EDD0591A'), { prev = false, next = false })
            else
                me:dialog(npc, text('SCRIPT_NPC_395_5788D17B'), { prev = false, next = false })
            end
        elseif sel == 2 then
            me:dialog(npc, text('SCRIPT_NPC_401_1E17A24F'),
                { prev = false, next = false })
        end
        goto NPC_401_0000
    end
}
