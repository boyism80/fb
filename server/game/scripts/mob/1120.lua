-- mob: 현랑귀랑

return {
    on_init = function(model)
        model:strike(0.2, 'on_strike')
    end,

    on_strike = function(me, you)
        me:chat(text('SCRIPT_MOB_1119_EDAD8AC6'))
    end,
}
