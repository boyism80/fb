-- spell: 탈명사식'지
local spell = require('lib.spell')

return {
    on_cast = function(me, you, sp)
        local damage = math.floor(me:mp() * 1.5)
        local mp = me:mp() // 2
        local sound = 73
        local effect = 156
        local delay = 120
        if spell.damage(me, you, sp, { damage = damage, mp = mp, sound = sound, effect = effect }) and me:is(OBJECT_TYPE.CHARACTER) then
            me:spell(sp):delay(delay)
        end
    end,
}
