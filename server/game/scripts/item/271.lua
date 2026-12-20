-- item: 용랑제오봉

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
        you:sound(40)
        you:effect(53)
        you:buff('용의제오주', 6, me)
    end
}
