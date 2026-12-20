-- item: 얼음칼

local spell = require('lib.spell')

return {
    -- on_wear = function(me, item)
    -- end,

    -- on_unwear = function(me, item)
    -- end,

    -- on_concast = function(me, item)
    -- end,

    on_init = function(model)
        model:strike(0.3, 'on_strike')
    end,

    on_strike = function(me, you)
        if you:isbuff(table.unpack(spell.relative_buff_name('마비'))) then
            return
        end

        you:sound(70)
        you:effect(1)
        you:buff('마비', 20, me)
    end
}
