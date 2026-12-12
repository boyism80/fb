-- spell: 소림천구둔갑술
local spell = require('lib.spell')

return {
    on_cast = function(me, sp, name)
        local looks = {
            ['외눈녹천구'] = { look = id2mob(140):look(), color = 0 },
            ['외눈청천구'] = { look = id2mob(143):look(), color = 17 },
            ['외눈황천구'] = { look = id2mob(141):look(), color = 5 }
        }
        local entry = looks[name]
        if entry == nil then
            me:message(text('SCRIPT_LIB_SPELL_C7CAEA1B'))
            me:message(text('SCRIPT_SPELL_127_38376194'))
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
