-- item: 낙랑의두루마리7

local quest = require('lib.quest')

local enum = require('lib.enum')

local GOAL_LEVEL = 5

return {
    on_activated = function(me, item)
        local q = me:quest(quest.QUEST_NAKRANG7)
        local btn
        local model = item:model()

        if q == nil or q:completed() then
            ::ON_ACTIVATED_7_0000::
            btn = me:dialog(model,
                text('SCRIPT_ITEM_7_C70DE7E4', id2item(14):name()),
                { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            ::ON_ACTIVATED_7_0001::
            btn = me:dialog(model, text('SCRIPT_ITEM_7_73AC5595'), { prev = true, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            if btn == DIALOG_RESULT.PREV then
                goto ON_ACTIVATED_7_0000
            end
            if q == nil then
                q = me:start_quest(quest.QUEST_NAKRANG7)
                if q == nil then
                    return
                end
            end
            q:step(1)
            return
        end

        local step = q:step()
        if step ~= 1 then
            return
        end

        if me:level() >= GOAL_LEVEL then
            btn = me:dialog(model, text('SCRIPT_ITEM_7_F9337504', id2item(14):name()), { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            local code = me:exchange({ ['item'] = { ['낙랑의두루마리7'] = 1 } },
                { ['item'] = { ['낙랑의두루마리8'] = 1, ['초심자의방패'] = 1 } }
            )
            if code == enum.exchange_result.LACK_CAPACITY then
                me:dialog(model, text('SCRIPT_ITEM_1_3CB4E680'), { prev = false, next = false })
                return
            end
            if code ~= enum.exchange_result.OK then
                return
            end
            q:complete()
            me:dialog(model, text('SCRIPT_ITEM_7_8A33C2DD', id2item(14):name(), id2item(8):name()), { prev = false, next = true })
        else
            me:dialog(model, text('SCRIPT_ITEM_7_31DCEFF2'),
                { prev = false, next = true })
        end
    end,

    -- on_deactivated = function(me, item)
    -- end,

    -- on_concast = function(me, item)
    -- end,

    -- on_attack = function(me, item)
    -- end
}
