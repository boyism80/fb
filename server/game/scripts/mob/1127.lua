-- mob: 코가닌자'진

return {
    on_init = function(model)
        model:strike(1.0, 'on_strike')
    end,

    on_strike = function(me, you)
        me:chat(text('SCRIPT_MOB_1127_75A3C9BF'), CHAT_TYPE.NORMAL, true)
    end
}
