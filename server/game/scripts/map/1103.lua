-- map: 도삭산304층
local quest = require('lib.quest')

return {
    -- on_map_init = function(me)
    -- end,

    on_init = function(model)
        model:walk({ quest = quest.QUEST_DOJAEYOUNG_HERB, chance = quest.MANRIHYANG_SEED_WALK_CHANCE }, 'on_manrihyang_seed')
    end,

    on_manrihyang_seed = function(me)
        quest.manrihyang_seed_on_move(me)
    end,

    -- on_map_enter = function(me)
    -- end,

    -- on_map_leave = function(me)
    -- end
}
