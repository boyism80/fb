-- spell: 무성격파

local spell = require('lib.spell')

return {
    on_cast = function(me, you, sp)
        spell.mob_attack(me, you, sp, {
            damage = math.random(150000, 300000),
            effect = 147,
            sound  = 4,
            delay  = 8,
        })
    end,
}
