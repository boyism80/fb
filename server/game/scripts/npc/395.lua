-- npc: 만리장성잡화상02
local enum = require('lib.enum')

return {
    on_click = function(me, npc)
        local required = { ["녹비약(소)"] = 1, ["동천패"] = 1, ["동지패"] = 1, ["동인패"] = 1 }

        ::NPC_395_0000::
        local sel, btn = me:list(npc, text('SCRIPT_NPC_395_6AEC702A'), {
            text('SCRIPT_NPC_395_0AE7D97E'),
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
            if math.random(1, 100) <= 75 then
                reward = { ['item'] = { ["동천지인패"] = 1 } }
            end
            local code = me:exchange({ ['item'] = required }, reward)
            if code == enum.exchange_result.LACK_COST then
                if not me:has_items({ ["동천패"] = 1, ["동지패"] = 1, ["동인패"] = 1 }) then
                    me:dialog(npc, text('SCRIPT_NPC_395_F14E0803'), { prev = false, next = false })
                else
                    me:dialog(npc, text('SCRIPT_NPC_395_94687198'), { prev = false, next = false })
                end
                goto NPC_395_0000
            elseif code == enum.exchange_result.LACK_CAPACITY then
                me:dialog(npc, text('SCRIPT_NPC_395_171F499D'), { prev = false, next = false })
                goto NPC_395_0000
            elseif reward == nil then
                me:dialog(npc, text('SCRIPT_NPC_395_EDD0591A'), { prev = false, next = false })
            else
                me:dialog(npc, text('SCRIPT_NPC_395_5788D17B'), { prev = false, next = false })
            end
        elseif sel == 2 then
            me:dialog(npc, text('SCRIPT_NPC_395_8F1C861F'), { prev = false, next = false })
        end
        goto NPC_395_0000
    end
}
