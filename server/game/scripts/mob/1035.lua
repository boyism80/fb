-- mob: 도삭산암흑왕

return {
    on_init = function(model)
        model:strike(1.0, 'on_strike')
    end,

    on_strike = function(me, you)
        me:chat(text('SCRIPT_MOB_1035_0AFD8A75'), CHAT_TYPE.NORMAL, true)
    end
}
