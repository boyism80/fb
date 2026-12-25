-- spell: 뇌성빙목

local spell = require('lib.spell')

return {
    on_cast = function(me, you, sp)
        spell.mob_attack(me, you, sp, {
            damage = math.random(1500, 2000),
            effect = 147,
            sound  = 8,
            delay  = 4,
        })
    end,
}
