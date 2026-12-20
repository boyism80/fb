-- map: 도삭산848층
local quest = require('lib.quest')

return {
    -- on_map_init = function(me)
    -- end,

    on_init = function(model)
        model:walk({ quest = quest.QUEST_MOUNTAIN_GOD, chance = quest.MOUNTAIN_TREASURE_MAP_WALK_CHANCE }, 'on_treasure_map')
    end,

    on_treasure_map = function(me)
        quest.mountain_treasure_map_on_move(me)
    end,

    -- on_map_enter = function(me)
    -- end,

    -- on_map_leave = function(me)
    -- end
}
