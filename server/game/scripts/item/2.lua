-- item: 낙랑의두루마리2

local quest = require('lib.quest')

local enum = require('lib.enum')

return {
    on_activated = function(me, item)
        local q = me:quest(quest.QUEST_NAKRANG2)
        local btn
        local model = item:model()

        if q == nil or q:completed() then
            ::ON_ACTIVATED_2_0000::
            btn = me:dialog(model,
                text('SCRIPT_ITEM_2_94449D50'),
                { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            ::ON_ACTIVATED_2_0001::
            btn = me:dialog(model,
                text('SCRIPT_ITEM_2_67A72E21'),
                { prev = true, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            if btn == DIALOG_RESULT.PREV then
                goto ON_ACTIVATED_2_0000
            end
            if q == nil then
                q = me:start_quest(quest.QUEST_NAKRANG2)
                if q == nil then
                    return
                end
            end
            q:step(1)
            q:progress(0)
            return
        end

        local step = q:step()
        if step ~= 1 then
            return
        end

        local progress = q:progress()
        if progress < 2 then
            me:dialog(model, text('SCRIPT_ITEM_2_ED4A3BCE'), { prev = true, next = false })
            return
        end

        if me:dialog(model, text('SCRIPT_ITEM_2_1703B66C'), { prev = false, next = true }) == DIALOG_RESULT.QUIT then
            return
        end

        local give_exp = (me:level() < 5)
        local code = me:exchange({ ['item'] = { ['낙랑의두루마리2'] = 1 } },
            { ['item'] = { ['낙랑의두루마리3'] = 1, ['초심자의목도'] = 1 }, ['exp'] = give_exp and 50 or 0 }
        )
        if code == enum.exchange_result.LACK_CAPACITY then
            me:dialog(model, text('SCRIPT_ITEM_1_3CB4E680'), { prev = false, next = false })
            return
        end
        if code ~= enum.exchange_result.OK then
            return
        end

        q:progress(0)
        q:complete()
        if give_exp then
            me:dialog(model, text('SCRIPT_ITEM_2_89C6AEBD', id2item(3):name()), { prev = false, next = true })
        else
            me:dialog(model, text('SCRIPT_ITEM_2_8C6839ED', id2item(3):name()), { prev = true, next = true })
        end
    end,

    -- on_deactivated = function(me, item)
    -- end,

    -- on_concast = function(me, item)
    -- end,

    -- on_attack = function(me, item)
    -- end
}
