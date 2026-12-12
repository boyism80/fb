-- spell: 청룡마법진
local spell = require('lib.spell')

local CURSE_AC = 105

return {
    on_cast = function(me, you, sp)
        spell.cast_shinsoo_magic_jin(me, you, sp, {
            effect = 83,
            persist = 120,
            delay = 255,
        })
    end,

    on_buff = function(me, sp)
        spell.buff_shinsoo_magic_jin(me, sp, CURSE_AC)
    end,

    on_unbuff = function(me, sp)
        spell.unbuff_shinsoo_magic_jin(me, sp, CURSE_AC)
    end,

    -- on_concast = function(me, sp)
    -- end
}
