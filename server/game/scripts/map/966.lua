-- map: 남경10
local quest = require('lib.quest')

return {
    -- on_map_init = function(me)
    -- end,

    on_init = function(model)
        model:walk({ quest = quest.QUEST_ALCOHOLIC_DRINK, chance = quest.CHEONGSIMCHO_WALK_CHANCE }, 'on_cheongsimcho')
    end,

    on_cheongsimcho = function(me)
        quest.cheongsimcho_on_move(me)
    end,

    -- on_map_enter = function(me)
    -- end,

    -- on_map_leave = function(me)
    -- end
}
