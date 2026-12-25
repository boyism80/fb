-- spell: 혼륜수렁

local spell = require('lib.spell')

return {
    on_cast = function(me, you, sp)
        spell.mob_attack(me, you, sp, {
            damage = math.random(1000, 1500),
            effect = 147,
            sound  = 8,
            delay  = 4,
        })
    end,
}
