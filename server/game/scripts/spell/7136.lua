-- spell: 녹정기류

local spell = require('lib.spell')

return {
    on_cast = function(me, sp)
        spell.mob_attack_around(me, sp, {
            range  = 16,
            shout  = text('SCRIPT_MOB_1033_9DAFC797', sp:name()),
            damage = math.random(350000, 400000),
            effect = 136,
            sound  = 8,
            delay  = 8,
        })
    end,
}
