-- mob: 해파리장군
local quest = require('lib.quest')
local spell = require('lib.spell')

return {
    on_init = function(model)
        model:idle(0.6, 'on_skill')
    end,

    on_skill = function(me, you)
        spell.mob_cast(me, you, '천귀살상')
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
        if q == nil or q:step() ~= 15 or q:progress() ~= 0 then
            return
        end

        local sel, list_btn = me:list(mob, text('SCRIPT_MOB_1093_0942DCB3'), { text('SCRIPT_MOB_1093_EA41C318') },
            { prev = false })
        if list_btn == DIALOG_RESULT.QUIT or sel ~= 1 then
            return
        end

        sel, list_btn = me:list(mob, text('SCRIPT_MOB_1093_F8EA48D8'), { text('SCRIPT_MOB_1093_670CAB16') }, { prev = false })
        if list_btn == DIALOG_RESULT.QUIT or sel ~= 1 then
            return
        end

        sel, list_btn = me:list(mob, " ", { text('SCRIPT_MOB_1093_14CA2F0D') }, { prev = false })
        if list_btn == DIALOG_RESULT.QUIT or sel ~= 1 then
            return
        end

        sel, list_btn = me:list(mob, " ", { text('SCRIPT_MOB_1093_4B98415E'), text('SCRIPT_MOB_1093_F8B78C1B') }, { prev = false })
        if list_btn == DIALOG_RESULT.QUIT or sel < 1 or sel > 2 then
            return
        end

        sel, list_btn = me:list(mob, text('SCRIPT_MOB_1093_E69CB015'), { text('SCRIPT_MOB_1093_3CB5DFF5') }, { prev = false })
        if list_btn == DIALOG_RESULT.QUIT or sel ~= 1 then
            return
        end

        sel, list_btn = me:list(mob, text('SCRIPT_MOB_1093_F0ED766A'), { text('SCRIPT_MOB_1093_53894975') }, { prev = false })
        if list_btn == DIALOG_RESULT.QUIT or sel ~= 1 then
            return
        end

        q:progress(1)
        me:push_achievement(19, text('SCRIPT_MOB_1093_3481AC76', id2mob(1093):name()), 7, 1)
    end,

    -- on_mob_spell_hit = function(me, you, spell)
    -- end
}
