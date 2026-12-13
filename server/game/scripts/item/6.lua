-- item: 낙랑의두루마리6

local enum = require('lib.enum')

local function quiz_wrong_and_exit(me, model, wrong_msg)

    if me:dialog(model, wrong_msg, { prev = false, next = true }) == DIALOG_RESULT.QUIT then
        return
    end

    me:dialog(model, text('SCRIPT_ITEM_6_0A809849'), { prev = false, next = false })

end

return {
    on_activated = function(me, item)
        local model = item:model()
        local btn

        if me:level() < 3 then
            me:dialog(model, text('SCRIPT_ITEM_6_CFD67919'), { prev = false, next = true })
            return
        end

        ::ON_ACTIVATED_6_0000::
        btn = me:dialog(model,
            text('SCRIPT_ITEM_6_EE730A75', id2item(13):name()),
            { prev = false, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        ::ON_ACTIVATED_6_0001::
        btn = me:dialog(model, text('SCRIPT_ITEM_6_506463C1'), { prev = true, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        if btn == DIALOG_RESULT.PREV then
            goto ON_ACTIVATED_6_0000
        end

        local sel1, list_btn = me:list(model, text('SCRIPT_ITEM_6_4B33DFBF'), { '1) i', '2) o', '3) b' },
            { prev = false })
        if list_btn == DIALOG_RESULT.QUIT then
            return
        end
        if sel1 ~= 3 then
            quiz_wrong_and_exit(me, model, text('SCRIPT_ITEM_6_B7DCC532'))
            return
        end
        if me:dialog(model, text('SCRIPT_ITEM_6_1BF5A774'),
                { prev = false, next = true }) == DIALOG_RESULT.QUIT then
            return
        end

        local sel2, list_btn2 = me:list(model, text('SCRIPT_ITEM_6_5AB45C30'),
            { text('SCRIPT_ITEM_6_BAB7EC53'), text('SCRIPT_ITEM_6_4632F3F3'), text('SCRIPT_ITEM_6_E811496A') }, { prev = false })
        if list_btn2 == DIALOG_RESULT.QUIT then
            return
        end
        if sel2 ~= 3 then
            quiz_wrong_and_exit(me, model, text('SCRIPT_ITEM_6_E819B2A1'))
            return
        end
        if me:dialog(model, text('SCRIPT_ITEM_6_F4B4B813'), { prev = false, next = true }) == DIALOG_RESULT.QUIT then
            return
        end

        local sel3, list_btn3 = me:list(model, text('SCRIPT_ITEM_6_706E833F'),
            { text('SCRIPT_ITEM_6_0672AAE7'), text('SCRIPT_ITEM_6_D7C5F82C'), text('SCRIPT_ITEM_6_89FF3977') }, { prev = false })
        if list_btn3 == DIALOG_RESULT.QUIT then
            return
        end
        if sel3 ~= 3 then
            quiz_wrong_and_exit(me, model, text('SCRIPT_ITEM_6_44A473FC'))
            return
        end
        if me:dialog(model, text('SCRIPT_ITEM_6_923CF315'), { prev = false, next = true }) == DIALOG_RESULT.QUIT then
            return
        end

        local sel4, list_btn4 = me:list(model, text('SCRIPT_ITEM_6_7E26DFC2'),
            { '1) F1', '2) F2', '3) F10' }, { prev = false })
        if list_btn4 == DIALOG_RESULT.QUIT then
            return
        end
        if sel4 ~= 1 then
            quiz_wrong_and_exit(me, model, text('SCRIPT_ITEM_6_E08CDA36'))
            return
        end

        if me:dialog(model, text('SCRIPT_ITEM_6_BCE1EE68'), { prev = false, next = true }) == DIALOG_RESULT.QUIT then
            return
        end
        if me:dialog(model, text('SCRIPT_ITEM_6_F9337504', id2item(13):name()), { prev = false, next = true }) == DIALOG_RESULT.QUIT then
            return
        end

        local give_exp = (me:level() < 5)
        local code = me:exchange({ ['item'] = { ['낙랑의두루마리6'] = 1 } },
            { ['item'] = { ['낙랑의두루마리7'] = 1, ['초심자의반지'] = 1 }, ['exp'] = give_exp and 400 or 0 }
        )
        if code == enum.exchange_result.LACK_CAPACITY then
            me:dialog(model, text('SCRIPT_ITEM_1_3CB4E680'), { prev = false, next = false })
            return
        end
        if code ~= enum.exchange_result.OK then
            return
        end
        if give_exp then
            me:dialog(model, text('SCRIPT_ITEM_6_68D627EE', id2item(13):name(), id2item(7):name()), { prev = false, next = true })
        else
            me:dialog(model, text('SCRIPT_ITEM_6_8A33C2DD', id2item(13):name(), id2item(7):name()), { prev = false, next = true })
        end
    end,

    -- on_deactivated = function(me, item)
    -- end,

    -- on_concast = function(me, item)
    -- end,

    -- on_attack = function(me, item)
    -- end
}
