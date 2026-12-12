-- npc: 두만
local quest = require('lib.quest')

return {
    on_click = function(me, npc)
        local q = me:quest(quest.QUEST_DETECTIVE)

        if q == nil then
            ::NPC_379_0001::
            local btn = me:dialog(npc, text('SCRIPT_NPC_379_1D928BE0'), { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            ::NPC_379_0002::
            btn = me:dialog(npc, text('SCRIPT_NPC_379_F9C01D26'), { prev = true, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            if btn == DIALOG_RESULT.PREV then
                goto NPC_379_0001
            end
            local sel, list_btn = me:list(npc, text('SCRIPT_NPC_379_D8F92908'), {
                text('SCRIPT_NPC_379_6618515D'),
                text('SCRIPT_NPC_379_31A69B95'),
            }, { prev = false })
            if list_btn == DIALOG_RESULT.QUIT then
                return
            end
            if sel == 1 then
                me:dialog(npc, text('SCRIPT_NPC_379_B27CBE11'), { prev = false, next = false })
                return
            end
            if sel == 2 then
                me:dialog(npc, text('SCRIPT_NPC_379_FEFDA257'), { prev = false, next = false })
                return
            end
            ::NPC_379_0004::
            btn = me:dialog(npc, text('SCRIPT_NPC_379_36E04424'), { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            ::NPC_379_0005::
            btn = me:dialog(npc, text('SCRIPT_NPC_379_6E22A362'), { prev = true, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            if btn == DIALOG_RESULT.PREV then
                goto NPC_379_0004
            end
            ::NPC_379_0006::
            btn = me:dialog(npc, text('SCRIPT_NPC_379_6CF157BF'),
                { prev = true, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            if btn == DIALOG_RESULT.PREV then
                goto NPC_379_0005
            end
            sel, list_btn = me:list(npc, text('SCRIPT_NPC_379_6AA9CF3F'), {
                text('SCRIPT_NPC_379_4F31F1A7'),
                text('SCRIPT_NPC_379_C4881AC3'),
            }, { prev = false })
            if list_btn == DIALOG_RESULT.QUIT then
                return
            end
            if sel == 1 then
                me:dialog(npc, text('SCRIPT_NPC_379_FEFDA257'), { prev = false, next = false })
                return
            end
            ::NPC_379_0008::
            btn = me:dialog(npc, text('SCRIPT_NPC_379_83A4C026'), { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            ::NPC_379_0007::
            btn = me:dialog(npc, text('SCRIPT_NPC_379_D28D964D'), { prev = true, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            if btn == DIALOG_RESULT.PREV then
                goto NPC_379_0008
            end
            btn = me:dialog(npc, text('SCRIPT_NPC_379_A0E40929'),
                { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            sel, list_btn = me:list(npc, text('SCRIPT_NPC_379_90FD578C'), {
                text('SCRIPT_NPC_379_09617006'),
                text('SCRIPT_NPC_379_A3345B63'),
            }, { prev = false })
            if list_btn == DIALOG_RESULT.QUIT then
                return
            end
            if sel == 1 then
                me:dialog(npc, text('SCRIPT_NPC_379_83E5C399'), { prev = false, next = false })
                return
            end
            q = me:start_quest(quest.QUEST_DETECTIVE)
            if q == nil then
                me:dialog(npc, text('SCRIPT_LIB_COMMAND_DA988D5F'), { prev = false, next = false })
                return
            end
            if q then
                q:step(1)
            end
            me:push_achievement(54, text('SCRIPT_NPC_379_D0412505'), 7, 16)
            btn = me:dialog(npc, text('SCRIPT_NPC_379_2AEEED99'),
                { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            me:dialog(npc, text('SCRIPT_NPC_379_497817EA'),
                { prev = false, next = false })
            return
        end

        if q:completed() then
            me:dialog(npc, me:name() .. " 아닌가? 자네덕에 모든게 해결되어서 좋다고. 하하하!", { prev = false, next = false })
            return
        end

        local step = q:step()

        if step == 0 then
            local btn = me:dialog(npc, text('SCRIPT_NPC_379_1D928BE0'), { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            me:dialog(npc, text('SCRIPT_NPC_379_F9C01D26'), { prev = false, next = false })
            return
        end

        if step < 1 or step > 15 then
            me:dialog(npc, text('SCRIPT_NPC_119_C2CE1EEB'), { prev = false, next = false })
            return
        end

        local sel, list_btn = me:list(npc, text('SCRIPT_NPC_379_D3C88E47'), {
            text('SCRIPT_NPC_379_37820E1C'),
            text('SCRIPT_NPC_379_29F40631'),
            text('SCRIPT_NPC_379_3AC622EB'),
        }, { prev = false })
        if list_btn == DIALOG_RESULT.QUIT then
            return
        end

        if sel == 3 then
            return
        end

        if sel == 1 then
            if step == 1 then
                ::NPC_379_0010::
                local btn = me:dialog(npc, text('SCRIPT_NPC_379_5D44D05C'), { prev = false, next = true })
                if btn == DIALOG_RESULT.QUIT then
                    return
                end
                btn = me:dialog(npc, text('SCRIPT_NPC_379_370796C6'),
                    { prev = false, next = true })
                if btn == DIALOG_RESULT.QUIT then
                    return
                end
                me:dialog(npc, text('SCRIPT_NPC_379_069B8F12'),
                    { prev = false, next = false })
            elseif step == 4 then
                ::NPC_379_0020::
                local btn = me:dialog(npc, text('SCRIPT_NPC_379_50ABCC5B'),
                    { prev = false, next = true })
                if btn == DIALOG_RESULT.QUIT then
                    return
                end
                ::NPC_379_0021::
                btn = me:dialog(npc, text('SCRIPT_NPC_379_53C8C689'), { prev = true, next = true })
                if btn == DIALOG_RESULT.QUIT then
                    return
                end
                if btn == DIALOG_RESULT.PREV then
                    goto NPC_379_0020
                end
                ::NPC_379_0022::
                btn = me:dialog(npc, text('SCRIPT_NPC_379_CD4A8D28'),
                    { prev = true, next = true })
                if btn == DIALOG_RESULT.QUIT then
                    return
                end
                if btn == DIALOG_RESULT.PREV then
                    goto NPC_379_0021
                end
                local btn = me:dialog(npc, text('SCRIPT_NPC_379_5047F683'),
                    { prev = false, next = true })
                if btn == DIALOG_RESULT.QUIT then
                    return
                end
                if q then
                    q:step(5)
                end
            else
                me:dialog(npc, text('SCRIPT_NPC_119_C2CE1EEB'), { prev = false, next = false })
            end
            return
        end

        if sel == 2 then
            if step == 10 then
                ::NPC_379_0030::
                local btn = me:dialog(npc, text('SCRIPT_NPC_379_4366D9D0'),
                    { prev = false, next = true })
                if btn == DIALOG_RESULT.QUIT then
                    return
                end
                btn = me:dialog(npc, text('SCRIPT_NPC_379_842F7E0F'),
                    { prev = false, next = true })
                if btn == DIALOG_RESULT.QUIT then
                    return
                end
                local btn = me:dialog(npc, text('SCRIPT_NPC_379_4A999482'),
                    { prev = false, next = true })
                if btn == DIALOG_RESULT.QUIT then
                    return
                end
                if q then
                    q:step(11)
                end
            elseif step == 15 then
                ::NPC_379_0040::
                local btn = me:dialog(npc, text('SCRIPT_NPC_379_1E61250F'),
                    { prev = false, next = true })
                if btn == DIALOG_RESULT.QUIT then
                    return
                end
                ::NPC_379_0041::
                btn = me:dialog(npc, text('SCRIPT_NPC_379_7E1AC47F'), { prev = true, next = true })
                if btn == DIALOG_RESULT.QUIT then
                    return
                end
                if btn == DIALOG_RESULT.PREV then
                    goto NPC_379_0040
                end
                ::NPC_379_0042::
                btn = me:dialog(npc, text('SCRIPT_NPC_379_2CC527FC'),
                    { prev = true, next = true })
                if btn == DIALOG_RESULT.QUIT then
                    return
                end
                if btn == DIALOG_RESULT.PREV then
                    goto NPC_379_0041
                end
                local btn = me:dialog(npc, text('SCRIPT_NPC_379_7CEC5C21'), { prev = false, next = true })
                if btn == DIALOG_RESULT.QUIT then
                    return
                end
                if q then
                    q:step(16)
                    q:complete()
                end
                me:exchange({}, { money = 100000 })
                me:push_achievement(54, text('SCRIPT_NPC_379_0D8AC440'), 7, 16)
            else
                me:dialog(npc, text('SCRIPT_NPC_119_C2CE1EEB'), { prev = false, next = false })
            end
        end
    end
}
