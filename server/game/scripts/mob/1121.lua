-- mob: 폭염왕


return {
    on_mob_action = function(me, you)
        return false
    end,


    on_mob_die = function(me)
        me:chat(text('SCRIPT_MOB_1121_1E31E8F8'), CHAT_TYPE.NORMAL, false)
    end

    -- on_mob_attack = function(me, you)
    -- end,

    -- on_mob_kill = function(me, mobs)
    -- end,

    -- on_mob_spell_hit = function(me, you, spell)
    -- end,
}
