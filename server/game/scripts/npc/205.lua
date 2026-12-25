-- npc: 부여-일본섬뱃사공
local ferry_boat = require('lib.ferry_boat')

return {
    on_click = function(me, npc)
        ferry_boat.disembark(me, npc, 1822, {
            home = text('SCRIPT_NPC_195_34AA45F5'),
            away = text('SCRIPT_NPC_205_A1A0971C'),
        })
    end
}
