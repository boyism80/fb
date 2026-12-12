-- npc: 만리장성잡화상05
local enum = require('lib.enum')

return {
    on_click = function(me, npc)
        ::NPC_398_0000::
        local sel, btn = me:list(npc, text('SCRIPT_NPC_395_6AEC702A'), {
            text('SCRIPT_NPC_398_9F3E9722'),
            text('SCRIPT_NPC_398_1912E584'),
            text('SCRIPT_NPC_398_09D8082E'),
        }, { prev = false })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        if sel == nil then
            return
        end

        local options = {
            { required = { ["녹비약(소)"] = 1, ["동천지패"] = 1, ["동인패"] = 1 }, need_msg = "동천지패와 동인패를 합치기 위해선 '녹비약(소)'가 필요하다네.. 자네는 가지고 있지 않군.." },
            { required = { ["녹비약(소)"] = 1, ["동천인패"] = 1, ["동지패"] = 1 }, need_msg = "동천인패와 동지패를 합치기 위해선 '녹비약(소)'가 필요하다네.. 자네는 가지고 있지 않군.." },
            { required = { ["녹비약(소)"] = 1, ["동지인패"] = 1, ["동천패"] = 1 }, need_msg = "동지인패와 동천패를 합치기 위해선 '녹비약(소)'가 필요하다네.. 자네는 가지고 있지 않군.." },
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
            me:dialog(npc, opt.need_msg, { prev = false, next = false })
            goto NPC_398_0000
        elseif code == enum.exchange_result.LACK_CAPACITY then
            me:dialog(npc, text('SCRIPT_NPC_395_171F499D'), { prev = false, next = false })
            goto NPC_398_0000
        elseif reward == nil then
            me:dialog(npc, text('SCRIPT_NPC_395_EDD0591A'), { prev = false, next = false })
        else
            me:dialog(npc, text('SCRIPT_NPC_395_5788D17B'), { prev = false, next = false })
        end
        goto NPC_398_0000
    end
}
