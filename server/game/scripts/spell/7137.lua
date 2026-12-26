-- spell: 태형검파

local spell = require('lib.spell')

return {
    on_cast = function(me, sp)
        spell.mob_attack_around(me, sp, {
            range  = 16,
            shout  = text('SCRIPT_MOB_1033_9DAFC797', sp:name()),
            damage = math.random(250000, 300000),
            effect = 9,
            sound  = 18,
            delay  = 8,
        })
    end,
}
