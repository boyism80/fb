-- mob: 만월늑대인간

return {
    on_init = function(model)
        model:die('on_mob_die')
    end,

    on_mob_die = function(me)
        me:chat(text('SCRIPT_MOB_1128_B6346AA8'), CHAT_TYPE.NORMAL, false)
    end
}
