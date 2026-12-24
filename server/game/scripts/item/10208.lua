-- item: 대장군의일기통합본

return {
    on_activated = function(me, item)
        local model = item:model()
        local button = nil
        ::ON_ACTIVATED_10208_001::
        button = me:dialog(model,
            text('SCRIPT_ITEM_10208_3BCD1CBC'),
            { prev = false, next = true, wide = true })
        if button == DIALOG_RESULT.QUIT then
            return
        end

        ::ON_ACTIVATED_10208_002::
        button = me:dialog(model,
            text('SCRIPT_ITEM_10208_A1185F51'),
            { prev = true, next = true, wide = true })
        if button == DIALOG_RESULT.QUIT then
            return
        end

        if button == DIALOG_RESULT.PREV then
            goto ON_ACTIVATED_10208_001
        end
        ::ON_ACTIVATED_10208_003::
        button = me:dialog(model,
            text('SCRIPT_ITEM_10208_6B105CA7'),
            { prev = true, next = true, wide = true })
        if button == DIALOG_RESULT.QUIT then
            return
        end

        if button == DIALOG_RESULT.PREV then
            goto ON_ACTIVATED_10208_002
        end
        ::ON_ACTIVATED_10208_004::
        button = me:dialog(model, text('SCRIPT_ITEM_10202_B21E7CB6'),
            { prev = true, next = true, wide = true })
        if button == DIALOG_RESULT.QUIT then
            return
        end

        if button == DIALOG_RESULT.PREV then
            goto ON_ACTIVATED_10208_003
        end
        ::ON_ACTIVATED_10208_005::
        button = me:dialog(model,
            text('SCRIPT_ITEM_10208_E2860FF2'),
            { prev = true, next = true, wide = true })
        if button == DIALOG_RESULT.QUIT then
            return
        end

        if button == DIALOG_RESULT.PREV then
            goto ON_ACTIVATED_10208_004
        end
        ::ON_ACTIVATED_10208_006::
        button = me:dialog(model, text('SCRIPT_ITEM_10203_507A293C'), { prev = true, next = true, wide = true })
        if button == DIALOG_RESULT.QUIT then
            return
        end

        if button == DIALOG_RESULT.PREV then
            goto ON_ACTIVATED_10208_005
        end
        ::ON_ACTIVATED_10208_007::
        button = me:dialog(model,
            text('SCRIPT_ITEM_10208_0A35850A'),
            { prev = true, next = true, wide = true })
        if button == DIALOG_RESULT.QUIT then
            return
        end

        if button == DIALOG_RESULT.PREV then
            goto ON_ACTIVATED_10208_006
        end
        ::ON_ACTIVATED_10208_008::
        button = me:dialog(model,
            text('SCRIPT_ITEM_10208_79F7ED89'),
            { prev = true, next = true, wide = true })
        if button == DIALOG_RESULT.QUIT then
            return
        end

        if button == DIALOG_RESULT.PREV then
            goto ON_ACTIVATED_10208_007
        end
        ::ON_ACTIVATED_10208_009::
        button = me:dialog(model,
            text('SCRIPT_ITEM_10208_4136F7AC'),
            { prev = true, next = true, wide = true })
        if button == DIALOG_RESULT.QUIT then
            return
        end

        if button == DIALOG_RESULT.PREV then
            goto ON_ACTIVATED_10208_008
        end
        ::ON_ACTIVATED_10208_010::
        button = me:dialog(model,
            text('SCRIPT_ITEM_10208_A6D6794E'),
            { prev = true, next = true, wide = true })
        if button == DIALOG_RESULT.QUIT then
            return
        end

        if button == DIALOG_RESULT.PREV then
            goto ON_ACTIVATED_10208_009
        end
        ::ON_ACTIVATED_10208_011::
        button = me:dialog(model,
            text('SCRIPT_ITEM_10208_3C3EAD65'),
            { prev = true, next = true, wide = true })
        if button == DIALOG_RESULT.QUIT then
            return
        end

        if button == DIALOG_RESULT.PREV then
            goto ON_ACTIVATED_10208_010
        end
        ::ON_ACTIVATED_10208_012::
        button = me:dialog(model,
            text('SCRIPT_ITEM_10208_FF56511E'),
            { prev = true, next = false, wide = true })
        if button == DIALOG_RESULT.PREV then
            goto ON_ACTIVATED_10208_011
        end
    end,

    -- on_concast = function(me, item)
    -- end,

    -- on_init = function(model)
    -- end
}
