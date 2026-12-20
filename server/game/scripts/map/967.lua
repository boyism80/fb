-- map: 상해1
local quest = require('lib.quest')

return {
    -- on_map_init = function(me)
    -- end,

    on_init = function(model)
        model:walk({ quest = quest.QUEST_FIND_TOYS, chance = quest.CROWN_PRINCE_TOYS_WALK_CHANCE }, 'on_crown_prince_toys')
    end,

    on_crown_prince_toys = function(me)
        quest.crown_prince_toys_on_move(me, '오색폭죽', text('SCRIPT_MAP_967_191FA326'))
    end,

    -- on_map_enter = function(me)
    -- end,

    -- on_map_leave = function(me)
    -- end
}
