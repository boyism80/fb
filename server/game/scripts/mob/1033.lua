-- mob: 도삭산청의태자


local quest = require('lib.quest')
local spell = require('lib.spell')

return {
    on_init = function(model)
        model:idle(0.01, 'on_challenge')
    end,

    on_challenge = function(me, you)
        if you == nil or spell.mob_ready(me, '청룡마령참') == false then
            return
        end

        me:chat(text('SCRIPT_MOB_1033_50CF9671', id2item(20169):name()))
        sleep(1000);

        if not assert_alive(me) then
            return
        end
        me:chat(text('SCRIPT_MOB_1033_407D509D'))
        sleep(1000);

        if not assert_alive(me) then
            return
        end
        me:chat(text('SCRIPT_MOB_1033_C2F8B8F9', id2mob(1095):name()))
        sleep(1000);

        if not assert_alive(me) then
            return
        end
        me:chat(text('SCRIPT_MOB_1033_2159BAB4'))
        if assert_alive(you) and me:near(you) then
            me:cast(you, '청룡마령참')
        end

        sleep(1000);
        me:chat(text('SCRIPT_MOB_1033_9DAFC797', id2spell(7013):name()), 0x03)

        sleep(1000);
    end,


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
        if step == 18 then
            local btn = me:dialog(mob, text('SCRIPT_MOB_1033_DE17B1C0'), { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            local sel, list_btn = me:list(mob, text('SCRIPT_MOB_1033_21FC8CDB'), { text('SCRIPT_MOB_1033_A0C7F3A7') }, { prev = false })
            if list_btn == DIALOG_RESULT.QUIT or sel ~= 1 then
                return
            end
            sel, list_btn = me:list(mob, " ", { text('SCRIPT_MOB_1033_14B55BE5') }, { prev = false })
            if list_btn == DIALOG_RESULT.QUIT or sel ~= 1 then
                return
            end
            btn = me:dialog(mob, text('SCRIPT_MOB_1033_F527DF12', id2item(20169):name()), { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            btn = me:dialog(mob, text('SCRIPT_MOB_1033_0BA98D7F', id2item(20169):name()), { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            if not me:has_items("여의주", 1) then
                if me:mkitem("여의주", 1) == nil then
                    me:dialog(mob, text('SCRIPT_MOB_1033_5E49A0C5', id2item(20169):name()), { prev = false, next = false })
                    return
                end
                me:push_achievement(19, text('SCRIPT_MOB_1033_B85D8F7D', id2mob(1095):name()), 7, 1)
            end
            q:progress(1)
            return
        end

        if step ~= 19 then
            return
        end
        local sel, list_btn = me:list(mob, text('SCRIPT_MOB_1033_B362919A'), { text('SCRIPT_MOB_1033_4D8FECC0') },
            { prev = false })
        if list_btn == DIALOG_RESULT.QUIT or sel ~= 1 then
            return
        end
        sel, list_btn = me:list(mob, " ", { text('SCRIPT_MOB_1033_E7286AEB') }, { prev = false })
        if list_btn == DIALOG_RESULT.QUIT or sel ~= 1 then
            return
        end
        local btn = me:dialog(mob, text('SCRIPT_MOB_1033_F527DF12', id2item(20169):name()), { prev = false, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        btn = me:dialog(mob, text('SCRIPT_MOB_1033_0BA98D7F', id2item(20169):name()), { prev = false, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        sel, list_btn = me:list(mob, text('SCRIPT_MOB_1033_9E583728'), { text('SCRIPT_MOB_1033_6B087870') }, { prev = false })
        if list_btn == DIALOG_RESULT.QUIT or sel ~= 1 then
            return
        end
        q:progress(2)
        me:push_achievement(19, text('SCRIPT_MOB_1033_F7E25439', id2mob(1095):name()), 7, 1)
        me:dialog(mob, text('SCRIPT_MOB_1033_E2072B07'), { prev = false, next = true })
    end

    -- on_mob_die = function(me)
    -- end,

    -- on_mob_spell_hit = function(me, you, spell)
    -- end,
}
