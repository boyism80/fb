-- spell: 혼돈
local spell = require('lib.spell')

return {
    on_cast = function(me, you, sp)
        local mp = 100
        local sound = 70
        local effect = 34
        local target = spell.debuff_cast(me, you, sp, { mp = mp, sound = sound, effect = effect })
        if target then
            if target:is(OBJECT_TYPE.MOB) then
                if math.random(1, 100) >= 40 then
                    return
                end
                target:buff(sp, 2, me)
            else
                target:buff(sp, 7, me)
            end
        end
    end,

    on_buff = function(me, sp)
        me:confused(true)
    end,

    on_unbuff = function(me, sp)
        me:confused(false)
    end,
}
