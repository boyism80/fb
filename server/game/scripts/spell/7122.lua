-- spell: 폭룡소환

local spell = require('lib.spell')

return {
    on_cast = function(me, sp)
        spell.mob_attack_around(me, sp, {
            range  = 10,
            shout  = text('SCRIPT_MOB_1033_9DAFC797', sp:name()),
            damage = math.random(250000, 400000),
            effect = 118,
            sound  = 8,
            delay  = 8,
        })
    end,
}
