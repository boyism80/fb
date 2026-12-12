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

        if q == nil or q:completed() then
            ::ON_ACTIVATED_5_0000::
            btn = me:dialog(model,
                '<임무>\n 토끼와 다람쥐 사냥\n\n<내용>\n 이제, 사냥터에 왔으니 사냥을 해 봐야지요!!\n주변에, \'토끼\'와 \'다람쥐\'가 보이실 것입니다.\n일단 몬스터 앞에 서서 스페이스바를\n연타하시면 마구 공격합니다. \'토끼\' 5마리와\n\'다람쥐\' 5마리씩 사냥해보세요~\n\n<보상>\n 초심자의귀마개, 경험치 200 (레벨5미만)',
                { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            ::ON_ACTIVATED_5_0001::
            btn = me:dialog(model, text('SCRIPT_ITEM_5_D970E43C'),
                { prev = true, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            if btn == DIALOG_RESULT.PREV then
                goto ON_ACTIVATED_5_0000
            end
            btn = me:dialog(model, text('SCRIPT_ITEM_5_599A92CD'),
                { prev = true, next = true })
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
            btn = me:dialog(model, text('SCRIPT_ITEM_5_446BA7AE'), { prev = false, next = true })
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
                me:dialog(model, text('SCRIPT_ITEM_5_8BB1EFA7'), { prev = false, next = true })
            else
                me:dialog(model, text('SCRIPT_ITEM_5_4DED9CAB'), { prev = false, next = true })
            end
            return
        end

        ::ON_ACTIVATED_5_0003::
        btn = me:dialog(model, text('SCRIPT_ITEM_5_AA955B99', rabbit, GOAL, squirrel, GOAL),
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

    -- on_deactivated = function(me, item)
    -- end,

    -- on_concast = function(me, item)
    -- end,

    -- on_attack = function(me, item)
    -- end
}
