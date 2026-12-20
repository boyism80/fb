-- mob: 변태

return {
    on_init = function(model)
        model:strike(1.0, 'on_strike')
    end,

    on_strike = function(me, you)
        me:chat(text('SCRIPT_MOB_1177_DAD4D057'), CHAT_TYPE.BLUE, false)
    end
}
