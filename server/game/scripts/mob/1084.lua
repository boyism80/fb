-- mob: 문어장군
local quest = require('lib.quest')

return {
    -- on_mob_attack = function(me, you)
    -- end,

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
            { "네놈이 반란에 연루되어 있다고", "게장군이 다 털어놓았다.", "이제와서 발뺌하려 해도 소용없는 짓이야." }, { prev = false })
        if list_btn == DIALOG_RESULT.QUIT or sel < 1 or sel > 3 then
            return
        end

        sel, list_btn = me:list(mob, text('SCRIPT_MOB_1084_BC24847C'),
            { "후후..과연 용왕님이 그 말을 믿어주실까?", "나도 못 믿겠는데,", "어찌 용왕님이 그 말을 믿어 주신단 말이냐?" }, { prev = false })
        if list_btn == DIALOG_RESULT.QUIT or sel < 1 or sel > 3 then
            return
        end

        sel, list_btn = me:list(mob, text('SCRIPT_MOB_1084_CE39FDF6'), { "..." }, { prev = false })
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

        sel, list_btn = me:list(mob, text('SCRIPT_MOB_1084_18DCF5CE'), { text('SCRIPT_MOB_1084_3E3E342A') }, { prev = false })
        if list_btn == DIALOG_RESULT.QUIT or sel ~= 1 then
            return
        end

        q:progress(1)
        me:push_achievement(19, text('SCRIPT_MOB_1084_46FE6DAE'), 7, 1)
    end,

    -- on_mob_spell_hit = function(me, you, spell)
    -- end
}
