-- spell: 태샅진동

local spell = require('lib.spell')

return {
    on_cast = function(me, you, sp)
        spell.mob_attack(me, you, sp, {
            action = 2,
            damage = math.random(18000, 26000),
            effect = 138,
            sound  = 8,
            delay  = 5,
        })
        sleep(780)
    end,
}
