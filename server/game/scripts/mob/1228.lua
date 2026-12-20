-- mob: 망퉁산

return {
    on_init = function(model)
        model:strike(1.0, 'on_strike')
    end,

    on_strike = function(me, you)
        me:chat(text('SCRIPT_MOB_1228_240E61E1'), CHAT_TYPE.NORMAL, true)
    end
}
