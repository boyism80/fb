-- item: 대장군의일기3

return {
    on_activated = function(me, item)
        local model = item:model()
        local button = nil

        ::ON_ACTIVATED_10203_001::
        button = me:dialog(model,
            text('SCRIPT_ITEM_10203_E2860FF2'),
            { prev = false, next = true })
        if button == DIALOG_RESULT.QUIT then
            return
        end
        ::ON_ACTIVATED_10203_002::
        button = me:dialog(model, text('SCRIPT_ITEM_10203_507A293C'), { prev = true, next = false })
        if button == DIALOG_RESULT.PREV then
            goto ON_ACTIVATED_10203_001
        end
    end,

    -- on_deactivated = function(me, item)
    -- end,

    -- on_concast = function(me, item)
    -- end,

    -- on_attack = function(me, item)
    -- end
}
