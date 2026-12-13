-- mob: 파괴왕


return {
    on_mob_action = function(me, you)
        return false
    end,


    on_mob_die = function(me)
        local lines = {
            text('SCRIPT_MOB_1130_B0389182'),
            text('SCRIPT_MOB_1130_5CCF5FE3'),
        }
        me:chat(lines[math.random(#lines)], CHAT_TYPE.NORMAL, false)
    end

    -- on_mob_attack = function(me, you)
    -- end,

    -- on_mob_kill = function(me, mobs)
    -- end,

    -- on_mob_spell_hit = function(me, you, spell)
    -- end,
}
