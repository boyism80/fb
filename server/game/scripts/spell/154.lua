-- spell: 현무금강진
local spell = require('lib.spell')

return {
    on_cast = function(me, sp)
        spell.cast_shinsoo_diamond_jin(me, sp, {
            effect = 38,
            persist = 120,
            delay = 255,
        })
    end,

    -- on_buff = function(me, sp)
    -- end,

    -- on_unbuff = function(me, sp)
    -- end,

    -- on_concast = function(me, sp)
    -- end
}
