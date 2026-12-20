-- mob: 묵룡


return {

    on_mob_die = function(me)
        local lines = {
            text('SCRIPT_MOB_1106_87118FEA'),
            text('SCRIPT_MOB_1106_4481FD70'),
        }
        me:chat(lines[math.random(#lines)], CHAT_TYPE.NORMAL, true)
    end,

    on_init = function(model)
        model:die('on_mob_die')
    end,

    -- on_mob_kill = function(me, mobs)
    -- end,

    -- on_mob_spell_hit = function(me, you, spell)
    -- end,
}
