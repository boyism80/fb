-- spell: 소림경수둔갑술
local spell = require('lib.spell')

return {
    on_cast = function(me, sp, name)
        local looks = {
            ['녹묘'] = { look = name2mob('녹묘'):look(), color = 10 },
            ['녹코뿔소'] = { look = name2mob('녹코뿔소'):look(), color = 0 },
            ['녹악어'] = { look = name2mob('녹악어'):look(), color = 0 },
            ['녹살쾡이'] = { look = name2mob('녹살괭이'):look(), color = 0 }
        }
        local entry = looks[name]
        if entry == nil then
            me:message('변신 가능한 동물')
            me:message('녹묘, 녹코뿔소, 녹악어, 녹살괭이')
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
