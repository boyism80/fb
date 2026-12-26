-- spell: 자기정화

local spell = require('lib.spell')

return {
    on_cast = function(me, sp)
        spell.mob_cleanse(me, {
            { debuff = '혼마술', effect = 49, sound = 77 },
            { debuff = '저주', effect = 22, sound = 67 },
        })
    end,
}
