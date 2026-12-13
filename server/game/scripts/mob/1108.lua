-- mob: 진룡


return {
    on_mob_action = function(me, you)
        return false
    end,


    on_mob_die = function(me)
        local lines = {
            text('SCRIPT_MOB_1108_87118FEA'),
            text('SCRIPT_MOB_1108_4481FD70'),
        }
        me:chat(lines[math.random(#lines)], CHAT_TYPE.NORMAL, true)
    end

    -- on_mob_attack = function(me, you)
    -- end,

    -- on_mob_kill = function(me, mobs)
    -- end,

    -- on_mob_spell_hit = function(me, you, spell)
    -- end,
}
