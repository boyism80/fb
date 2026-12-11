-- spell: 무장
-- 무장 캐스팅
local spell = require('lib.spell')

-- 무장 버프 효과

-- 무장 버프 해제 효과

return {
    on_cast = function(me, you, sp)
        local mp = 30
        local sound = 8
        local effect = 110
        local buff_time = 180
        if spell.buff_cast(me, you, sp, { mp = mp, sound = sound, effect = effect }) then
            you:buff(sp, buff_time, me)
        end
    end,

    on_buff = function(me, sp)
        me:buff_defense(me:buff_defense() - 10)
    end,

    on_unbuff = function(me, sp)
        me:buff_defense(me:buff_defense() + 10)
    end,

    -- on_concast = function(me, sp)
    -- end
}
