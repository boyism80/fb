-- mob: 유성지

return {
    on_init = function(model)
        model:die('on_mob_die')
        model:strike(1.0, 'on_strike')
    end,

    on_strike = function(me, you)
        me:chat(text('SCRIPT_MOB_1129_31AC132C', id2mob(1129):name()), CHAT_TYPE.NORMAL, true)
    end,

    on_mob_die = function(me)
        me:chat(text('SCRIPT_MOB_1129_2DC565EF'), CHAT_TYPE.NORMAL, true)
    end
}
