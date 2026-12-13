-- mob: 토깽이
local quest = require('lib.quest')

local ACHIEVEMENT_RABBIT_CAPTURE = 20
local ITEM_RABBIT_LIVER = '토끼의간'

return {
    on_mob_kill = function(me, mobs)
        if me == nil or mobs == nil or #mobs == 0 then
            return
        end
        local mob = mobs[1]
        if not me:is(OBJECT_TYPE.CHARACTER) then
            return
        end

        local q = me:quest(quest.QUEST_RABBIT_LIVER)
        if q == nil or q:completed() or q:step() ~= 2 then
            return
        end
        if me:has_items({ [ITEM_RABBIT_LIVER] = 1 }) then
            return
        end

        local sel, list_btn = me:list(mob, text('SCRIPT_MOB_37_AB12AC58'), { text('SCRIPT_MOB_37_E3FBACAE') }, { prev = false })
        if sel == nil or sel ~= 1 then
            return
        end

        local msg2 = text('SCRIPT_MOB_37_58807812', me:name())
        sel, list_btn = me:list(mob, msg2, { text('SCRIPT_MOB_37_CCB08A03') }, { prev = false })
        if sel == nil or sel ~= 1 then
            return
        end

        local btn = me:dialog(mob, text('SCRIPT_MOB_37_5A879283'),
            { prev = false, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end

        sel, list_btn = me:list(mob, text('SCRIPT_MOB_37_D0F42C5E'), { text('SCRIPT_MOB_37_2D8D0CC9'), text('SCRIPT_MOB_37_4357C19D') }, { prev = false })
        if sel == nil then
            return
        end

        if sel ~= 2 then
            return
        end

        if me:mkitem(ITEM_RABBIT_LIVER, 1) == nil then
            me:dialog(mob, text('SCRIPT_MOB_37_27BC3EB6', id2item(20212):name()), { prev = false, next = false })
            return
        end
        me:push_achievement(ACHIEVEMENT_RABBIT_CAPTURE, text('SCRIPT_MOB_37_D6F78E85', id2mob(37):name()), 7, 1)
        me:dialog(mob, text('SCRIPT_MOB_37_A89FBD0C'), { prev = false, next = false })
    end,
}
