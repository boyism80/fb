-- npc: 만리장성잡화상07
local enum = require('lib.enum')

return {
    on_click = function(me, npc)
        ::NPC_400_0000::
        local sel, btn = me:list(npc, text('SCRIPT_NPC_395_6AEC702A'), {
            text('SCRIPT_NPC_400_4F4359CD', id2item(10022):name(), id2item(10182):name()),
            text('SCRIPT_NPC_400_4F4359CD', id2item(10025):name(), id2item(10019):name()),
            text('SCRIPT_NPC_400_4F4359CD', id2item(10193):name(), id2item(10016):name()),
        }, { prev = false })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        if sel == nil then
            return
        end

        local options = {
            { required = { ["녹비약(대)"] = 1, ["금천지패"] = 1, ["금인패"] = 1 }, need_msg = text('SCRIPT_NPC_400_03533292', id2item(10022):name(), id2item(10182):name(), id2item(10013):name()) },
            { required = { ["녹비약(대)"] = 1, ["금천인패"] = 1, ["금지패"] = 1 }, need_msg = text('SCRIPT_NPC_400_03533292', id2item(10025):name(), id2item(10019):name(), id2item(10013):name()) },
            { required = { ["녹비약(대)"] = 1, ["금지인패"] = 1, ["금천패"] = 1 }, need_msg = text('SCRIPT_NPC_400_03533292', id2item(10193):name(), id2item(10016):name(), id2item(10013):name()) },
        }

        if sel < 1 or sel > 3 then
            goto NPC_400_0000
        end

        local opt = options[sel]
        local required = opt.required

        local reward = nil
        if math.random(1, 100) <= 50 then
            reward = { ['item'] = { ["금천지인패"] = 1 } }
        end
        local code = me:exchange({ ['item'] = required }, reward)
        if code == enum.exchange_result.LACK_COST then
            if me:dialog(npc, opt.need_msg, { prev = false, next = true }) == DIALOG_RESULT.QUIT then
                return
            end
            goto NPC_400_0000
        elseif code == enum.exchange_result.LACK_CAPACITY then
            if me:dialog(npc, text('SCRIPT_NPC_400_B7870060', id2item(10028):name()), { prev = false, next = true }) == DIALOG_RESULT.QUIT then
                return
            end
            goto NPC_400_0000
        elseif reward == nil then
            if me:dialog(npc, text('SCRIPT_NPC_395_EDD0591A'), { prev = false, next = true }) == DIALOG_RESULT.QUIT then
                return
            end
        else
            if me:dialog(npc, text('SCRIPT_NPC_395_5788D17B'), { prev = false, next = true }) == DIALOG_RESULT.QUIT then
                return
            end
        end
        goto NPC_400_0000
    end
}
