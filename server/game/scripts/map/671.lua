-- map: 국경지대
local quest = require('lib.quest')

return {
    -- on_map_init = function(me)
    -- end,

    on_map_move = function(me)
        quest.dongchung_insam_on_move(me, '인삼', text('SCRIPT_MAP_671_BC09B2F9'))
    end,

    -- on_map_enter = function(me)
    -- end,

    -- on_map_leave = function(me)
    -- end
}
