-- spell: 폭염진화

local spell = require('lib.spell')

return {
    on_cast = function(me, you, sp)
        spell.mob_attack(me, you, sp, {
            damage = math.random(30000, 40000),
            effect = 112,
            sound  = 8,
            delay  = 4,
        })
    end,
}
