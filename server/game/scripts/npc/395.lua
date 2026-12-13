-- npc: 만리장성잡화상02
local enum = require('lib.enum')

return {
    on_click = function(me, npc)
        local required = { ["녹비약(소)"] = 1, ["동천패"] = 1, ["동지패"] = 1, ["동인패"] = 1 }

        ::NPC_395_0000::
        local sel, btn = me:list(npc, text('SCRIPT_NPC_395_6AEC702A'), {
            text('SCRIPT_NPC_395_F193D112', id2item(10014):name(), id2item(10017):name(), id2item(10180):name()),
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
                    if me:dialog(npc, text('SCRIPT_NPC_395_19C0E8BF', id2item(10014):name(), id2item(10017):name(), id2item(10180):name()), { prev = false, next = true }) == DIALOG_RESULT.QUIT then
                        return
                    end
                else
                    if me:dialog(npc, text('SCRIPT_NPC_395_759B266C', id2item(10026):name(), id2item(10011):name()), { prev = false, next = true }) == DIALOG_RESULT.QUIT then
                        return
                    end
                end
                goto NPC_395_0000
            elseif code == enum.exchange_result.LACK_CAPACITY then
                if me:dialog(npc, text('SCRIPT_NPC_395_B7870060', id2item(10026):name()), { prev = false, next = true }) == DIALOG_RESULT.QUIT then
                    return
                end
                goto NPC_395_0000
            elseif reward == nil then
                if me:dialog(npc, text('SCRIPT_NPC_395_EDD0591A'), { prev = false, next = true }) == DIALOG_RESULT.QUIT then
                    return
                end
            else
                if me:dialog(npc, text('SCRIPT_NPC_395_5788D17B'), { prev = false, next = true }) == DIALOG_RESULT.QUIT then
                    return
                end
            end
        elseif sel == 2 then
            if me:dialog(npc, text('SCRIPT_NPC_395_4C9DD265', id2npc(7):name()), { prev = false, next = true }) == DIALOG_RESULT.QUIT then
                return
            end
        end
        goto NPC_395_0000
    end
}
