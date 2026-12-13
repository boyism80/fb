-- npc: 만리장성잡화상11
local enum = require('lib.enum')

return {
    on_click = function(me, npc)
        local required = { ["녹비약(대)"] = 1, ["금천패"] = 1, ["금지패"] = 1, ["금인패"] = 1 }

        ::NPC_404_0000::
        local sel, btn = me:list(npc, text('SCRIPT_NPC_395_6AEC702A'), {
            text('SCRIPT_NPC_404_F193D112', id2item(10016):name(), id2item(10019):name(), id2item(10182):name()),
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
                    if me:dialog(npc, text('SCRIPT_NPC_404_19C0E8BF', id2item(10016):name(), id2item(10019):name(), id2item(10182):name()), { prev = false, next = true }) == DIALOG_RESULT.QUIT then
                        return
                    end
                else
                    if me:dialog(npc, text('SCRIPT_NPC_404_759B266C', id2item(10028):name(), id2item(10013):name()), { prev = false, next = true }) == DIALOG_RESULT.QUIT then
                        return
                    end
                end
                goto NPC_404_0000
            elseif code == enum.exchange_result.LACK_CAPACITY then
                if me:dialog(npc, text('SCRIPT_NPC_400_B7870060', id2item(10028):name()), { prev = false, next = true }) == DIALOG_RESULT.QUIT then
                    return
                end
                goto NPC_404_0000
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
        goto NPC_404_0000
    end
}
