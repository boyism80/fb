-- mob: 반고
local quest = require('lib.quest')

return {
    on_init = function(model)
        model:die('on_mob_die')
        model:strike(1.0, 'on_strike')
    end,

    on_strike = function(me, you)
        local lines = {
            text('SCRIPT_MOB_1162_4754CEC8'),
            text('SCRIPT_MOB_1162_AD44F5D4'),
        }
        me:chat(lines[math.random(#lines)], CHAT_TYPE.NORMAL, false)
    end,

    on_mob_die = function(me)
        me:chat(text('SCRIPT_MOB_1162_A631E291'), CHAT_TYPE.NORMAL, true)
    end,

    on_mob_kill = function(me, mobs)
        if me == nil or mobs == nil or #mobs == 0 then
            return
        end
        local mob = mobs[1]
        if not me:is(OBJECT_TYPE.CHARACTER) then
            return
        end

        local q = me:quest(quest.QUEST_MUTA)
        if q == nil or q:step() ~= 6 then
            return
        end
        if me:mkitem('반고의심장', 1) == nil then
            me:dialog(mob, text('SCRIPT_MOB_1162_27BC3EB6', id2item(20156):name()), { prev = false, next = false })
        end
    end
}
