-- mob: 유성지

return {
    on_mob_attack = function(me, you)
        me:chat(text('SCRIPT_MOB_1129_31AC132C', id2mob(1129):name()), CHAT_TYPE.NORMAL, true)
        return false
    end,

    on_mob_die = function(me)
        me:chat(text('SCRIPT_MOB_1129_2DC565EF'), CHAT_TYPE.NORMAL, true)
    end
}
