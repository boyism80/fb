-- mob: 해마장군
local quest = require('lib.quest')
local spell = require('lib.spell')

return {
    on_init = function(model)
        model:idle(0.6, 'on_skill')
    end,

    on_skill = function(me, you)
        spell.mob_cast(me, you, '수마파')
    end,

    -- on_mob_die = function(me)
    -- end,

    on_mob_kill = function(me, mobs)
        if me == nil or mobs == nil or #mobs == 0 then
            return
        end
        local mob = mobs[1]
        if not me:is(OBJECT_TYPE.CHARACTER) then
            return
        end

        local q = me:quest(quest.QUEST_DRAGON_KING)
        if q == nil or q:step() ~= 7 then
            return
        end

        q:param("1")
        me:push_achievement(19, text('SCRIPT_MOB_1086_23240E56', id2mob(1086):name()), 7, 1)
    end,

    -- on_mob_spell_hit = function(me, you, spell)
    -- end
}
