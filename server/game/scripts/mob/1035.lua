-- mob: 도삭산암흑왕

return {
    on_mob_attack = function(me, you)
        me:chat(text('SCRIPT_MOB_1035_0AFD8A75'), CHAT_TYPE.NORMAL, true)
        return false
    end
}
