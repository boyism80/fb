-- spell: 투명
-- 투명 캐스팅
local spell = require('lib.spell')

-- 투명 버프 효과
-- 투명 버프 해제 효과

return {
    on_cast = function(me, sp)
        local mp = 0
        local sound = 28
        local effect = 20
        local buff_time = 180
        if spell.buff_cast(me, me, sp, { mp = mp, sound = sound, effect = effect }) then
            me:state(STATE.CLOACK)
            me:buff(sp, buff_time)
        end
    end,

    on_buff = function(me, sp, buff)
        buff:strike({ rate = 8, fade_hit = true })
    end,

    on_unbuff = function(me, sp)
        spell.uncloak(me)
    end,

    -- on_concast = function(me, sp)
    -- end
}
