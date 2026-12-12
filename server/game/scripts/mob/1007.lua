-- mob: 해파리부하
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
        if q == nil or q:step() ~= 16 then
            return
        end

        if math.random(1, 100) > 10 then
            return
        end

        if me:has_items("전략문서", 1) then
            return
        end

        local item = me:mkitem("전략문서", 1)
        if item == nil then
            me:dialog(mob, text('SCRIPT_MOB_1007_1D77F082'), { prev = false, next = false })
        else
            me:dialog(item, text('SCRIPT_MOB_1007_F64865A4'), { prev = false, next = true })
        end
    end,

    -- on_mob_spell_hit = function(me, you, spell)
    -- end
}
