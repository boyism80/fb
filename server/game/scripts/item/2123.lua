-- item: 투명구두

return {
    -- on_wear = function(me, item)
    -- end,

    -- on_unwear = function(me, item)
    -- end,

    on_concast = function(me, item)
        me:cast('자동투명')
    end,

    on_init = function(model)
        model:concast('on_concast')
    end
}
