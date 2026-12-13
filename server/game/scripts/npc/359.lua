-- npc: 장명주
local enum = require('lib.enum')
local quest = require('lib.quest')
local festival = require('lib.festival')
local function find_butterfly_item(me)
    for n = 10, 1, -1 do
        local name = "채집통 [" .. n .. " 마리]"
        if me:has_items(name, 1) then
            return name
        end
    end
    return nil
end

return {
    on_click = function(me, npc)
        local btn = me:dialog(npc, text('SCRIPT_NPC_359_85FACB52', id2npc(359):name()), { prev = false, next = false })
        if btn == DIALOG_RESULT.QUIT then
            return
        end

        if not require('lib.festival').is('삼짇날') then
            return
        end

        btn = me:dialog(npc, text('SCRIPT_NPC_359_4A4A791D'), { prev = false, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end

        local sel, list_btn = me:list(npc, text('SCRIPT_NPC_134_2BD829F4'), {
            text('SCRIPT_NPC_359_9603C2F7'),
            text('SCRIPT_NPC_359_3E088014'),
        }, { prev = false })
        if list_btn == DIALOG_RESULT.QUIT then
            return
        end

        if sel == 1 then
            btn = me:dialog(npc, text('SCRIPT_NPC_359_EBD9452E'),
                { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            btn = me:dialog(npc, text('SCRIPT_NPC_359_EBBA0AA6', text('MAP_NAME_10932')),
                { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            me:dialog(npc, text('SCRIPT_NPC_359_A1FB6905'),
                { prev = false, next = false })
            return
        end

        if sel == 2 then
            local item_name = find_butterfly_item(me)
            if item_name then
                local num = tonumber(item_name:match("%[(%d+) 마리%]"))
                if num == nil then
                    me:dialog(npc, text('SCRIPT_NPC_359_E9F7FAE5'), { prev = false, next = false })
                    return
                end
                local cost = { ['item'] = { [item_name] = 1 } }
                local reward, code
                if num == 10 then
                    reward = { ['item'] = { ["맛있는화면"] = 1, ["보통화면"] = 2 } }
                elseif num >= 4 and num <= 9 then
                    reward = { ['item'] = { ["보통화면"] = 2 } }
                else
                    reward = { ['item'] = { ["보통화면"] = 1, ["맛없는화면"] = 1 } }
                end
                code = me:exchange(cost, reward)
                if code == enum.exchange_result.LACK_COST then
                    me:dialog(npc, text('SCRIPT_NPC_359_E9F7FAE5'), { prev = false, next = false })
                    return
                end
                if code == enum.exchange_result.LACK_CAPACITY then
                    me:dialog(npc, text('SCRIPT_NPC_359_E4123D78'), { prev = false, next = false })
                    return
                end
                if num == 10 then
                    btn = me:dialog(npc, text('SCRIPT_NPC_359_7131C2ED'), { prev = false, next = true })
                    if btn == DIALOG_RESULT.QUIT then
                        return
                    end
                    me:dialog(npc, text('SCRIPT_NPC_359_510F7192', id2item(246):name()), { prev = false, next = false })
                else
                    me:dialog(npc, text('SCRIPT_NPC_359_7131C2ED'), { prev = false, next = false })
                end
                return
            end

            btn = me:dialog(npc, text('SCRIPT_NPC_359_203C848C'), { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            btn = me:dialog(npc, text('SCRIPT_NPC_359_3576E867'), { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            btn = me:dialog(npc,
                text('SCRIPT_NPC_359_CCE92B4E', me:name()),
                { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            btn = me:dialog(npc, text('SCRIPT_NPC_359_A4810DFD', me:name()),
                { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            local sub_sel, sub_btn = me:list(npc, text('SCRIPT_NPC_359_461BD358'), {
                text('SCRIPT_NPC_359_92438FC3'),
                text('SCRIPT_NPC_359_136C7137'),
            }, { prev = false })
            if sub_btn == DIALOG_RESULT.QUIT then
                return
            end
            if sub_sel == 1 then
                btn = me:dialog(npc, text('SCRIPT_NPC_359_CCEF7397', id2item(246):name(), text('MAP_NAME_10942')), { prev = false, next = true })
                if btn == DIALOG_RESULT.QUIT then
                    return
                end
                btn = me:dialog(npc, text('SCRIPT_NPC_359_AB33DFBE'), { prev = false, next = true })
                if btn == DIALOG_RESULT.QUIT then
                    return
                end
                me:dialog(npc, text('SCRIPT_NPC_359_FB20640B'), { prev = false, next = false })
            else
                local q = quest.get_annual(me, quest.QUEST_SAMJIT_HWAMYEON)
                if q ~= nil and q:completed() then
                    me:dialog(npc, text('SCRIPT_NPC_359_86DA3E89'), { prev = false, next = false })
                    return
                end
                btn = me:dialog(npc, text('SCRIPT_NPC_359_86DA3E89'), { prev = false, next = true })
                if btn == DIALOG_RESULT.QUIT then
                    return
                end
                btn = me:dialog(npc, text('SCRIPT_NPC_359_D5317310'), { prev = false, next = true })
                if btn == DIALOG_RESULT.QUIT then
                    return
                end
                q = q or me:start_quest(quest.QUEST_SAMJIT_HWAMYEON)
                if q == nil then
                    return
                end
                if me:mkitem("맛없는화면", 1) == nil then
                    me:dialog(npc, text('SCRIPT_NPC_359_E4123D78'), { prev = false, next = false })
                    return
                end
                q:complete()
                festival.mark_completed_year(q)
            end
        end
    end
}
