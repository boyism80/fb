-- spell: 헬파이어'왕

local spell = require('lib.spell')

return {
    on_cast = function(me, sp)
        spell.mob_attack_front(me, sp, {
            damage = math.random(3000, 5000),
            effect = 69,
            sound  = 90,
            delay  = 4,
        })
    end,
}
