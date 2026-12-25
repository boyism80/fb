-- npc: 원주민정령사
local quest = require('lib.quest')
local enum = require('lib.enum')

return {
    on_click = function(me, npc)
        local dq = me:quest(quest.QUEST_DETECTIVE)
        if dq and not dq:completed() and dq:step() == 12 then
            local sel, list_btn = me:list(npc, text('SCRIPT_NPC_113_E0A449A8'), {
                text('SCRIPT_NPC_113_E6216DDD'),
                text('SCRIPT_NPC_113_9E05348B'),
                text('SCRIPT_NPC_113_F352535D'),
            }, { prev = false })
            if list_btn == DIALOG_RESULT.QUIT then
                return
            end
            if sel == 1 then
            elseif sel == 2 then
                local btn = me:dialog(npc, text('SCRIPT_NPC_113_6EBBF71E'),
                    { prev = false, next = true })
                if btn == DIALOG_RESULT.QUIT then
                    return
                end
                dq:step(13)
                me:dialog(npc, text('SCRIPT_NPC_113_1B828700'), { prev = false, next = false })
                return
            else
                me:dialog(npc, ".............", { prev = false, next = false })
                return
            end
        end

        local totem_names = { '번개의토템', '바람의토템', '대지의토템', '화염의토템' }
        local armor_names = {
            '황혼의갑주', '여명의연갑', '황혼의활복', '여명의도복',
            '황혼의도포', '여명의치마', '황혼의장삼', '여명의통옷',
        }
        local q = me:quest(quest.QUEST_TOTEM_CLOTHES)
        local btn

        local function count_slots(items)
            local n = 0
            for _ in pairs(items or {}) do
                n = n + 1
            end
            return n
        end

        if q == nil then
            btn = me:dialog(npc, text('SCRIPT_NPC_113_36EB0B73'), { prev = false, next = true, wide = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            local sel, lb = me:list(npc, text('SCRIPT_NPC_113_E3C7BB6E'),
                { text('SCRIPT_NPC_113_8CDBD785'), text('SCRIPT_NPC_113_D5EEF38C') }, { wide = true })
            if lb == DIALOG_RESULT.QUIT then
                return
            end
            if sel == nil or sel ~= 1 then
                return
            end
            ::NPC_113_0001::
            btn = me:dialog(npc, text('SCRIPT_NPC_113_4B7855D2'), { prev = false, next = true, wide = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            ::NPC_113_0002::
            btn = me:dialog(npc,
                text('SCRIPT_NPC_113_076F35B8'),
                { prev = true, next = true, wide = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            if btn == DIALOG_RESULT.PREV then
                goto NPC_113_0001
            end

            local has_any_totem = false
            for _, name in ipairs(totem_names) do
                if count_slots(me:items(name)) > 0 then
                    has_any_totem = true
                    break
                end
            end
            if not has_any_totem then
                me:dialog(npc, text('SCRIPT_NPC_113_56CA10B3'),
                    { prev = false, next = false, wide = true })
                return
            end

            ::NPC_113_0003::
            btn = me:dialog(npc, text('SCRIPT_NPC_113_BC52A6D7'), { prev = true, next = true, wide = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            if btn == DIALOG_RESULT.PREV then
                goto NPC_113_0002
            end
            ::NPC_113_0004::
            btn = me:dialog(npc, text('SCRIPT_NPC_113_DA87CF0D', id2item(20132):name()), { prev = true, next = true, wide = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            if btn == DIALOG_RESULT.PREV then
                goto NPC_113_0003
            end
            ::NPC_113_0005::
            btn = me:dialog(npc, text('SCRIPT_NPC_113_929A19F4'),
                { prev = true, next = true, wide = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            if btn == DIALOG_RESULT.PREV then
                goto NPC_113_0004
            end
            ::NPC_113_0006::
            btn = me:dialog(npc,
                text('SCRIPT_NPC_113_E7F2E148'),
                { prev = true, next = true, wide = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            if btn == DIALOG_RESULT.PREV then
                goto NPC_113_0005
            end
            ::NPC_113_0007::
            btn = me:dialog(npc, text('SCRIPT_NPC_113_B6A1C3C4', text('MAP_NAME_1698')), { prev = true, next = true, wide = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            if btn == DIALOG_RESULT.PREV then
                goto NPC_113_0006
            end

            q = me:start_quest(quest.QUEST_TOTEM_CLOTHES)
            if q == nil then
                return
            end
            q:step(1)
            me:push_achievement(42, text('SCRIPT_NPC_113_05B31AB8'), 7, 16)
            return
        end

        if q:step() == 0 then
            btn = me:dialog(npc, text('SCRIPT_NPC_113_36EB0B73'), { prev = false, next = true, wide = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            local sel, lb = me:list(npc, text('SCRIPT_NPC_113_E3C7BB6E'),
                { text('SCRIPT_NPC_113_8CDBD785'), text('SCRIPT_NPC_113_D5EEF38C') }, { wide = true })
            if lb == DIALOG_RESULT.QUIT then
                return
            end
            if sel == nil or sel ~= 1 then
                return
            end
            ::NPC_113_0008::
            btn = me:dialog(npc, text('SCRIPT_NPC_113_4B7855D2'), { prev = false, next = true, wide = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            ::NPC_113_0009::
            btn = me:dialog(npc,
                text('SCRIPT_NPC_113_076F35B8'),
                { prev = true, next = true, wide = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            if btn == DIALOG_RESULT.PREV then
                goto NPC_113_0008
            end
            local has_any_totem = false
            for _, name in ipairs(totem_names) do
                if count_slots(me:items(name)) > 0 then
                    has_any_totem = true
                    break
                end
            end
            if not has_any_totem then
                me:dialog(npc, text('SCRIPT_NPC_113_56CA10B3'),
                    { prev = false, next = false, wide = true })
                return
            end
            ::NPC_113_0010::
            btn = me:dialog(npc, text('SCRIPT_NPC_113_BC52A6D7'), { prev = true, next = true, wide = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            if btn == DIALOG_RESULT.PREV then
                goto NPC_113_0009
            end
            ::NPC_113_0011::
            btn = me:dialog(npc, text('SCRIPT_NPC_113_DA87CF0D', id2item(20132):name()), { prev = true, next = true, wide = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            if btn == DIALOG_RESULT.PREV then
                goto NPC_113_0010
            end
            ::NPC_113_0012::
            btn = me:dialog(npc, text('SCRIPT_NPC_113_929A19F4'),
                { prev = true, next = true, wide = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            if btn == DIALOG_RESULT.PREV then
                goto NPC_113_0011
            end
            ::NPC_113_0013::
            btn = me:dialog(npc,
                text('SCRIPT_NPC_113_E7F2E148'),
                { prev = true, next = true, wide = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            if btn == DIALOG_RESULT.PREV then
                goto NPC_113_0012
            end
            ::NPC_113_0014::
            btn = me:dialog(npc, text('SCRIPT_NPC_113_B6A1C3C4', text('MAP_NAME_1698')), { prev = true, next = true, wide = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            if btn == DIALOG_RESULT.PREV then
                goto NPC_113_0013
            end
            q:step(1)
            me:push_achievement(42, text('SCRIPT_NPC_113_05B31AB8'), 7, 16)
            return
        end

        local seal_of_nature_name = id2item(20074):name()
        if q:step() == 1 then
            local cost = { ['여신의이슬'] = 1 }
            for _, name in ipairs(totem_names) do
                cost[name] = 3
            end
            if not me:rmitem(cost, ITEM_DELETE_TYPE.GIVE) then
                me:dialog(npc,
                    text('SCRIPT_NPC_113_0DBDC89B', id2item(20132):name(), text('MAP_NAME_1698')),
                    { prev = false, next = false })
                return
            end
            q:step(2)
            me:push_achievement(42, text('SCRIPT_NPC_113_EBA6F944', seal_of_nature_name), 7, 16)

            ::NPC_113_0015::
            btn = me:dialog(npc, text('SCRIPT_NPC_113_FBCA3573', seal_of_nature_name), { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            ::NPC_113_0016::
            btn = me:dialog(npc, text('SCRIPT_NPC_113_DA8EEB78', seal_of_nature_name, seal_of_nature_name),
                { prev = true, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            if btn == DIALOG_RESULT.PREV then
                goto NPC_113_0015
            end
            ::NPC_113_0017::
            btn = me:dialog(npc, text('SCRIPT_NPC_113_7E4E5D1C', seal_of_nature_name), { prev = true, next = false })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            if btn == DIALOG_RESULT.PREV then
                goto NPC_113_0016
            end
            return
        end

        if q:step() == 2 then
            if not me:has_items('자연의인장', 1) then
                me:dialog(npc, text('SCRIPT_NPC_113_FB20768E', seal_of_nature_name), { prev = false, next = false })
                return
            end
            local sel = me:list(npc, text('SCRIPT_NPC_113_B6D3F2BC'), {
                text('SCRIPT_NPC_113_FEFA492B', id2item(755):name()),
                text('SCRIPT_NPC_113_48F39886', id2item(756):name()),
                text('SCRIPT_NPC_113_DD907982', id2item(757):name()),
                text('SCRIPT_NPC_113_6CB59670', id2item(758):name()),
                text('SCRIPT_NPC_113_0C059C68', id2item(759):name()),
                text('SCRIPT_NPC_113_0530E39A', id2item(760):name()),
                text('SCRIPT_NPC_113_251455B8', id2item(761):name()),
                text('SCRIPT_NPC_113_4EF933CD', id2item(762):name()),
            })
            if sel == nil then
                return
            end
            if sel < 1 or sel > #armor_names then
                return
            end

            local armor_name = armor_names[sel]
            local code = me:exchange({ ['item'] = { ['자연의인장'] = 1 } },
                { ['item'] = { [armor_name] = 1 } }
            )
            if code == enum.exchange_result.LACK_COST then
                me:dialog(npc, text('SCRIPT_NPC_113_6A419106', seal_of_nature_name), { prev = false, next = false })
                return
            end
            local armor_display_name = name2item(armor_name):name()
            if code == enum.exchange_result.LACK_CAPACITY then
                me:dialog(npc, text('SCRIPT_NPC_113_73BF16CB', armor_display_name),
                    { prev = false, next = false })
                return
            end
            q:step(3)
            me:push_achievement(42, text('SCRIPT_NPC_113_4A0B86BD'), 7, 16)
            me:dialog(npc, text('SCRIPT_NPC_113_F3F458B6', armor_display_name, armor_display_name),
                { prev = false, next = false })
            return
        end

        me:dialog(npc, '.............', { prev = false, next = false })
    end
}
