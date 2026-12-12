-- spell: 금수
-- 금수 캐스팅
local spell = require('lib.spell')

-- 금수 버프 효과
-- 금수 버프 해제 효과

return {
    on_cast = function(me, sp, name)
        local mobs = {
            ['고양이'] = 183 + 0x7FFF,
            ['새끼돼지'] = id2mob(74):look(),
            ['돼지'] = id2mob(18):look(),
            ['강아지'] = id2mob(6):look(),
            ['누렁이'] = id2mob(7):look()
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
