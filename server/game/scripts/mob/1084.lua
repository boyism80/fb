-- mob: 문어장군
local quest = require('lib.quest')
local spell = require('lib.spell')

return {
    on_init = function(model)
        model:idle(0.6, 'on_skill')
    end,

    on_skill = function(me, you)
        spell.mob_cast(me, you, '태샅진동')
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
        if q == nil or q:step() ~= 5 then
            return
        end

        local sel, list_btn = me:list(mob, text('SCRIPT_MOB_1084_995543C0'), { text('SCRIPT_MOB_1084_C2F5EE49') }, { prev = false })
        if list_btn == DIALOG_RESULT.QUIT or sel ~= 1 then
            return
        end

        sel, list_btn = me:list(mob, text('SCRIPT_MOB_1084_D5B59E2D'),
            { text('SCRIPT_MOB_1084_A889BD5A'), text('SCRIPT_MOB_1084_5073DD14', id2mob(1081):name()), text('SCRIPT_MOB_1084_F6CB8833') }, { prev = false })
        if list_btn == DIALOG_RESULT.QUIT or sel < 1 or sel > 3 then
            return
        end

        sel, list_btn = me:list(mob, text('SCRIPT_MOB_1084_BC24847C'),
            { text('SCRIPT_MOB_1084_C5C4B62A'), text('SCRIPT_MOB_1084_BBCCCD68'), text('SCRIPT_MOB_1084_0E0B238A') }, { prev = false })
        if list_btn == DIALOG_RESULT.QUIT or sel < 1 or sel > 3 then
            return
        end

        sel, list_btn = me:list(mob, text('SCRIPT_MOB_1084_1A1AE08B', id2mob(1081):name()), { "..." }, { prev = false })
        if list_btn == DIALOG_RESULT.QUIT or sel ~= 1 then
            return
        end

        sel, list_btn = me:list(mob, text('SCRIPT_MOB_1084_EB147941'), { text('SCRIPT_MOB_1084_3AC65F45'), text('SCRIPT_MOB_1084_FF75E9E5') },
            { prev = false })
        if list_btn == DIALOG_RESULT.QUIT or sel < 1 or sel > 2 then
            return
        end

        sel, list_btn = me:list(mob, text('SCRIPT_MOB_1084_679328FD'), { "..." }, { prev = false })
        if list_btn == DIALOG_RESULT.QUIT or sel ~= 1 then
            return
        end

        sel, list_btn = me:list(mob, text('SCRIPT_MOB_1084_BCCF6030'), { "..." }, { prev = false })
        if list_btn == DIALOG_RESULT.QUIT or sel ~= 1 then
            return
        end

        sel, list_btn = me:list(mob, text('SCRIPT_MOB_1084_A313B9C9'), { "..." }, { prev = false })
        if list_btn == DIALOG_RESULT.QUIT or sel ~= 1 then
            return
        end

        sel, list_btn = me:list(mob, text('SCRIPT_MOB_1084_52702B3D', id2item(169):name()), { text('SCRIPT_MOB_1084_3E3E342A') }, { prev = false })
        if list_btn == DIALOG_RESULT.QUIT or sel ~= 1 then
            return
        end

        q:progress(1)
        me:push_achievement(19, text('SCRIPT_MOB_1084_23240E56', id2mob(1084):name()), 7, 1)
    end,

    -- on_mob_spell_hit = function(me, you, spell)
    -- end
}
