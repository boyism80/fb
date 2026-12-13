-- npc: 만리장성잡화상08
local enum = require('lib.enum')

return {
    on_click = function(me, npc)
        local required = { ["녹비약(중)"] = 1, ["은천패"] = 1, ["은지패"] = 1, ["은인패"] = 1 }

        ::NPC_401_0000::
        local sel, btn = me:list(npc, text('SCRIPT_NPC_395_6AEC702A'), {
            text('SCRIPT_NPC_401_F193D112', id2item(10015):name(), id2item(10018):name(), id2item(10181):name()),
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
                    if me:dialog(npc, text('SCRIPT_NPC_401_19C0E8BF', id2item(10015):name(), id2item(10018):name(), id2item(10181):name()), { prev = false, next = true }) == DIALOG_RESULT.QUIT then
                        return
                    end
                else
                    if me:dialog(npc, text('SCRIPT_NPC_401_292B30DC'), { prev = false, next = true }) == DIALOG_RESULT.QUIT then
                        return
                    end
                end
                goto NPC_401_0000
            elseif code == enum.exchange_result.LACK_CAPACITY then
                if me:dialog(npc, text('SCRIPT_NPC_401_B7870060', id2item(10027):name()), { prev = false, next = true }) == DIALOG_RESULT.QUIT then
                    return
                end
                goto NPC_401_0000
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
            if me:dialog(npc, text('SCRIPT_NPC_401_1E17A24F'),
                    { prev = false, next = true }) == DIALOG_RESULT.QUIT then
                return
            end
        end
        goto NPC_401_0000
    end
}
