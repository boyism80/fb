-- npc: 고구려-일본섬선원
local ferry_sailor = require('lib.ferry_sailor')
local server = require('lib.server')

return {
    on_click = function(me, npc)
        ferry_sailor.greet(me, npc, 1809, 'scripts/npc/206.lua')
    end,

    on_before_warp = function(me, name, count, delete_type)
        return server.pay_item(me, name, count, delete_type)
    end,
}
