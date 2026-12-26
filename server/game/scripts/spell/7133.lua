-- spell: 마비파동

local spell = require('lib.spell')

return {
    on_cast = function(me, sp)
        spell.mob_debuff_around(me, sp, {
            debuff = id2spell(3052),
            range  = 15,
            time   = 5,
            effect = 1,
            sound  = 70,
            delay  = 60,
            resist = RESIST.PARALYSIS,
        })
    end,
}
