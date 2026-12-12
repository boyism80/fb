-- mob: 인어장군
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
        if q == nil or q:step() ~= 9 then
            return
        end

        local sel, list_btn = me:list(mob, text('SCRIPT_MOB_1089_564626D2'), { text('SCRIPT_MOB_1089_5375CFE5'), text('SCRIPT_MOB_1089_30C69816') }, { prev = false })
        if list_btn == DIALOG_RESULT.QUIT or sel < 1 or sel > 2 then
            return
        end

        sel, list_btn = me:list(mob, text('SCRIPT_MOB_1089_E1170250'),
            { "그래, 네가 반란을 꾀한 사실을", "용왕님은 다 알고 계신다.", "또, 다른 장군들을 반란에", "끌어 들인 사실도 알고 계신다", "용왕님 앞으로 가서 모든걸 털어놓도록 해라." },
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
            { "흥! 그 말을 내가 어떻게 믿으라는 소리냐?", "또, 용왕님께는 뭐라 말하고?" }, { prev = false })
        if list_btn == DIALOG_RESULT.QUIT or sel < 1 or sel > 2 then
            return
        end

        sel, list_btn = me:list(mob, text('SCRIPT_MOB_1089_C08BE60A'), { "..." }, { prev = false })
        if list_btn == DIALOG_RESULT.QUIT or sel ~= 1 then
            return
        end

        sel, list_btn = me:list(mob, text('SCRIPT_MOB_1089_3944653F'), { text('SCRIPT_MOB_1089_7DC37C20'), text('SCRIPT_MOB_1089_84178FF1') },
            { prev = false })
        if list_btn == DIALOG_RESULT.QUIT or sel ~= 1 then
            return
        end

        sel, list_btn = me:list(mob, text('SCRIPT_MOB_1089_26FA284D'), { "..." }, { prev = false })
        if list_btn == DIALOG_RESULT.QUIT or sel ~= 1 then
            return
        end

        sel, list_btn = me:list(mob, text('SCRIPT_MOB_1089_8E27C7E1'),
            { "알겠다. 내통문서도 받았으니 우선 이것을", "용왕님께 전해주겠다.", "네 어미를 돌보고 반드시 용왕님을 찾아 오너라" }, { prev = false })
        if list_btn == DIALOG_RESULT.QUIT or sel < 1 or sel > 3 then
            return
        end

        if not me:has_items("내통문서", 1) then
            if me:mkitem("내통문서", 1) == nil then
                me:dialog(mob, text('SCRIPT_MOB_1089_F785F829'), { prev = false, next = false })
                return
            end
            me:push_achievement(19, text('SCRIPT_MOB_1089_B5DFD906'), 7, 1)
        end
        q:progress(1)
    end,

    -- on_mob_spell_hit = function(me, you, spell)
    -- end
}
