-- mob: 복홍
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
        if q == nil or q:step() ~= 1 then
            return
        end

        local sel, list_btn = me:list(mob, ' ', { text('SCRIPT_MOB_1077_EB215D91') }, { prev = false })
        if list_btn == DIALOG_RESULT.QUIT or sel ~= 1 then
            return
        end

        sel, list_btn = me:list(mob, text('SCRIPT_MOB_1077_3FCB676C'), { text('SCRIPT_MOB_1077_CCC92FC3') }, { prev = false })
        if list_btn == DIALOG_RESULT.QUIT or sel ~= 1 then
            return
        end

        sel, list_btn = me:list(mob, text('SCRIPT_MOB_1077_3FCB676C'), { text('SCRIPT_MOB_1077_D8AD45BF') }, { prev = false })
        if list_btn == DIALOG_RESULT.QUIT or sel ~= 1 then
            return
        end

        sel, list_btn = me:list(mob, text('SCRIPT_MOB_1077_3CDB7EE0'), { text('SCRIPT_MOB_1077_DC18D41B') }, { prev = false })
        if list_btn == DIALOG_RESULT.QUIT or sel ~= 1 then
            return
        end

        sel, list_btn = me:list(mob, text('SCRIPT_MOB_1077_3EABA369'),
            { text('SCRIPT_MOB_1077_C5416B8F') }, { prev = false })
        if list_btn == DIALOG_RESULT.QUIT or sel ~= 1 then
            return
        end

        sel, list_btn = me:list(mob, ' ', { text('SCRIPT_MOB_1077_98E53739') }, { prev = false })
        if list_btn == DIALOG_RESULT.QUIT or sel ~= 1 then
            return
        end

        sel, list_btn = me:list(mob, ' ', { text('SCRIPT_MOB_1077_E5FD89E9') }, { prev = false })
        if list_btn == DIALOG_RESULT.QUIT or sel ~= 1 then
            return
        end

        sel, list_btn = me:list(mob, ' ', { text('SCRIPT_MOB_1077_1BEC658B') }, { prev = false })
        if list_btn == DIALOG_RESULT.QUIT or sel ~= 1 then
            return
        end

        sel, list_btn = me:list(mob, ' ', { text('SCRIPT_MOB_1077_62486221') }, { prev = false })
        if list_btn == DIALOG_RESULT.QUIT or sel ~= 1 then
            return
        end

        sel, list_btn = me:list(mob, text('SCRIPT_MOB_1077_66D39FE5'), { text('SCRIPT_MOB_1077_D1F5957A') }, { prev = false })
        if list_btn == DIALOG_RESULT.QUIT or sel ~= 1 then
            return
        end

        sel, list_btn = me:list(mob, ' ', { text('SCRIPT_MOB_1077_8B21EA21') }, { prev = false })
        if list_btn == DIALOG_RESULT.QUIT or sel ~= 1 then
            return
        end

        sel, list_btn = me:list(mob, text('SCRIPT_MOB_1077_2AF0F167'),
            { text('SCRIPT_MOB_1077_0C6F35C8') }, { prev = false })
        if list_btn == DIALOG_RESULT.QUIT or sel ~= 1 then
            return
        end

        sel, list_btn = me:list(mob, ' ', { text('SCRIPT_MOB_1077_0848390D') }, { prev = false })
        if list_btn == DIALOG_RESULT.QUIT or sel ~= 1 then
            return
        end

        q:progress(1)
    end,

    -- on_mob_spell_hit = function(me, you, spell)
    -- end
}
