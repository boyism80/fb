-- item: 용천제삼검

return {
    -- on_wear = function(me, item)
    -- end,

    -- on_unwear = function(me, item)
    -- end,

    -- on_concast = function(me, item)
    -- end,

    on_init = function(model)
        model:strike(0.30, 'on_strike')
    end,

    on_strike = function(me, you)
        me:cast(you, '용천제삼격')
    end
}
