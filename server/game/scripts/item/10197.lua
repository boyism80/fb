-- item: 표신궁고문서3

return {
    on_activated = function(me, item)
        local model = item:model()
        me:dialog(model, text('SCRIPT_ITEM_10195_75032F79'))
    end,

    -- on_deactivated = function(me, item)
    -- end,

    -- on_concast = function(me, item)
    -- end,

    -- on_attack = function(me, item)
    -- end
}
