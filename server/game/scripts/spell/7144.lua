-- spell: 죽시

local spell = require('lib.spell')

return {
    on_cast = function(me, sp)
        spell.mob_attack_front(me, sp, {
            damage = math.random(1000, 1500),
            effect = 124,
            sound  = 405,
            delay  = 4,
        })
    end,
}
