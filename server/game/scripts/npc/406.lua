-- npc: 만리장성잡화상13
local enum = require('lib.enum')

return {
    on_click = function(me, npc)
        ::NPC_406_0000::
        local sel, btn = me:list(npc, text('SCRIPT_NPC_395_6AEC702A'), {
            text('SCRIPT_NPC_406_4F4359CD', id2item(10021):name(), id2item(10181):name()),
            text('SCRIPT_NPC_406_4F4359CD', id2item(10024):name(), id2item(10018):name()),
            text('SCRIPT_NPC_406_4F4359CD', id2item(10192):name(), id2item(10015):name()),
        }, { prev = false })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        if sel == nil then
            return
        end

        local options = {
            { required = { ["녹비약(중)"] = 1, ["은천지패"] = 1, ["은인패"] = 1 }, need_msg = text('SCRIPT_NPC_406_03533292', id2item(10021):name(), id2item(10181):name(), id2item(10012):name()) },
            { required = { ["녹비약(중)"] = 1, ["은천인패"] = 1, ["은지패"] = 1 }, need_msg = text('SCRIPT_NPC_406_03533292', id2item(10024):name(), id2item(10018):name(), id2item(10012):name()) },
            { required = { ["녹비약(중)"] = 1, ["은지인패"] = 1, ["은천패"] = 1 }, need_msg = text('SCRIPT_NPC_406_03533292', id2item(10192):name(), id2item(10015):name(), id2item(10012):name()) },
        }

        if sel < 1 or sel > 3 then
            goto NPC_406_0000
        end

        local opt = options[sel]
        local required = opt.required

        local reward = nil
        if math.random(1, 100) <= 60 then
            reward = { ['item'] = { ["은천지인패"] = 1 } }
        end
        local code = me:exchange({ ['item'] = required }, reward)
        if code == enum.exchange_result.LACK_COST then
            if me:dialog(npc, opt.need_msg, { prev = false, next = true }) == DIALOG_RESULT.QUIT then
                return
            end
            goto NPC_406_0000
        elseif code == enum.exchange_result.LACK_CAPACITY then
            if me:dialog(npc, text('SCRIPT_NPC_401_B7870060', id2item(10027):name()), { prev = false, next = true }) == DIALOG_RESULT.QUIT then
                return
            end
            goto NPC_406_0000
        elseif reward == nil then
            if me:dialog(npc, text('SCRIPT_NPC_395_EDD0591A'), { prev = false, next = true }) == DIALOG_RESULT.QUIT then
                return
            end
        else
            if me:dialog(npc, text('SCRIPT_NPC_395_5788D17B'), { prev = false, next = true }) == DIALOG_RESULT.QUIT then
                return
            end
        end
        goto NPC_406_0000
    end
}
