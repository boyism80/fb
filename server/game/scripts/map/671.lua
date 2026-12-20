-- map: 국경지대
local quest = require('lib.quest')

return {
    -- on_map_init = function(me)
    -- end,

    on_init = function(model)
        model:walk({ quest = quest.QUEST_DONUHAP, chance = quest.DONGCHUNG_INSAM_WALK_CHANCE }, 'on_dongchung_insam')
    end,

    on_dongchung_insam = function(me)
        quest.dongchung_insam_on_move(me, '인삼', text('SCRIPT_MAP_671_BC09B2F9'))
    end,

    -- on_map_enter = function(me)
    -- end,

    -- on_map_leave = function(me)
    -- end
}
