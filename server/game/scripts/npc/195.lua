-- npc: 부여-섬뱃사공
local ferry_boat = require('lib.ferry_boat')

return {
    on_click = function(me, npc)
        ferry_boat.disembark(me, npc, 1744, {
            home = text('SCRIPT_NPC_195_34AA45F5'),
            away = text('SCRIPT_NPC_195_AE958DAA', text('MAP_NAME_1596')),
        })
    end
}
