-- spell: 파천난무

local spell = require('lib.spell')

return {
    on_cast = function(me, sp)
        spell.mob_attack_front(me, sp, {
            damage = math.random(10000, 14000),
            effect = 69,
            sound  = 90,
            delay  = 4,
        })
    end,
}
