-- mob: 운랑

return {
    on_init = function(model)
        model:strike(1.0, 'on_strike')
    end,

    on_strike = function(me, you)
        me:chat(text('SCRIPT_MOB_1047_862DF34D'), CHAT_TYPE.NORMAL, true)
    end
}
