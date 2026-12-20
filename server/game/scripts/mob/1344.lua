-- mob: 후추귀신

local LINES = {
    text('SCRIPT_MOB_1344_83C3990B'),
    text('SCRIPT_MOB_1344_59B4C862'),
    text('SCRIPT_MOB_1344_A99F5B5A'),
    text('SCRIPT_MOB_1344_CAE7EE1F'),
    text('SCRIPT_MOB_1344_A0DA065C'),
}

return {
    on_init = function(model)
        model:die('on_mob_die')
        model:strike(1 / 3, 'on_strike')
    end,

    on_strike = function(me, you)
        me:chat(LINES[math.random(1, #LINES)])
    end,

    on_mob_die = function(me)
        if me == nil then
            return
        end
        me:chat(text('SCRIPT_MOB_1344_D909F357'))

        local map = me:map()
        if map == nil then
            return
        end
        local mx, my = me:position()
        for dx = -5, 5, 2 do
            for dy = -5, 5, 2 do
                if not (dx == 0 and dy == 0) then
                    map:mkitem("계피", mx + dx, my + dy)
                end
            end
        end
    end,

    -- on_mob_kill = function(me, mobs)
    -- end,

    -- on_mob_spell_hit = function(me, you, spell)
    -- end,
}
