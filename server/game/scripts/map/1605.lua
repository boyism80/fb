-- map: 고균도-가릉도해변7
local quest = require('lib.quest')

return {
    -- on_map_init = function(me)
    -- end,

    on_init = function(model)
        model:walk({ quest = quest.QUEST_RED_CLAY, chance = quest.RED_CLAY_WALK_CHANCE }, 'on_red_clay')
    end,

    on_red_clay = function(me)
        quest.red_clay_on_move(me)
    end,

    -- on_map_enter = function(me)
    -- end,

    -- on_map_leave = function(me)
    -- end
}
