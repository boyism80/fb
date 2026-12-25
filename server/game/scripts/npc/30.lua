-- npc: 고구려왕
local quest = require('lib.quest')

return {
    on_click = function(me, npc)
        quest.king_dialog(me, id2npc(67) or npc, {
            quest_id = quest.QUEST_KING_GOGURYEO,
            min_level = 56,
            nation = NATION.GOGURYEO,
            nation_reject_msg = text('SCRIPT_NPC_30_5573DD3A', id2npc(30):name()),
            achievement_id = 8,
            curse_sec = 430,
            king_name = id2npc(30):name(),
        })
    end
}
