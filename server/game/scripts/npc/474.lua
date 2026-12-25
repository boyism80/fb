-- npc: 참원왕
local quest = require('lib.quest')
local function all_sub_quests_complete(me)
    local steps = {
        [quest.QUEST_SKULL_NECKLACE_1] = 2,
        [quest.QUEST_SKULL_NECKLACE_2] = 3,
        [quest.QUEST_SKULL_NECKLACE_3] = 3,
        [quest.QUEST_SKULL_NECKLACE_4] = 3,
        [quest.QUEST_SKULL_NECKLACE_5] = 2,
        [quest.QUEST_SKULL_NECKLACE_6] = 2,
        [quest.QUEST_SKULL_NECKLACE_7] = 3,
        [quest.QUEST_SKULL_NECKLACE_8] = 2,
        [quest.QUEST_SKULL_NECKLACE_9] = 3,
    }
    for qid, need_step in pairs(steps) do
        local q = me:quest(qid)
        if q == nil or q:step() ~= need_step then
            return false
        end
    end
    return true
end

return {
    on_click = function(me, npc)
        local main = me:quest(quest.QUEST_SKULL_NECKLACE)
        local main_step = (main and main:step()) or 0

        if main == nil or main_step == 0 then
            if all_sub_quests_complete(me) then
                if main == nil then
                    main = me:start_quest(quest.QUEST_SKULL_NECKLACE)
                    if main == nil then
                        me:dialog(npc, text('SCRIPT_LIB_COMMAND_DA988D5F'), { prev = false, next = false })
                        return
                    end
                end
                if main then
                    main:step(1)
                end
                me:dialog(npc, text('SCRIPT_NPC_474_CA175F97'), { prev = false, next = false })
                return
            end
            me:dialog(npc, text('SCRIPT_NPC_474_D685AD3B'), { prev = false, next = false })
            return
        end

        if main_step == 1 then
            ::NPC_474_0008::
            local sel, btn = me:list(npc, text('SCRIPT_NPC_474_9F6DFF5B'), { text('SCRIPT_NPC_463_EDA067AF'), text('SCRIPT_NPC_463_39CB9FF7'), text('SCRIPT_NPC_463_7D066E2F') },
                { prev = false })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            if sel == 1 then
                me:dialog(npc, text('SCRIPT_NPC_463_00364A74'), { prev = false, next = false })
                return
            end
            if sel == 2 then
                me:dialog(npc, text('SCRIPT_NPC_463_53A4C430'), { prev = false, next = false })
                return
            end
            ::NPC_474_0009::
            sel, btn = me:list(npc, text('SCRIPT_NPC_463_85F5CE11'), { text('SCRIPT_NPC_463_0CB4F10A'), text('SCRIPT_NPC_463_14FE532B') }, { prev = true })
            if btn == DIALOG_RESULT.PREV then
                goto NPC_474_0008
            end
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            if sel ~= 1 then
                me:dialog(npc, text('SCRIPT_NPC_463_2A58BA5B'), { prev = false, next = false })
                return
            end
            ::NPC_474_0010::
            local b = me:dialog(npc, text('SCRIPT_NPC_474_AC34103E'),
                { prev = true, next = true })
            if b == DIALOG_RESULT.QUIT then
                return
            end
            if b == DIALOG_RESULT.PREV then
                goto NPC_474_0009
            end
            ::NPC_474_0011::
            b = me:dialog(npc, text('SCRIPT_NPC_474_5F0FC884'),
                { prev = true, next = true })
            if b == DIALOG_RESULT.QUIT then
                return
            end
            if b == DIALOG_RESULT.PREV then
                goto NPC_474_0010
            end
            ::NPC_474_0012::
            sel, btn = me:list(npc, text('SCRIPT_NPC_474_1DB08C31'), { text('SCRIPT_NPC_474_39666882'), text('SCRIPT_NPC_474_E263EDF9') }, { prev = true })
            if btn == DIALOG_RESULT.PREV then
                goto NPC_474_0011
            end
            if btn == DIALOG_RESULT.QUIT or sel ~= 1 then
                return
            end
            ::NPC_474_0013::
            b = me:dialog(npc, text('SCRIPT_NPC_474_6D5CAED9'), { prev = true, next = true })
            if b == DIALOG_RESULT.QUIT then
                return
            end
            if b == DIALOG_RESULT.PREV then
                goto NPC_474_0012
            end
            b = me:dialog(npc, text('SCRIPT_NPC_474_5C1EC77D'),
                { prev = false, next = true })
            if b == DIALOG_RESULT.QUIT then
                return
            end
            main:step(2)
            return
        end

        if main_step == 2 then
            me:dialog(npc, text('SCRIPT_NPC_474_350C8819'), { prev = false, next = false })
            return
        end

        if main_step == 3 then
            local b = me:dialog(npc, text('SCRIPT_NPC_474_4F820EE7', id2npc(465):name(), id2item(12092):name()),
                { prev = false, next = true })
            if b == DIALOG_RESULT.QUIT then
                return
            end
            main:step(4)
            return
        end

        if main_step == 4 then
            me:dialog(npc, text('SCRIPT_NPC_474_051110AF', id2item(12092):name()), { prev = false, next = false })
            return
        end

        if main_step == 5 then
            ::NPC_474_0020::
            local b = me:dialog(npc, text('SCRIPT_NPC_474_22613FD5'),
                { prev = false, next = true })
            if b == DIALOG_RESULT.QUIT then
                return
            end
            b = me:dialog(npc, text('SCRIPT_NPC_474_64B5EA2C'),
                { prev = false, next = true })
            if b == DIALOG_RESULT.QUIT then
                return
            end
            if me:mkitem("원숭이의편지", 1) == nil then
                me:dialog(npc, text('SCRIPT_NPC_126_35B1EBEE'), { prev = false, next = false })
                return
            end
            main:step(6)
            return
        end

        if main_step == 6 then
            me:dialog(npc, text('SCRIPT_NPC_474_9D697C78'), { prev = false, next = false })
            return
        end

        if main_step == 7 then
            ::NPC_474_0030::
            local b = me:dialog(npc, text('SCRIPT_NPC_474_DE6307E0'),
                { prev = false, next = true })
            if b == DIALOG_RESULT.QUIT then
                return
            end
            b = me:dialog(npc, text('SCRIPT_NPC_474_7B6C2C18'), { prev = false, next = true })
            if b == DIALOG_RESULT.QUIT then
                return
            end
            main:step(8)
            return
        end

        if main_step == 8 then
            me:dialog(npc, text('SCRIPT_NPC_474_5DB679CC'), { prev = false, next = false })
            return
        end

        if main_step == 9 then
            ::NPC_474_0040::
            local b = me:dialog(npc, text('SCRIPT_NPC_474_C0F9AC35'),
                { prev = false, next = true })
            if b == DIALOG_RESULT.QUIT then
                return
            end
            ::NPC_474_0041::
            b = me:dialog(npc, text('SCRIPT_NPC_474_64A73728'), { prev = true, next = true })
            if b == DIALOG_RESULT.QUIT then
                return
            end
            if b == DIALOG_RESULT.PREV then
                goto NPC_474_0040
            end
            main:step(10)
            return
        end

        if main_step == 10 then
            me:dialog(npc, text('SCRIPT_NPC_474_050970C6'), { prev = false, next = false })
            return
        end

        if main_step == 11 then
            if not me:has_items("창힐독본", 1) then
                me:dialog(npc, text('SCRIPT_NPC_465_1A1AC00D'), { prev = false, next = false })
                return
            end
            ::NPC_474_0050::
            local b = me:dialog(npc, text('SCRIPT_NPC_474_26FFB013'), { prev = false, next = true })
            if b == DIALOG_RESULT.QUIT then
                return
            end
            b = me:dialog(npc, text('SCRIPT_NPC_474_FF0FC10C', id2npc(463):name()), { prev = false, next = true })
            if b == DIALOG_RESULT.QUIT then
                return
            end
            if not me:rmitem("창힐독본", 1, ITEM_DELETE_TYPE.GIVE) then
                me:dialog(npc, text('SCRIPT_NPC_463_11DE086F'), { prev = false, next = false })
                return
            end
            main:step(12)
            return
        end

        if main_step == 12 then
            me:dialog(npc, text('SCRIPT_NPC_474_92284F74', id2npc(463):name()), { prev = false, next = false })
            return
        end

        local true_monkey_king_name = id2npc(474):name()
        if main_step == 14 then
            if not me:has_items("진원비전탕", 1) then
                me:dialog(npc, text('SCRIPT_NPC_465_1A1AC00D'), { prev = false, next = false })
                return
            end
            ::NPC_474_0060::
            local b = me:dialog(npc, text('SCRIPT_NPC_474_D4BEEBF2', true_monkey_king_name), { prev = false, next = true })
            if b == DIALOG_RESULT.QUIT then
                return
            end
            b = me:dialog(npc, text('SCRIPT_NPC_474_5FEB3778'),
                { prev = false, next = true })
            if b == DIALOG_RESULT.QUIT then
                return
            end
            if not me:rmitem("진원비전탕", 1, ITEM_DELETE_TYPE.GIVE) then
                me:dialog(npc, text('SCRIPT_NPC_463_11DE086F'), { prev = false, next = false })
                return
            end
            main:step(15)
            return
        end

        if main_step == 15 then
            ::NPC_474_0070::
            local b = me:dialog(npc, text('SCRIPT_NPC_474_7CE011F9'),
                { prev = false, next = true })
            if b == DIALOG_RESULT.QUIT then
                return
            end
            b = me:dialog(npc, text('SCRIPT_NPC_474_74DB8E88'), { prev = false, next = true })
            if b == DIALOG_RESULT.QUIT then
                return
            end
            main:step(16)
            return
        end

        if main_step == 16 then
            me:dialog(npc, text('SCRIPT_NPC_474_C645F63B'), { prev = false, next = false })
            return
        end

        if main_step == 17 then
            ::NPC_474_0080::
            local b = me:dialog(npc, text('SCRIPT_NPC_474_F80004F5'),
                { prev = false, next = true })
            if b == DIALOG_RESULT.QUIT then
                return
            end
            b = me:dialog(npc, text('SCRIPT_NPC_474_5B6125DC', id2item(1019):name()), { prev = false, next = true })
            if b == DIALOG_RESULT.QUIT then
                return
            end
            main:step(18)
            return
        end

        if main_step == 18 then
            me:dialog(npc, text('SCRIPT_NPC_474_330EDC14', id2item(1019):name(), id2npc(470):name()), { prev = false, next = false })
            return
        end

        if main_step == 19 then
            ::NPC_474_0090::
            local b = me:dialog(npc, text('SCRIPT_NPC_474_669EE17C'), { prev = false, next = true })
            if b == DIALOG_RESULT.QUIT then
                return
            end
            b = me:dialog(npc, text('SCRIPT_NPC_474_2146D7ED'), { prev = false, next = true })
            if b == DIALOG_RESULT.QUIT then
                return
            end
            main:step(20)
            return
        end

        if main_step == 20 then
            me:dialog(npc, text('SCRIPT_NPC_474_AA31592C'), { prev = false, next = false })
            return
        end

        if main_step == 21 then
            ::NPC_474_0100::
            local b = me:dialog(npc, text('SCRIPT_NPC_474_AC105E85'), { prev = false, next = true })
            if b == DIALOG_RESULT.QUIT then
                return
            end
            b = me:dialog(npc, text('SCRIPT_NPC_474_F9EA73A8'), { prev = false, next = true })
            if b == DIALOG_RESULT.QUIT then
                return
            end
            main:step(22)
            return
        end

        if main_step == 22 then
            if not me:has_items("횃불", 1) then
                me:dialog(npc, text('SCRIPT_NPC_474_B6DC8D60'), { prev = false, next = false })
                return
            end
            if not me:rmitem("횃불", 1, ITEM_DELETE_TYPE.GIVE) then
                me:dialog(npc, text('SCRIPT_NPC_463_11DE086F'), { prev = false, next = false })
                return
            end
            main:step(23)
            ::NPC_474_0110::
            local b = me:dialog(npc, text('SCRIPT_NPC_474_1AFDBA0D'), { prev = false, next = true })
            if b == DIALOG_RESULT.QUIT then
                return
            end
            b = me:dialog(npc, text('SCRIPT_NPC_474_88111B1C'), { prev = false, next = false })
            return
        end

        if main_step == 23 then
            me:dialog(npc, text('SCRIPT_NPC_474_8F38697C'), { prev = false, next = false })
            return
        end

        if main_step == 24 then
            ::NPC_474_0120::
            local b = me:dialog(npc, text('SCRIPT_NPC_474_91042308', id2item(14005):name()),
                { prev = false, next = true })
            if b == DIALOG_RESULT.QUIT then
                return
            end
            ::NPC_474_0121::
            b = me:dialog(npc, text('SCRIPT_NPC_474_DE5379E4', id2item(14005):name()),
                { prev = true, next = true })
            if b == DIALOG_RESULT.QUIT then
                return
            end
            if b == DIALOG_RESULT.PREV then
                goto NPC_474_0120
            end
            b = me:dialog(npc, text('SCRIPT_NPC_474_991FF733'), { prev = false, next = true })
            if b == DIALOG_RESULT.QUIT then
                return
            end
            main:step(25)
            return
        end

        if main_step == 25 then
            if not me:has_items("마른갈대", 1) then
                me:dialog(npc, text('SCRIPT_NPC_463_85631015', id2item(14005):name()), { prev = false, next = false })
                return
            end
            local b = me:dialog(npc, text('SCRIPT_NPC_463_ABAC38D9'), { prev = false, next = true })
            if b == DIALOG_RESULT.QUIT then
                return
            end
            if not me:rmitem("마른갈대", 1, ITEM_DELETE_TYPE.GIVE) then
                me:dialog(npc, text('SCRIPT_NPC_463_11DE086F'), { prev = false, next = false })
                return
            end
            main:step(26)
            return
        end

        if main_step == 35 then
            ::NPC_474_0130::
            local b = me:dialog(npc, text('SCRIPT_NPC_474_2FF75C6B'), { prev = false, next = true })
            if b == DIALOG_RESULT.QUIT then
                return
            end
            b = me:dialog(npc, text('SCRIPT_NPC_474_206A10CA', true_monkey_king_name, true_monkey_king_name),
                { prev = false, next = true })
            if b == DIALOG_RESULT.QUIT then
                return
            end
            if me:mkitem("해골목걸이", 1) == nil then
                me:dialog(npc, text('SCRIPT_NPC_126_35B1EBEE'), { prev = false, next = false })
                return
            end
            main:step(36)
            me:push_achievement(63, text('SCRIPT_NPC_474_A09ADB84'), 7, 1)
            me:dialog(npc, text('SCRIPT_NPC_474_2BABB860'), { prev = false, next = false })
            return
        end

        if main_step == 36 then
            me:dialog(npc, text('SCRIPT_NPC_474_2BABB860'), { prev = false, next = false })
            return
        end

        me:dialog(npc, text('SCRIPT_NPC_119_C2CE1EEB'), { prev = false, next = false })
    end
}
