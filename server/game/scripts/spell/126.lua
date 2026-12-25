-- spell: 소림경수둔갑술
local spell = require('lib.spell')

return {
    on_cast = function(me, sp, name)
        local forms = {
            { mob = id2mob(119), color = 10 },
            { mob = id2mob(523), color = 0 },
            { mob = id2mob(130), color = 0 },
            { mob = id2mob(136), color = 0 },
        }
        local entry = nil
        local names = {}
        for _, form in ipairs(forms) do
            names[#names + 1] = form.mob:name()
            if name ~= nil and form.mob:named(name, { locale = locale() }) then
                entry = { look = form.mob:look(), color = form.color }
            end
        end
        if entry == nil then
            me:message(text('SCRIPT_LIB_SPELL_C7CAEA1B'))
            me:message(table.concat(names, ', '))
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
