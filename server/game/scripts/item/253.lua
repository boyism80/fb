-- item: 용마제오검

return {
    -- on_wear = function(me, item)
    -- end,

    -- on_unwear = function(me, item)
    -- end,

    -- on_concast = function(me, item)
    -- end,

    on_init = function(model)
        model:strike(0.40, 'on_strike')
    end,

    on_strike = function(me, you)
        me:cast(you, '용마제오격')
    end
}
