-- map: 용왕용마의침소
local dragon_weapon = require('lib.dragon_weapon')

return {
    on_init = function(model)
        model:walk('on_lair_move')
    end,

    on_lair_move = dragon_weapon.on_lair_move,
}
