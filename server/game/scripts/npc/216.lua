-- npc: 한상약
local quest = require('lib.quest')
local enum = require('lib.enum')

return {
    on_click = function(me, npc)
        local REWARD_PER_BAG = 5000

        local q = me:quest(quest.QUEST_RED_CLAY)

        local red_heart_soil_name = id2spell(6009):name()
        if q == nil then
            ::NPC_216_0000::
            local sel = me:list(npc, text('SCRIPT_NPC_216_91DD8B1D'), { text('SCRIPT_NPC_216_71A5C739'), text('SCRIPT_NPC_216_EDB1DEE1') }, { prev = false, wide = true })
            if sel == nil then
                return
            end
            if sel ~= 1 then
                return
            end

            ::NPC_216_0001::
            local btn = me:dialog(npc,
                text('SCRIPT_NPC_216_7D0E82AC'),
                { prev = true, next = true, wide = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            if btn == DIALOG_RESULT.PREV then
                goto NPC_216_0000
            end

            ::NPC_216_0002::
            btn = me:dialog(npc, text('SCRIPT_NPC_216_9F5FC7AF'),
                { prev = true, next = true, wide = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            if btn == DIALOG_RESULT.PREV then
                goto NPC_216_0001
            end

            sel = me:list(npc, text('SCRIPT_NPC_216_5F2B405A'),
                { text('SCRIPT_NPC_216_941547EA'), text('SCRIPT_NPC_216_696D51FF') }, { prev = false, wide = true })
            if sel == nil then
                return
            end
            if sel ~= 1 then
                return
            end

            q = me:start_quest(quest.QUEST_RED_CLAY)
            if q == nil then
                me:dialog(npc, text('SCRIPT_LIB_QUEST_C6060FF7'), { prev = false, next = false })
                return
            end
            q:progress(0)

            me:dialog(npc,
                text('SCRIPT_NPC_216_C5193FDB', red_heart_soil_name, red_heart_soil_name),
                { prev = false, next = false, wide = true })
            return
        end

        if q:completed() then
            local sel = me:list(npc, text('SCRIPT_NPC_216_1F2B4683', red_heart_soil_name), { text('SCRIPT_NPC_216_067DD638') })
            if sel == nil or sel ~= 1 then
                return
            end
            q:resume()
            q:progress(0)
            me:erase_achievement(22)
            me:dialog(npc, text('SCRIPT_NPC_216_1C51C12E', red_heart_soil_name), { prev = false, next = false })
            return
        end

        local progress = q:progress()
        if progress <= 0 then
            me:dialog(npc, text('SCRIPT_NPC_216_53881A6D', red_heart_soil_name), { prev = false, next = false })
            return
        end

        local money = progress * REWARD_PER_BAG
        local selected = me:list(npc, text('SCRIPT_NPC_216_D6C50984', progress, money, red_heart_soil_name),
            { text('SCRIPT_NPC_216_EF989D90'), text('SCRIPT_NPC_216_4F1145B7') })
        if selected == nil or selected ~= 1 then
            return
        end

        selected = me:list(npc, text('SCRIPT_NPC_216_EEF412EA', red_heart_soil_name), { text('MESSAGE_YES_CASUAL'), text('SCRIPT_NPC_216_630AC696') })
        if selected == nil then
            return
        end

        local current = q:progress()
        local paid = math.min(current, progress)
        if selected == 2 then
            paid = current
        end
        money = paid * REWARD_PER_BAG
        if me:exchange({}, { money = money }) ~= enum.exchange_result.OK then
            me:dialog(npc, text('SCRIPT_NPC_216_1ED6896E'), { prev = false, next = false })
            return
        end

        q:progress(current - paid)
        if current - paid == 0 then
            me:erase_achievement(22)
        else
            me:push_achievement(22, text('SCRIPT_LIB_QUEST_CC382176', current - paid, red_heart_soil_name), 6, 1)
        end

        if selected == 1 then
            local btn = me:dialog(npc, text('SCRIPT_NPC_216_50FB1DDC', red_heart_soil_name), { prev = false, next = false })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
        else
            q:complete()
            me:dialog(npc, text('SCRIPT_NPC_216_96064DAA'), { prev = false, next = false })
        end
    end
}
