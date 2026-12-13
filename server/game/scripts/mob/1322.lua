-- mob: 주머니유성지

return {
    on_mob_attack = function(me, you)
        me:chat(text('SCRIPT_MOB_1129_31AC132C', id2mob(1129):name()), CHAT_TYPE.NORMAL, true)
    end
}
