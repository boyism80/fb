-- mob: 진백호왕


return {

    on_mob_die = function(me)
        me:chat(text('SCRIPT_MOB_1049_B0C14610'), CHAT_TYPE.NORMAL, true)
    end,

    on_init = function(model)
        model:die('on_mob_die')
    end,

    -- on_mob_kill = function(me, mobs)
    -- end,

    -- on_mob_spell_hit = function(me, you, spell)
    -- end,
}
