-- spell: 진흑룡소환

local spell = require('lib.spell')

return {
    on_cast = function(me, sp)
        spell.mob_attack_around(me, sp, {
            range  = 10,
            shout  = text('SCRIPT_MOB_1033_9DAFC797', sp:name()),
            damage = math.random(300000, 500000),
            effect = 185,
            sound  = 509,
            delay  = 8,
        })
    end,
}
