-- spell: 쌍검회전

local spell = require('lib.spell')

return {
    on_cast = function(me, sp)
        spell.mob_attack_around(me, sp, {
            range  = 15,
            shout  = text('SCRIPT_MOB_1033_9DAFC797', sp:name()),
            damage = math.random(500000, 550000),
            effect = 67,
            sound  = 87,
            delay  = 8,
        })
    end,
}
