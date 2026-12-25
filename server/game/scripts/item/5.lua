-- item: 낙랑의두루마리5

local quest = require('lib.quest')

local enum = require('lib.enum')

local GOAL = 5

local function parse_param(param)

    if param == nil or param == '' then

        return 0, 0

    end

    local a, b = param:match('^(%d+),(%d+)$')

    if not a or not b then

        return 0, 0

    end

    return math.min(tonumber(a) or 0, GOAL), math.min(tonumber(b) or 0, GOAL)

end

local function set_param(q, squirrel, rabbit)

    q:param(string.format('%d,%d', math.min(squirrel, GOAL), math.min(rabbit, GOAL)))

end

return {
    on_activated = function(me, item)
        local q = me:quest(quest.QUEST_NAKRANG5)
        local btn
        local model = item:model()

        local squirrel_name = id2mob(1):name()
        if q == nil or q:completed() then
            ::ON_ACTIVATED_5_0000::
            btn = me:dialog(model,
                text('SCRIPT_ITEM_5_00487913', squirrel_name, squirrel_name, squirrel_name),
                { prev = false, next = true, wide = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            ::ON_ACTIVATED_5_0001::
            btn = me:dialog(model, text('SCRIPT_ITEM_5_D970E43C'),
                { prev = true, next = true, wide = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            if btn == DIALOG_RESULT.PREV then
                goto ON_ACTIVATED_5_0000
            end
            local acorn_name = id2item(3014):name()
            btn = me:dialog(model, text('SCRIPT_ITEM_5_113DE901', acorn_name, id2item(3018):name(), acorn_name),
                { prev = true, next = true, wide = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            if btn == DIALOG_RESULT.PREV then
                goto ON_ACTIVATED_5_0001
            end
            if q == nil then
                q = me:start_quest(quest.QUEST_NAKRANG5)
                if q == nil then
                    return
                end
            end
            q:step(1)
            set_param(q, 0, 0)
            return
        end

        local step = q:step()
        if step ~= 1 then
            return
        end

        local squirrel, rabbit = parse_param(q:param())

        if squirrel >= GOAL and rabbit >= GOAL then
            btn = me:dialog(model, text('SCRIPT_ITEM_5_F9337504', id2item(12):name()), { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            local give_exp = (me:level() < 5)
            local code = me:exchange({ ['item'] = { ['낙랑의두루마리5'] = 1 } },
                { ['item'] = { ['낙랑의두루마리6'] = 1, ['초심자의머리띠'] = 1 }, ['exp'] = give_exp and 200 or 0 }
            )
            if code == enum.exchange_result.LACK_CAPACITY then
                me:dialog(model, text('SCRIPT_ITEM_1_3CB4E680'), { prev = false, next = false })
                return
            end
            if code ~= enum.exchange_result.OK then
                return
            end

            set_param(q, 0, 0)
            q:complete()
            if give_exp then
                me:dialog(model, text('SCRIPT_ITEM_5_88BA3551', id2item(6):name()), { prev = false, next = true })
            else
                me:dialog(model, text('SCRIPT_ITEM_5_7D5FBDF1', id2item(6):name()), { prev = false, next = true })
            end
            return
        end

        ::ON_ACTIVATED_5_0003::
        btn = me:dialog(model, text('SCRIPT_ITEM_5_018590AE', rabbit, GOAL, squirrel, GOAL, squirrel_name),
            { prev = false, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        ::ON_ACTIVATED_5_0004::
        btn = me:dialog(model, text('SCRIPT_ITEM_5_0B1B64DE'), { prev = true, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        if btn == DIALOG_RESULT.PREV then
            goto ON_ACTIVATED_5_0003
        end
        btn = me:dialog(model, text('SCRIPT_ITEM_5_1FFA2C31'), { prev = true, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        if btn == DIALOG_RESULT.PREV then
            goto ON_ACTIVATED_5_0004
        end
    end,

    -- on_concast = function(me, item)
    -- end,

    -- on_init = function(model)
    -- end
}
