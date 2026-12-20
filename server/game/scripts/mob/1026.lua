-- mob: 도삭산해골왕

return {
    on_init = function(model)
        model:strike(1.0, 'on_strike')
    end,

    on_strike = function(me, you)
        me:chat(text('SCRIPT_MOB_1026_595DDC86'), CHAT_TYPE.NORMAL, true)
    end
}
