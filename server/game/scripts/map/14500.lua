-- map: 복건성
local quest = require('lib.quest')

return {
    -- on_map_init = function(me)
    -- end,

    on_init = function(model)
        model:walk({ quest = quest.QUEST_FIND_TOYS, chance = quest.CROWN_PRINCE_TOYS_WALK_CHANCE }, 'on_crown_prince_toys')
    end,

    on_crown_prince_toys = function(me)
        quest.crown_prince_toys_on_move(me, '상아주사위', text('SCRIPT_MAP_14500_787FD499'))
    end,

    -- on_map_enter = function(me)
    -- end,

    -- on_map_leave = function(me)
    -- end
}
