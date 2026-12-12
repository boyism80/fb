-- npc: 만리장성잡화상13
local enum = require('lib.enum')

return {
    on_click = function(me, npc)
        ::NPC_406_0000::
        local sel, btn = me:list(npc, text('SCRIPT_NPC_395_6AEC702A'), {
            text('SCRIPT_NPC_406_487A4A84'),
            text('SCRIPT_NPC_406_B9D75CE8'),
            text('SCRIPT_NPC_406_6178BFA3'),
        }, { prev = false })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        if sel == nil then
            return
        end

        local options = {
            { required = { ["녹비약(중)"] = 1, ["은천지패"] = 1, ["은인패"] = 1 }, need_msg = "은천지패와 은인패를 합치기 위해선 '녹비약(중)'가 필요하다네.. 자네는 가지고 있지 않군.." },
            { required = { ["녹비약(중)"] = 1, ["은천인패"] = 1, ["은지패"] = 1 }, need_msg = "은천인패와 은지패를 합치기 위해선 '녹비약(중)'가 필요하다네.. 자네는 가지고 있지 않군.." },
            { required = { ["녹비약(중)"] = 1, ["은지인패"] = 1, ["은천패"] = 1 }, need_msg = "은지인패와 은천패를 합치기 위해선 '녹비약(중)'가 필요하다네.. 자네는 가지고 있지 않군.." },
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
            me:dialog(npc, opt.need_msg, { prev = false, next = false })
            goto NPC_406_0000
        elseif code == enum.exchange_result.LACK_CAPACITY then
            me:dialog(npc, text('SCRIPT_NPC_401_5FC24E2D'), { prev = false, next = false })
            goto NPC_406_0000
        elseif reward == nil then
            me:dialog(npc, text('SCRIPT_NPC_395_EDD0591A'), { prev = false, next = false })
        else
            me:dialog(npc, text('SCRIPT_NPC_395_5788D17B'), { prev = false, next = false })
        end
        goto NPC_406_0000
    end
}
