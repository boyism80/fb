-- mob: 쾌도해골
local quest = require('lib.quest')

return {
    on_init = function(model)
        model:strike(0.2, 'on_strike')
    end,

    on_strike = function(me, you)
        local lines = {
            text('SCRIPT_MOB_1154_E84F4CD1'),
            text('SCRIPT_MOB_1154_2A7AB4C0'),
            text('SCRIPT_MOB_1154_6E811BF1'),
        }
        me:chat(lines[math.random(#lines)])
    end,

    on_mob_kill = function(me, mobs)
        quest.king_on_mob_kill(me, mobs)
    end,
}
