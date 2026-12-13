-- npc: 건포상
local enum = require('lib.enum')

local ITEM_DEAD_CENTIPEDE = '죽은지네'
local ITEM_DRIED_CENTIPEDE = '말린지네'

return {
    on_click = function(me, npc)
        ::NPC_239_0001::
        local btn = me:dialog(npc, text('SCRIPT_NPC_239_1A659FC8'),
            { prev = false, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        ::NPC_239_0002::
        btn = me:dialog(npc, text('SCRIPT_NPC_239_BEFD9C81'), { prev = true, next = false })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        if btn == DIALOG_RESULT.PREV then
            goto NPC_239_0001
        end

        local item = me:item(ITEM_DEAD_CENTIPEDE)
        local count = 0
        if item ~= nil then
            count = item:count()
        end
        if count < 7 then
            me:dialog(npc, text('SCRIPT_NPC_239_17C232B2'), { prev = false, next = false })
            return
        end

        local rate
        if count >= 7 and count < 20 then
            rate = 30
        elseif count >= 20 and count < 50 then
            rate = 50
        elseif count >= 50 and count < 80 then
            rate = 70
        else
            rate = 90
        end
        if rate < 50 then
            rate = 50
        elseif rate > 100 then
            rate = 100
        end

        local r = math.random(1, 100)
        local reward = (r < rate) and { ['item'] = { [ITEM_DRIED_CENTIPEDE] = 1 } } or nil
        local code = me:exchange({ ['item'] = { [ITEM_DEAD_CENTIPEDE] = count } },
            reward
        )
        if code == enum.exchange_result.LACK_COST then
            me:dialog(npc, text('SCRIPT_NPC_239_17C232B2'), { prev = false, next = false })
            return
        end
        if code == enum.exchange_result.LACK_CAPACITY then
            me:dialog(npc, text('SCRIPT_NPC_239_F7CB305D', id2item(10258):name()), { prev = false, next = false })
            return
        end
        if reward ~= nil then
            local btn = me:dialog(npc, text('SCRIPT_NPC_239_7FE766AB'), { prev = false, next = false })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
        else
            me:dialog(npc, text('SCRIPT_NPC_239_34EBBF8C'), { prev = false, next = false })
        end
    end
}
