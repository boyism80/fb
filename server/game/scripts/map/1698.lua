-- map: 폭염도
local quest = require('lib.quest')

return {
    -- on_map_init = function(me)
    -- end,

    on_init = function(model)
        model:walk({ quest = quest.QUEST_TOTEM_CLOTHES, chance = quest.GODDESS_DEW_WALK_CHANCE }, 'on_goddess_dew_drop')
        model:walk({ quest = quest.QUEST_TOTEM_CLOTHES }, 'on_goddess_dew')
    end,

    on_goddess_dew_drop = quest.goddess_dew_drop_on_move,

    on_goddess_dew = quest.goddess_dew_on_move,

    -- on_map_enter = function(me)
    -- end,

    -- on_map_leave = function(me)
    -- end
}
