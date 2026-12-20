-- map: 만리장성2
local quest = require('lib.quest')

return {
    -- on_map_init = function(me)
    -- end,

    on_init = function(model)
        model:walk({ quest = quest.QUEST_GREATWALL, chance = quest.GREATWALL_WALK_CHANCE }, 'on_greatwall_repair')
    end,

    on_greatwall_repair = function(me)
        quest.greatwall_repair_on_move(me)
    end,

    -- on_map_enter = function(me)
    -- end,

    -- on_map_leave = function(me)
    -- end
}
