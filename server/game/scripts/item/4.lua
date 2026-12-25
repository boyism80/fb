-- item: 낙랑의두루마리4

local quest = require('lib.quest')

local enum = require('lib.enum')

local HUNTING_MAPS = {

    ['부여왕초보사냥1'] = true,

    ['장훈왕초보사냥1'] = true,

    ['읍루왕초보사냥1'] = true,

    ['만번한왕초보사냥1'] = true,

    ['천안궁왕초보사냥1'] = true,

    ['상곡왕초보사냥1'] = true,

    ['어양왕초보사냥1'] = true,

    ['관령왕초보사냥1'] = true,

    ['범안왕초보사냥1'] = true,

    ['평양왕초보사냥1'] = true,

    ['졸본왕초보사냥1'] = true,

    ['숙군왕초보사냥1'] = true,

    ['선양왕초보사냥1'] = true,

    ['집안왕초보사냥1'] = true,

    ['산해왕초보사냥1'] = true,

    ['신성왕초보사냥1'] = true,

    ['용성왕초보사냥1'] = true,

    ['후연왕초보사냥1'] = true,

    ['개주왕초보사냥1'] = true,

    ['동부여왕초보사냥1'] = true,

    ['송원왕초보사냥1'] = true,

    ['고구려왕초보사냥1'] = true,

}

return {
    on_activated = function(me, item)
        local q = me:quest(quest.QUEST_NAKRANG4)
        local btn
        local model = item:model()

        if q == nil or q:completed() then
            ::ON_ACTIVATED_4_0000::
            btn = me:dialog(model,
                text('SCRIPT_ITEM_4_0B82597F', id2item(4000):name()),
                { prev = false, next = true, wide = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            ::ON_ACTIVATED_4_0001::
            btn = me:dialog(model, text('SCRIPT_ITEM_4_5242F697'), { prev = true, next = true, wide = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            if btn == DIALOG_RESULT.PREV then
                goto ON_ACTIVATED_4_0000
            end
            if q == nil then
                q = me:start_quest(quest.QUEST_NAKRANG4)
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

        local map = me:map()
        local hunting = false
        for map_name in pairs(HUNTING_MAPS) do
            if map ~= nil and map:model():named(map_name) then
                hunting = true
            end
        end
        if not hunting then
            ::ON_ACTIVATED_4_0002::
            btn = me:dialog(model,
                text('SCRIPT_ITEM_4_7A5B69C3'),
                { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            btn = me:dialog(model, text('SCRIPT_ITEM_4_B6B6AFAD'), { prev = true, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            if btn == DIALOG_RESULT.PREV then
                goto ON_ACTIVATED_4_0002
            end
            return
        end

        ::ON_ACTIVATED_4_0003::
        btn = me:dialog(model, text('SCRIPT_ITEM_4_F465E9F0'), { prev = false, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        btn = me:dialog(model, text('SCRIPT_ITEM_4_F9337504', id2item(4000):name()), { prev = true, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        if btn == DIALOG_RESULT.PREV then
            goto ON_ACTIVATED_4_0003
        end

        local give_exp = (me:level() < 5)
        local code = me:exchange({ ['item'] = { ['낙랑의두루마리4'] = 1 } },
            { ['item'] = { ['낙랑의두루마리5'] = 1, ['노란비서'] = 10 }, ['exp'] = give_exp and 100 or 0 }
        )
        if code == enum.exchange_result.LACK_CAPACITY then
            me:dialog(model, text('SCRIPT_ITEM_1_3CB4E680'), { prev = false, next = false })
            return
        end
        if code ~= enum.exchange_result.OK then
            return
        end

        q:complete()
        if give_exp then
            me:dialog(model, text('SCRIPT_ITEM_4_DC0C759A', id2item(4000):name(), id2item(5):name()), { prev = false, next = true })
        else
            me:dialog(model, text('SCRIPT_ITEM_4_8A33C2DD', id2item(4000):name(), id2item(5):name()), { prev = false, next = true })
        end
    end,

    -- on_concast = function(me, item)
    -- end,

    -- on_init = function(model)
    -- end
}
