-- mob: 초급유령
local quest = require('lib.quest')

return {
    on_mob_attack = function(me, you)
        if math.random(5) ~= 1 then
            return
        end
        local lines = {
            text('SCRIPT_MOB_1152_E84F4CD1'),
            text('SCRIPT_MOB_1152_2A7AB4C0'),
            text('SCRIPT_MOB_1152_6E811BF1'),
        }
        me:chat(lines[math.random(#lines)])
    end,

    on_mob_kill = function(me, mobs)
        quest.king_on_mob_kill(me, mobs)
    end,
}
