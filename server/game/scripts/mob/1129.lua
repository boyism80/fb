-- mob: 유성지

return {
    on_init = function(model)
        model:die('on_mob_die')
    end,

    on_mob_die = function(me)
        me:chat(text('SCRIPT_MOB_1129_2DC565EF'), CHAT_TYPE.NORMAL, true)
    end
}
