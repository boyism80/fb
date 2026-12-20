-- map: 강서성
local quest = require('lib.quest')

return {
    -- on_map_init = function(me)
    -- end,

    on_init = function(model)
        model:walk({ quest = quest.QUEST_FIND_TOYS, chance = quest.CROWN_PRINCE_TOYS_WALK_CHANCE }, 'on_crown_prince_toys')
    end,

    on_crown_prince_toys = function(me)
        quest.crown_prince_toys_on_move(me, '청옥팽이', text('SCRIPT_MAP_926_C0ECA4C8'))
    end,

    -- on_map_enter = function(me)
    -- end,

    -- on_map_leave = function(me)
    -- end
}
