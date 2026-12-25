-- spell: 금수
-- 금수 캐스팅
local spell = require('lib.spell')

-- 금수 버프 효과
-- 금수 버프 해제 효과

return {
    on_cast = function(me, sp, name)
        local mobs = {
            { name = text('SCRIPT_SPELL_2002_A132A94F'), look = 183 + 0x7FFF },
            { name = text('SCRIPT_SPELL_2002_5D451416'), look = id2mob(74):look() },
            id2mob(18),
            id2mob(6),
            id2mob(7)
        }

        local mp = 30
        local effect = 3
        local sound = 25
        local buff_time = 60
        spell.disguise(me, mobs, name, sp, { mp = mp, sound = sound, effect = effect, buff_time = buff_time })
    end,

    -- on_buff = function(me, sp)
    -- end,

    on_unbuff = function(me, sp)
        me:mimic(nil)
    end,

    -- on_concast = function(me, sp)
    -- end
}
