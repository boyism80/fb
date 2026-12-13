-- item: 낙랑의두루마리3

local quest = require('lib.quest')

local enum = require('lib.enum')

local WEAPON_NAME = '초심자의목도'

return {
    on_activated = function(me, item)
        local q = me:quest(quest.QUEST_NAKRANG3)
        local btn
        local model = item:model()

        if q == nil or q:completed() then
            ::ON_ACTIVATED_3_0000::
            if me:gender() == GENDER.MALE then
                btn = me:dialog(model,
                    text('SCRIPT_ITEM_3_EA98B01E', id2item(10):name()),
                    { prev = false, next = true })
            else
                btn = me:dialog(model,
                    text('SCRIPT_ITEM_3_EA98B01E', id2item(11):name()),
                    { prev = false, next = true })
            end
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            if btn == DIALOG_RESULT.PREV then
                goto ON_ACTIVATED_3_0000
            end
            ::ON_ACTIVATED_3_0001::
            btn = me:dialog(model,
                text('SCRIPT_ITEM_3_09C33281'),
                { prev = true, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            if btn == DIALOG_RESULT.PREV then
                goto ON_ACTIVATED_3_0000
            end
            if q == nil then
                q = me:start_quest(quest.QUEST_NAKRANG3)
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

        local weapon = me:weapon()
        if weapon == nil or not weapon:model():named(WEAPON_NAME) then
            me:dialog(model, text('SCRIPT_ITEM_2_ED4A3BCE'), { prev = true, next = false })
            return
        end

        if me:gender() == GENDER.MALE then
            if me:dialog(model, text('SCRIPT_ITEM_3_F9337504', id2item(10):name()), { prev = false, next = true }) == DIALOG_RESULT.QUIT then
                return
            end
        else
            if me:dialog(model, text('SCRIPT_ITEM_3_F9337504', id2item(11):name()), { prev = false, next = true }) == DIALOG_RESULT.QUIT then
                return
            end
        end

        local armor_name = (me:gender() == GENDER.MALE) and '초심자의남자갑주' or '초심자의여자갑주'
        local give_exp = (me:level() < 5)
        local code = me:exchange({ ['item'] = { ['낙랑의두루마리3'] = 1 } },
            { ['item'] = { ['낙랑의두루마리4'] = 1, [armor_name] = 1 }, ['exp'] = give_exp and 50 or 0 }
        )
        if code == enum.exchange_result.LACK_CAPACITY then
            me:dialog(model, text('SCRIPT_ITEM_1_3CB4E680'), { prev = false, next = false })
            return
        end
        if code ~= enum.exchange_result.OK then
            return
        end

        q:complete()
        if me:gender() == GENDER.MALE then
            if give_exp then
                me:dialog(model, text('SCRIPT_ITEM_3_3C021C01', id2item(10):name(), id2item(4):name()), { prev = false, next = true })
            else
                ::ON_ACTIVATED_3_0002::
                btn = me:dialog(model, text('SCRIPT_ITEM_3_8A33C2DD', id2item(10):name(), id2item(4):name()), { prev = true, next = true })
                if btn == DIALOG_RESULT.QUIT then
                    return
                end
                if btn == DIALOG_RESULT.PREV then
                    goto ON_ACTIVATED_3_0002
                end
            end
        else
            if give_exp then
                me:dialog(model, text('SCRIPT_ITEM_3_3C021C01', id2item(11):name(), id2item(4):name()), { prev = false, next = true })
            else
                ::ON_ACTIVATED_3_0003::
                btn = me:dialog(model, text('SCRIPT_ITEM_3_8A33C2DD', id2item(11):name(), id2item(4):name()), { prev = true, next = true })
                if btn == DIALOG_RESULT.QUIT then
                    return
                end
                if btn == DIALOG_RESULT.PREV then
                    goto ON_ACTIVATED_3_0003
                end
            end
        end
    end,

    -- on_deactivated = function(me, item)
    -- end,

    -- on_concast = function(me, item)
    -- end,

    -- on_attack = function(me, item)
    -- end
}
