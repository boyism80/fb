-- spell: 무성운파

local spell = require('lib.spell')

return {
    on_cast = function(me, you, sp)
        spell.mob_attack(me, you, sp, {
            damage = math.random(10000, 20000),
            effect = 147,
            sound  = 4,
            delay  = 4,
        })
    end,
}
