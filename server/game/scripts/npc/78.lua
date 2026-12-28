-- npc: 고용상인
local hired_merchant = require('lib.hired_merchant')

return {
    on_click = function(me, npc)
        hired_merchant.handle(me, npc)
    end
}
