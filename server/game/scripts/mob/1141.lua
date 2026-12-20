-- mob: 해골왕

return {
    on_init = function(model)
        model:die('on_mob_die')
        model:strike(1.0, 'on_strike')
    end,

    on_strike = function(me, you)
        me:chat(text('SCRIPT_MOB_1026_595DDC86'), CHAT_TYPE.NORMAL, true)
    end,

    on_mob_die = function(me)
        local lines = {
            text('SCRIPT_MOB_1141_C64A1546'),
            text('SCRIPT_MOB_1141_0994A3EE'),
        }
        me:chat(lines[math.random(#lines)], CHAT_TYPE.NORMAL, true)
    end
}
