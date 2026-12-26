-- spell: 노루공격

local spell = require('lib.spell')

return {
    on_cast = function(me, you, sp)
        spell.mob_attack(me, you, sp, {
            damage = math.random(10000, 13000),
            effect = 31,
            sound  = 4,
            delay  = 4,
        })
    end,
}
