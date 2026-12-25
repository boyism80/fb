-- spell: 해일

local spell = require('lib.spell')

return {
    on_cast = function(me, sp)
        spell.mob_attack_around(me, sp, {
            action = ACTION.ATTACK,
            range  = 10,
            damage = math.random(15000, 30000),
            effect = 99,
            sound  = 5,
            delay  = 5,
        })
    end,
}
