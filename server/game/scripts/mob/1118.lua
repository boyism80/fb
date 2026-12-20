-- mob: 사마귀랑
local quest = require('lib.quest')

return {
    on_init = function(model)
        model:strike(0.2, 'on_strike')
    end,

    on_strike = function(me, you)
        me:chat(text('SCRIPT_MOB_1117_CBBF434E'))
    end,

    on_mob_kill = function(me, mobs)
        quest.king_on_mob_kill(me, mobs)
    end,
}
