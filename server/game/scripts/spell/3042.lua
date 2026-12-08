-- spell: 성려멸주
local spell = require('lib.spell')

return {
    on_cast = function(me, you, sp)
        local damage = (me:maxmp() // 10) + (me:int() * 200)
        local mp = me:maxmp() // 5
        local sound = 700
        local effect = 215
        spell.damage(me, you, sp, { damage = damage, mp = mp, sound = sound, effect = effect })
    end,
}
