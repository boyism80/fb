-- spell: 반탄공
local spell = require('lib.spell')

return {
    on_cast = function(me, sp)
        local mp = 0
        local sound = 96
        local effect = 74
        local buff_time = 30
        local delay = 61
        if spell.buff_cast(me, me, sp, { mp = mp, sound = sound, effect = effect }) then
            me:buff(sp, buff_time)
            if me:is(OBJECT_TYPE.CHARACTER) then
                me:spell(sp):delay(delay)
            end
        end
    end,
}
