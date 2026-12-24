-- mob: 상어장군
local quest = require('lib.quest')
local spell = require('lib.spell')

return {
    on_init = function(model)
        model:idle(0.4, 'on_skill')
    end,

    on_skill = function(me, you)
        spell.mob_cast(me, you, '괴력선참')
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
        if q == nil then
            return
        end

        local step = q:step()
        if step == 12 and q:progress() == 0 then
            local sel, list_btn = me:list(mob, text('SCRIPT_MOB_1092_29D0F14E'),
                { text('SCRIPT_MOB_1092_F99A1813'), text('SCRIPT_MOB_1092_DC2002F5') }, { prev = false })
            if list_btn == DIALOG_RESULT.QUIT or sel < 1 or sel > 2 then
                return
            end
            q:progress(1)
            me:push_achievement(19, text('SCRIPT_MOB_1092_47F6C259', id2mob(1092):name()), 7, 1)
            return
        end

        if step ~= 13 or q:progress() ~= 0 then
            return
        end

        local anger_end, bribed = quest.shark_bribe_state(q)
        local t = now()
        if not anger_end or t < anger_end then
            return
        end

        if bribed then
            q:progress(1)
            me:push_achievement(19, text('SCRIPT_MOB_1092_42D17507', id2mob(1092):name()), 7, 1)
            return
        end

        local sel, list_btn = me:list(mob, text('SCRIPT_MOB_1092_DAE90026', id2item(14223):name()),
            { text('SCRIPT_MOB_1092_4E3D5DF4'), text('SCRIPT_MOB_1092_7D979F33', id2item(14223):name()) },
            { prev = false })
        if list_btn == DIALOG_RESULT.QUIT then
            return
        end
        if sel == 1 then
            if me:mkitem("금은보화", 1) == nil then
                me:dialog(mob, text('SCRIPT_MOB_1092_5E49A0C5', id2item(14223):name()), { prev = false, next = false })
                return
            end
            quest.set_shark_bribe_state(q, anger_end, true)
            q:progress(2)
            me:push_achievement(19, text('SCRIPT_MOB_1092_41689CF4', id2mob(1092):name()), 7, 1)
            me:dialog(mob, text('SCRIPT_MOB_1092_FBB2AA54'), { prev = false, next = true })
        else
            q:progress(1)
            me:push_achievement(19, text('SCRIPT_MOB_1092_42D17507', id2mob(1092):name()), 7, 1)
        end
    end,

    -- on_mob_spell_hit = function(me, you, spell)
    -- end
}
