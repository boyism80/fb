-- spell: 회전탈명'개

local spell = require('lib.spell')

return {
    on_cast = function(me, you, sp)
        spell.mob_attack(me, you, sp, {
            damage = math.random(5000, 8000),
            effect = 170,
            sound  = 8,
            delay  = 4,
        })
    end,
}
