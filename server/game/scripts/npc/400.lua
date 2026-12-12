-- npc: 만리장성잡화상07
local enum = require('lib.enum')

return {
    on_click = function(me, npc)
        ::NPC_400_0000::
        local sel, btn = me:list(npc, text('SCRIPT_NPC_395_6AEC702A'), {
            text('SCRIPT_NPC_400_FDEB543A'),
            text('SCRIPT_NPC_400_817A67BD'),
            text('SCRIPT_NPC_400_8F7206D4'),
        }, { prev = false })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        if sel == nil then
            return
        end

        local options = {
            { required = { ["녹비약(대)"] = 1, ["금천지패"] = 1, ["금인패"] = 1 }, need_msg = "금천지패와 금인패를 합치기 위해선 '녹비약(대)'가 필요하다네.. 자네는 가지고 있지 않군.." },
            { required = { ["녹비약(대)"] = 1, ["금천인패"] = 1, ["금지패"] = 1 }, need_msg = "금천인패와 금지패를 합치기 위해선 '녹비약(대)'가 필요하다네.. 자네는 가지고 있지 않군.." },
            { required = { ["녹비약(대)"] = 1, ["금지인패"] = 1, ["금천패"] = 1 }, need_msg = "금지인패와 금천패를 합치기 위해선 '녹비약(대)'가 필요하다네.. 자네는 가지고 있지 않군.." },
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
            me:dialog(npc, opt.need_msg, { prev = false, next = false })
            goto NPC_400_0000
        elseif code == enum.exchange_result.LACK_CAPACITY then
            me:dialog(npc, text('SCRIPT_NPC_400_CD17AF31'), { prev = false, next = false })
            goto NPC_400_0000
        elseif reward == nil then
            me:dialog(npc, text('SCRIPT_NPC_395_EDD0591A'), { prev = false, next = false })
        else
            me:dialog(npc, text('SCRIPT_NPC_395_5788D17B'), { prev = false, next = false })
        end
        goto NPC_400_0000
    end
}
