-- spell: 청룡마령참
-- 청룡마령참 캐스팅

local spell = require('lib.spell')

return {
    on_cast = function(me, you, sp)
        spell.mob_attack(me, you, sp, {
            action = 3,
            damage = 100000000,
            effect = 137,
            sound  = 8,
            delay  = 15,
        })
    end,
}
