-- npc: 부여왕
local quest = require('lib.quest')

return {
    on_click = function(me, npc)
        quest.king_dialog(me, id2npc(69) or npc, {
            quest_id = quest.QUEST_KING_BUYEO,
            min_level = 56,
            nation = NATION.BUYEO,
            nation_reject_msg = text('SCRIPT_NPC_31_5573DD3A', id2npc(31):name()),
            achievement_id = 8,
            curse_sec = 430,
            king_name = id2npc(31):name(),
        })
    end
}
