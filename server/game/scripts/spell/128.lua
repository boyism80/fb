-- spell: 소림후둔갑술
local spell = require('lib.spell')

return {
    on_cast = function(me, sp, name)
        local looks = {
            ['흑혈후'] = { look = name2mob('흑혈후'):look(), color = 10 },
            ['흑선문후'] = { look = name2mob('흑선문후'):look(), color = 0 },
            ['흡혈비후'] = { look = name2mob('흡혈비후'):look(), color = 0 }
        }
        local entry = looks[name]
        if entry == nil then
            me:message('변신 가능한 동물')
            me:message('흑혈후, 흑선문후, 흡혈비후')
            return
        end
        if spell.buff_cast(me, me, sp, { mp = 30, sound = 25, effect = 3 }) then
            me:buff(sp, 60)
            me:mimic({ disguise = entry.look, armor_color = entry.color })
        end
    end,

    on_unbuff = function(me, sp)
        me:mimic(nil)
    end,
}
