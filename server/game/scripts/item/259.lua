-- item: 용천제이검

return {
    -- on_wear = function(me, item)
    -- end,

    -- on_unwear = function(me, item)
    -- end,

    -- on_concast = function(me, item)
    -- end,

    on_init = function(model)
        model:strike(0.25, 'on_strike')
    end,

    on_strike = function(me, you)
        me:cast(you, '용천제이격')
    end
}
