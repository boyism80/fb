-- npc: 만리장성잡화상05
local enum = require('lib.enum')

return {
    on_click = function(me, npc)
        ::NPC_398_0000::
        local sel, btn = me:list(npc, text('SCRIPT_NPC_395_6AEC702A'), {
            text('SCRIPT_NPC_398_4F4359CD', id2item(10020):name(), id2item(10180):name()),
            text('SCRIPT_NPC_398_4F4359CD', id2item(10023):name(), id2item(10017):name()),
            text('SCRIPT_NPC_398_4F4359CD', id2item(10191):name(), id2item(10014):name()),
        }, { prev = false })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        if sel == nil then
            return
        end

        local options = {
            { required = { ["녹비약(소)"] = 1, ["동천지패"] = 1, ["동인패"] = 1 }, need_msg = text('SCRIPT_NPC_398_03533292', id2item(10020):name(), id2item(10180):name(), id2item(10011):name()) },
            { required = { ["녹비약(소)"] = 1, ["동천인패"] = 1, ["동지패"] = 1 }, need_msg = text('SCRIPT_NPC_398_03533292', id2item(10023):name(), id2item(10017):name(), id2item(10011):name()) },
            { required = { ["녹비약(소)"] = 1, ["동지인패"] = 1, ["동천패"] = 1 }, need_msg = text('SCRIPT_NPC_398_03533292', id2item(10191):name(), id2item(10014):name(), id2item(10011):name()) },
        }

        if sel < 1 or sel > 3 then
            goto NPC_398_0000
        end

        local opt = options[sel]
        local required = opt.required

        local reward = nil
        if math.random(1, 100) <= 75 then
            reward = { ['item'] = { ["동천지인패"] = 1 } }
        end
        local code = me:exchange({ ['item'] = required }, reward)
        if code == enum.exchange_result.LACK_COST then
            if me:dialog(npc, opt.need_msg, { prev = false, next = true }) == DIALOG_RESULT.QUIT then
                return
            end
            goto NPC_398_0000
        elseif code == enum.exchange_result.LACK_CAPACITY then
            if me:dialog(npc, text('SCRIPT_NPC_395_B7870060', id2item(10026):name()), { prev = false, next = true }) == DIALOG_RESULT.QUIT then
                return
            end
            goto NPC_398_0000
        elseif reward == nil then
            if me:dialog(npc, text('SCRIPT_NPC_395_EDD0591A'), { prev = false, next = true }) == DIALOG_RESULT.QUIT then
                return
            end
        else
            if me:dialog(npc, text('SCRIPT_NPC_395_5788D17B'), { prev = false, next = true }) == DIALOG_RESULT.QUIT then
                return
            end
        end
        goto NPC_398_0000
    end
}
