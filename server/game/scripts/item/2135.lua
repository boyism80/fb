-- item: 보무의목걸이

return {
    -- on_wear = function(me, item)
    -- end,

    -- on_unwear = function(me, item)
    -- end,

    on_concast = function(me, item)
        me:cast('자동무장')
        me:cast('자동보호')
    end,

    on_init = function(model)
        model:concast('on_concast')
    end
}
