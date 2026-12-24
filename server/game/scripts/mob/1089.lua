-- mob: 인어장군
local quest = require('lib.quest')
local spell = require('lib.spell')

return {
    on_init = function(model)
        model:idle(0.4, 'on_skill')
    end,

    on_skill = function(me, you)
        spell.mob_cast(me, you, '인어의포박')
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
        if q == nil or q:step() ~= 9 then
            return
        end

        local sel, list_btn = me:list(mob, text('SCRIPT_MOB_1089_564626D2'), { text('SCRIPT_MOB_1089_5375CFE5'), text('SCRIPT_MOB_1089_30C69816') }, { prev = false })
        if list_btn == DIALOG_RESULT.QUIT or sel < 1 or sel > 2 then
            return
        end

        sel, list_btn = me:list(mob, text('SCRIPT_MOB_1089_E1170250'),
            { text('SCRIPT_MOB_1089_90DE7D3E'), text('SCRIPT_MOB_1089_5E5B35E4'), text('SCRIPT_MOB_1089_2E60A593'), text('SCRIPT_MOB_1089_10CBB203'), text(
                'SCRIPT_MOB_1089_44F3A243') },
            { prev = false })
        if list_btn == DIALOG_RESULT.QUIT or sel < 1 or sel > 5 then
            return
        end

        local btn = me:dialog(mob,
            text('SCRIPT_MOB_1089_ADE0E361'),
            { prev = false, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end

        sel, list_btn = me:list(mob, text('SCRIPT_MOB_1089_E90A7B08'),
            { text('SCRIPT_MOB_1089_2E876680'), text('SCRIPT_MOB_1089_710C6BB5') }, { prev = false })
        if list_btn == DIALOG_RESULT.QUIT or sel < 1 or sel > 2 then
            return
        end

        sel, list_btn = me:list(mob, text('SCRIPT_MOB_1089_899BC5F2', id2item(10226):name()), { "..." }, { prev = false })
        if list_btn == DIALOG_RESULT.QUIT or sel ~= 1 then
            return
        end

        sel, list_btn = me:list(mob, text('SCRIPT_MOB_1089_3944653F'), { text('SCRIPT_MOB_1089_7DC37C20'), text('SCRIPT_MOB_1089_84178FF1') },
            { prev = false })
        if list_btn == DIALOG_RESULT.QUIT or sel ~= 1 then
            return
        end

        sel, list_btn = me:list(mob, text('SCRIPT_MOB_1089_B8F9AFF6', id2item(10226):name()), { "..." }, { prev = false })
        if list_btn == DIALOG_RESULT.QUIT or sel ~= 1 then
            return
        end

        sel, list_btn = me:list(mob, text('SCRIPT_MOB_1089_8E27C7E1'),
            { text('SCRIPT_MOB_1089_427FA047', id2item(10226):name()), text('SCRIPT_MOB_1089_D373CD3C'), text('SCRIPT_MOB_1089_8337D86E') }, { prev = false })
        if list_btn == DIALOG_RESULT.QUIT or sel < 1 or sel > 3 then
            return
        end

        if not me:has_items("내통문서", 1) then
            if me:mkitem("내통문서", 1) == nil then
                me:dialog(mob, text('SCRIPT_MOB_1089_5E49A0C5', id2item(10226):name()), { prev = false, next = false })
                return
            end
            me:push_achievement(19, text('SCRIPT_MOB_1089_B079EA8C', id2item(10226):name()), 7, 1)
        end
        q:progress(1)
    end,

    -- on_mob_spell_hit = function(me, you, spell)
    -- end
}
