-- spell: 헬파이어'범

local spell = require('lib.spell')

return {
    on_cast = function(me, you, sp)
        spell.mob_attack(me, you, sp, {
            damage = math.random(2000, 3000),
            effect = 8,
            sound  = 73,
            delay  = 4,
        })
    end,
}
