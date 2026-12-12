-- mob: 도삭산해골왕

return {
    on_mob_attack = function(me, you)
        me:chat(text('SCRIPT_MOB_1026_595DDC86'), CHAT_TYPE.NORMAL, true)
        return false
    end
}
