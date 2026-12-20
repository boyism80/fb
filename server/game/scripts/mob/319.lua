-- mob: 구미호

return {
    on_init = function(model)
        model:strike(1.0, 'on_strike')
    end,

    on_strike = function(me, you)
        local lines = {
            text('SCRIPT_MOB_319_6AA9C0B9', id2mob(319):name()),
            text('SCRIPT_MOB_319_1BDEFF34', id2mob(319):name()),
            text('SCRIPT_MOB_319_C8EE930B', id2mob(319):name()),
            text('SCRIPT_MOB_319_B81D607C', id2mob(319):name()),
        }
        me:chat(lines[math.random(#lines)], CHAT_TYPE.NORMAL, false)
    end
}
