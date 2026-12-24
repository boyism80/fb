-- mob: 게장군
local quest = require('lib.quest')
local spell = require('lib.spell')

return {
    on_init = function(model)
        model:idle(0.6, 'on_skill')
    end,

    on_skill = function(me, you)
        spell.mob_cast(me, you, '암흑진')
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
        if q == nil or q:step() ~= 3 then
            return
        end

        local sel, list_btn = me:list(mob, text('SCRIPT_MOB_1081_6A89006A'), { text('SCRIPT_MOB_1081_09B0FBA1'), text('SCRIPT_MOB_1081_15B8D8FE'), text('SCRIPT_MOB_1081_1D10018F') },
            { prev = false })
        if list_btn == DIALOG_RESULT.QUIT or sel < 1 or sel > 3 then
            return
        end

        q:progress(1)
        me:push_achievement(19, text('SCRIPT_MOB_1081_9654BB7C', id2mob(1081):name()), 7, 1)
    end,

    -- on_mob_spell_hit = function(me, you, spell)
    -- end
}
