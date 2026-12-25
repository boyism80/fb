-- npc: 사도
local quest = require('lib.quest')
local function parse_hunt_param(param)
    if not param or param == "" then
        return 0, 0
    end
    local a, b = param:match("^(%d+),(%d+)$")
    if a and b then
        return tonumber(a) or 0, tonumber(b) or 0
    end
    return 0, 0
end

return {
    on_click = function(me, npc)
        local q = me:quest(quest.QUEST_BEGINNER_PATH)
        if q == nil then
            me:dialog(npc, text('SCRIPT_NPC_446_67F0CF4E'), { prev = false, next = false })
            return
        end

        if q:completed() then
            local btn = me:dialog(npc, text('SCRIPT_NPC_446_7722B67E'), { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            me:dialog(npc, text('SCRIPT_NPC_446_95B9EBDA'), { prev = false, next = false })
            return
        end

        local step = q:step()
        if step < 3 then
            me:dialog(npc, text('SCRIPT_NPC_446_67F0CF4E'), { prev = false, next = false })
            return
        end

        if step == 3 then
            local btn = me:dialog(npc, text('SCRIPT_NPC_446_D3167712'), { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end

            btn = me:dialog(npc, text('SCRIPT_NPC_446_4ABF4AEF'), { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end

            if me:mkitem("목도", 1) == nil then
                me:dialog(npc, text('SCRIPT_NPC_277_B0540901'), { prev = false, next = false })
                return
            end
            q:step(4)
            q:param("0,0")

            local btn = me:dialog(npc, text('SCRIPT_NPC_446_D4CF7719'), { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            me:dialog(npc, text('SCRIPT_NPC_446_5EE01CD4'), { prev = false, next = false })
            return
        end

        local squirrel_name = id2mob(1):name()
        if step == 4 then
            local w = me:weapon()
            local has_mokdo = (w and w:model() and w:model():named("목도"))
            if has_mokdo then
                local btn = me:dialog(npc, text('SCRIPT_NPC_446_A32E7970'), { prev = false, next = true })
                if btn == DIALOG_RESULT.QUIT then
                    return
                end
                local btn = me:dialog(npc, text('SCRIPT_NPC_446_3E00AC9E'), { prev = false, next = true })
                if btn == DIALOG_RESULT.QUIT then
                    return
                end
                local btn = me:dialog(npc, text('SCRIPT_NPC_446_5DC3C427'), { prev = false, next = true })
                if btn == DIALOG_RESULT.QUIT then
                    return
                end
                local btn = me:dialog(npc, text('SCRIPT_NPC_446_23E98177', squirrel_name), { prev = false, next = true })
                if btn == DIALOG_RESULT.QUIT then
                    return
                end
                local btn = me:dialog(npc, text('SCRIPT_NPC_446_DECDBEFB', squirrel_name),
                    { prev = false, next = true })
                if btn == DIALOG_RESULT.QUIT then
                    return
                end
                local btn = me:dialog(npc, text('SCRIPT_NPC_446_2DAF4BBE'), { prev = false, next = true })
                if btn == DIALOG_RESULT.QUIT then
                    return
                end
                q:step(5)
            else
                me:dialog(npc, text('SCRIPT_NPC_446_5EF90018'), { prev = false, next = false })
            end
            return
        end

        if step == 5 then
            local param = q:param() or ""
            local cnt_squirrel, cnt_rabbit = parse_hunt_param(param)
            if cnt_squirrel >= 5 and cnt_rabbit >= 5 then
                local btn = me:dialog(npc, text('SCRIPT_NPC_446_70BA691E'), { prev = false, next = true })
                if btn == DIALOG_RESULT.QUIT then
                    return
                end
                local btn = me:dialog(npc, text('SCRIPT_NPC_446_66C38B47'),
                    { prev = false, next = true })
                if btn == DIALOG_RESULT.QUIT then
                    return
                end
                local btn = me:dialog(npc, text('SCRIPT_NPC_446_7A829E03', squirrel_name), { prev = false, next = true })
                if btn == DIALOG_RESULT.QUIT then
                    return
                end
                local btn = me:dialog(npc, text('SCRIPT_NPC_446_5847F460'), { prev = false, next = true })
                if btn == DIALOG_RESULT.QUIT then
                    return
                end
                local btn = me:dialog(npc, text('SCRIPT_NPC_446_D988B27F', id2item(3014):name(), id2item(3018):name()),
                    { prev = false, next = true })
                if btn == DIALOG_RESULT.QUIT then
                    return
                end
                q:step(6)
            else
                me:dialog(npc, text('SCRIPT_NPC_446_0A19FF26', cnt_squirrel, cnt_rabbit, squirrel_name, squirrel_name),
                    { prev = false, next = false })
            end
            return
        end

        if step == 6 then
            if me:has_items({ ["도토리"] = 10, ["토끼고기"] = 10 }) then
                local btn = me:dialog(npc, text('SCRIPT_NPC_446_DCAF7E10'), { prev = false, next = true })
                if btn == DIALOG_RESULT.QUIT then
                    return
                end
                local btn = me:dialog(npc, text('SCRIPT_NPC_446_E6B4A50F', id2item(3014):name(), id2item(3018):name()), { prev = false, next = true })
                if btn == DIALOG_RESULT.QUIT then
                    return
                end
                local btn = me:dialog(npc, text('SCRIPT_NPC_446_4C9D06E4'),
                    { prev = false, next = true })
                if btn == DIALOG_RESULT.QUIT then
                    return
                end

                local armor = (me:gender() == GENDER.FEMALE) and "초보자용여자갑주" or "초보자용남자갑주"
                if me:mkitem({ [armor] = 1, ["도토리"] = 20, ["토끼고기"] = 20 }) == nil then
                    me:dialog(npc, text('SCRIPT_NPC_446_6D05602B'), { prev = false, next = false })
                    return
                end
                me:add_exp(300)
                q:step(7)
                local btn = me:dialog(npc, text('SCRIPT_NPC_446_7722B67E'), { prev = false, next = true })
                if btn == DIALOG_RESULT.QUIT then
                    return
                end
                me:dialog(npc, text('SCRIPT_NPC_446_95B9EBDA'), { prev = false, next = false })
            else
                local idotori = me:item("도토리")
                local imeat = me:item("토끼고기")
                local n_dotori = (idotori and idotori:count()) or 0
                local n_meat = (imeat and imeat:count()) or 0
                me:dialog(npc,
                    text('SCRIPT_NPC_446_33B11B9A', n_dotori, n_meat, id2item(3014):name(), id2item(3018):name()), { prev = false, next = false })
            end
            return
        end

        local btn = me:dialog(npc, text('SCRIPT_NPC_446_7722B67E'), { prev = false, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        me:dialog(npc, text('SCRIPT_NPC_446_95B9EBDA'), { prev = false, next = false })
    end
}
