-- spell: 진노폭염참

local spell = require('lib.spell')

return {
    on_cast = function(me, you, sp)
        spell.mob_attack(me, you, sp, {
            damage = math.random(1200000, 1500000),
            effect = 195,
            sound  = 500,
            delay  = 15,
        })
    end,
}
