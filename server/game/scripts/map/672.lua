-- map: 대방성입구
local quest = require('lib.quest')

return {
    -- on_map_init = function(me)
    -- end,

    on_map_move = function(me)
        quest.dongchung_insam_on_move(me, '동충하초', text('SCRIPT_MAP_672_CC3C9641', id2item(3103):name()))
    end,

    -- on_map_enter = function(me)
    -- end,

    -- on_map_leave = function(me)
    -- end
}
