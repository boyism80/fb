-- mob: 복어장군
local quest = require('lib.quest')
local spell = require('lib.spell')

return {
    on_init = function(model)
        model:idle(0.3, 'on_skill')
    end,

    on_skill = function(me, you)
        spell.mob_cast(me, you, '독구름')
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
        if q == nil or q:step() ~= 1 or q:progress() < 1 then
            return
        end
        local item_doc = "태자전음문서"
        if me:has_items(item_doc, 1) then
            return
        end

        if me:mkitem(item_doc, 1) == nil then
            me:dialog(mob, text('SCRIPT_MOB_1000_653D2B25'), { prev = false, next = false })
            return
        end
        me:push_achievement(19, text('SCRIPT_MOB_1000_23240E56', id2mob(1000):name()), 7, 1)
    end,

    -- on_mob_spell_hit = function(me, you, spell)
    -- end
}
