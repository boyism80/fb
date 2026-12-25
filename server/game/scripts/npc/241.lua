-- npc: 주경원
local quest = require('lib.quest')
local enum = require('lib.enum')

return {
    on_click = function(me, npc)
        local q = me:quest(quest.QUEST_ALCOHOLIC_DRINK)
        local btn

        local snake_wine_name = id2item(2210):name()
        if q == nil then
            ::NPC_241_0001::
            btn = me:dialog(npc, text('SCRIPT_NPC_241_1E22D98F', me:name(), id2npc(241):name()),
                { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            ::NPC_241_0002::
            btn = me:dialog(npc, text('SCRIPT_NPC_241_D5067132'),
                { prev = true, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            if btn == DIALOG_RESULT.PREV then
                goto NPC_241_0001
            end
            ::NPC_241_0003::
            btn = me:dialog(npc, text('SCRIPT_NPC_241_A363C9D5'),
                { prev = true, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            if btn == DIALOG_RESULT.PREV then
                goto NPC_241_0002
            end
            local sel, lb = me:list(npc, text('SCRIPT_NPC_241_16E24C90'),
                { text('SCRIPT_NPC_241_AE7C018D'), text('SCRIPT_NPC_241_7CD993CD') }, { prev = false })
            if lb == DIALOG_RESULT.QUIT then
                return
            end
            if sel == nil or sel == 2 then
                if sel == 2 then
                    me:dialog(npc, text('SCRIPT_NPC_241_18D51DE8'), { prev = false, next = false })
                end
                return
            end
            if sel ~= 1 then
                return
            end
            q = me:start_quest(quest.QUEST_ALCOHOLIC_DRINK)
            if q == nil then
                return
            end
            q:step(1)
            me:push_achievement(40, text('SCRIPT_NPC_241_1D13B644', snake_wine_name), 7, 20)
            me:dialog(npc,
                text('SCRIPT_NPC_241_9F07B831', snake_wine_name, snake_wine_name, id2item(3020):name(), id2item(3049):name()),
                { prev = false, next = false, wide = true })
            return
        end

        if q:step() == 0 then
            ::NPC_241_0010::
            btn = me:dialog(npc, text('SCRIPT_NPC_241_1E22D98F', me:name(), id2npc(241):name()),
                { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            ::NPC_241_0011::
            btn = me:dialog(npc, text('SCRIPT_NPC_241_D5067132'),
                { prev = true, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            if btn == DIALOG_RESULT.PREV then
                goto NPC_241_0010
            end
            btn = me:dialog(npc, text('SCRIPT_NPC_241_A363C9D5'),
                { prev = true, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            if btn == DIALOG_RESULT.PREV then
                goto NPC_241_0011
            end
            local sel, lb = me:list(npc, text('SCRIPT_NPC_241_16E24C90'),
                { text('SCRIPT_NPC_241_AE7C018D'), text('SCRIPT_NPC_241_7CD993CD') }, { prev = false })
            if lb == DIALOG_RESULT.QUIT then
                return
            end
            if sel == nil or sel == 2 then
                me:dialog(npc, text('SCRIPT_NPC_241_18D51DE8'), { prev = false, next = false })
                return
            end
            if sel ~= 1 then
                return
            end
            q:step(1)
            me:push_achievement(40, text('SCRIPT_NPC_241_1D13B644', snake_wine_name), 7, 20)
            me:dialog(npc,
                text('SCRIPT_NPC_241_9F07B831', snake_wine_name, snake_wine_name, id2item(3020):name(), id2item(3049):name()),
                { prev = false, next = false, wide = true })
            return
        end

        local kirin_blood_name = id2item(10267):name()
        if q:step() == 1 then
            if not me:has_items({ ['뱀고기'] = 100, ['좋은뱀고기'] = 5 }) then
                me:dialog(npc, text('SCRIPT_NPC_241_A48D0811', snake_wine_name, id2item(3020):name(), id2item(3049):name()), { prev = false, next = false })
                return
            end
            ::NPC_241_0020::
            btn = me:dialog(npc, text('SCRIPT_NPC_241_388F5FBE', id2item(3020):name(), id2item(3049):name()),
                { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            ::NPC_241_0021::
            btn = me:dialog(npc,
                text('SCRIPT_NPC_241_4C9864EC'),
                { prev = true, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            if btn == DIALOG_RESULT.PREV then
                goto NPC_241_0020
            end
            local sel = me:list(npc, text('SCRIPT_NPC_241_2DEA64FC'), { text('SCRIPT_NPC_241_051248C8'), text('SCRIPT_NPC_241_1C54139E') }, { prev = false })
            if sel == nil or sel ~= 1 then
                return
            end
            local code = me:exchange({ ['item'] = { ['뱀고기'] = 100, ['좋은뱀고기'] = 5 } }, { ['spell'] = { '청심초' } },
                { delete_type = ITEM_DELETE_TYPE.GIVE })
            if code == enum.exchange_result.LACK_CAPACITY then
                me:dialog(npc, text('SCRIPT_LIB_CASTLE_NPC_0171BD4A'), { prev = false, next = false })
                return
            elseif code == enum.exchange_result.LACK_COST then
                return
            end
            q:step(2)
            me:push_achievement(40, text('SCRIPT_NPC_241_93D48087', snake_wine_name), 7, 20)
            ::NPC_241_0030::
            btn = me:dialog(npc,
                text('SCRIPT_NPC_241_24128EEF', id2item(3020):name(), kirin_blood_name, kirin_blood_name),
                { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            ::NPC_241_0031::
            btn = me:dialog(npc, text('SCRIPT_NPC_241_C2F2B06F', kirin_blood_name),
                { prev = true, next = false })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            if btn == DIALOG_RESULT.PREV then
                goto NPC_241_0030
            end
            return
        end

        if q:step() == 2 or (q:step() == 3 and not me:has_items('청심사주', 1)) then
            local materials = { ['기린의피'] = 1, ['청심초'] = 5 }
            if not me:has_items(materials) then
                me:dialog(npc, text('SCRIPT_NPC_241_D1B73B28', kirin_blood_name), { prev = false, next = false })
                return
            end
            ::NPC_241_0040::
            btn = me:dialog(npc, text('SCRIPT_NPC_241_0DD2D88F'), { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            btn = me:dialog(npc, text('SCRIPT_NPC_241_1B8F03A8', id2npc(186):name()),
                { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            local code = me:exchange({ ['item'] = materials },
                { ['item'] = { ['청심사주'] = 2 } }
            )
            if code == enum.exchange_result.LACK_COST then
                me:dialog(npc, text('SCRIPT_NPC_241_D1B73B28', kirin_blood_name), { prev = false, next = false })
                return
            end
            if code == enum.exchange_result.LACK_CAPACITY then
                me:dialog(npc, text('SCRIPT_NPC_113_73BF16CB', snake_wine_name), { prev = false, next = false })
                return
            end
            if q:step() == 2 then
                q:step(3)
                me:push_achievement(40, text('SCRIPT_NPC_241_5B572DAF', snake_wine_name, id2npc(186):name()), 7, 20)
            end
            return
        end

        me:dialog(npc, text('SCRIPT_NPC_241_5C427495', snake_wine_name), { prev = false, next = false })
    end
}
