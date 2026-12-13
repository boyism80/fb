-- mob: 계피귀신

local LINES = {
    text('SCRIPT_MOB_1345_82185846'),
    text('SCRIPT_MOB_1345_4EB93FD8'),
    text('SCRIPT_MOB_1345_6368C11D'),
    text('SCRIPT_MOB_1345_A5E4454E'),
    text('SCRIPT_MOB_1345_44373159'),
}

return {
    on_mob_attack = function(me, you)
        if me == nil then
            return
        end
        if math.random(1, 3) == 1 then
            me:chat(LINES[math.random(1, #LINES)])
        end
    end,

    on_mob_die = function(me)
        if me == nil then
            return
        end
        me:chat(text('SCRIPT_MOB_1345_6C6FC0D3'))
    end,

    -- on_mob_action = function(me, you)
    -- end,

    -- on_mob_kill = function(me, mobs)
    -- end,

    -- on_mob_spell_hit = function(me, you, spell)
    -- end,
}
