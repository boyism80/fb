-- item: 낡은연애편지

return {
    on_activated = function(me, item)
        local model = item:model()
        local button = nil
        ::ON_ACTIVATED_10249_001::
        button = me:dialog(model, text('SCRIPT_ITEM_10249_9A27573C'), { prev = false, next = true })
        if button == DIALOG_RESULT.QUIT then
            return
        end
        ::ON_ACTIVATED_10249_002::
        button = me:dialog(model,
            text('SCRIPT_ITEM_10249_03A5590B'),
            { prev = true, next = true })
        if button == DIALOG_RESULT.QUIT then
            return
        end

        if button == DIALOG_RESULT.PREV then
            goto ON_ACTIVATED_10249_001
        end
        ::ON_ACTIVATED_10249_003::
        button = me:dialog(model, text('SCRIPT_ITEM_10249_7541AAE5'), { prev = true, next = false })
        if button == DIALOG_RESULT.PREV then
            goto ON_ACTIVATED_10249_002
        end
    end,

    -- on_deactivated = function(me, item)
    -- end,

    -- on_concast = function(me, item)
    -- end,

    -- on_attack = function(me, item)
    -- end
}
