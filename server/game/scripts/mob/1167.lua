-- mob: 제곡

local quest = require('lib.quest')

return {
    on_mob_action = function(me, you)
        return false
    end,


    on_mob_die = function(me)
        me:chat(text('SCRIPT_MOB_1167_99B34948'), CHAT_TYPE.NORMAL, true)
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
        if q == nil or q:step() ~= 3 then
            return
        end
        if me:mkitem('제곡의증표', 1) == nil then
            me:dialog(mob, text('SCRIPT_MOB_1167_5E49A0C5', id2item(20185):name()), { prev = false, next = false })
        end
    end

    -- on_mob_attack = function(me, you)
    -- end,

    -- on_mob_spell_hit = function(me, you, spell)
    -- end,
}
