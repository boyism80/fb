-- npc: 고구려-섬뱃사공
local ferry_boat = require('lib.ferry_boat')

return {
    on_click = function(me, npc)
        ferry_boat.disembark(me, npc, 1746, {
            home = text('SCRIPT_NPC_197_B9797E80'),
            away = text('SCRIPT_NPC_195_AE958DAA', text('MAP_NAME_1596')),
        })
    end
}
