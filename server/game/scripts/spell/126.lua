-- spell: 소림경수둔갑술
local spell = require('lib.spell')

return {
    on_cast = function(me, sp, name)
        local looks = {
            ['녹묘'] = { look = id2mob(119):look(), color = 10 },
            ['녹코뿔소'] = { look = id2mob(523):look(), color = 0 },
            ['녹악어'] = { look = id2mob(130):look(), color = 0 },
            ['녹살쾡이'] = { look = id2mob(136):look(), color = 0 }
        }
        local entry = looks[name]
        if entry == nil then
            me:message(text('SCRIPT_LIB_SPELL_C7CAEA1B'))
            me:message(text('SCRIPT_SPELL_126_351F5CD2'))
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
