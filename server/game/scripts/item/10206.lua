-- item: 대장군의일기6

return {
    on_activated = function(me, item)
        local model = item:model()
        local button = nil

        ::ON_ACTIVATED_10206_001::
        button = me:dialog(model,
            text('SCRIPT_ITEM_10206_3C3EAD65'),
            { prev = false, next = true })
        if button == DIALOG_RESULT.QUIT then
            return
        end
        ::ON_ACTIVATED_10206_002::
        button = me:dialog(model,
            text('SCRIPT_ITEM_10206_FF56511E'),
            { prev = true, next = false })
        if button == DIALOG_RESULT.PREV then
            goto ON_ACTIVATED_10206_001
        end
    end,

    -- on_deactivated = function(me, item)
    -- end,

    -- on_concast = function(me, item)
    -- end,

    -- on_attack = function(me, item)
    -- end
}
