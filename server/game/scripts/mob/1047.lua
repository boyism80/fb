-- mob: 운랑

return {
    on_mob_attack = function(me, you)
        me:chat(text('SCRIPT_MOB_1047_862DF34D'), CHAT_TYPE.NORMAL, true)
        return false
    end
}
