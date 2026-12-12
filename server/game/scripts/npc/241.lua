-- npc: 주경원
local quest = require('lib.quest')
local enum = require('lib.enum')

return {
    on_click = function(me, npc)
        local q = me:quest(quest.QUEST_ALCOHOLIC_DRINK)
        local btn

        if q == nil then
            ::NPC_241_0001::
            btn = me:dialog(npc, text('SCRIPT_NPC_241_8C9A2298', me:name()),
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
                { '제가 도와드리죠. 뱀을 구해 드리면 되는 건가요?', '뱀술말고 다른 술을 만드시면 되지 않나요?' }, { prev = false })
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
            me:push_achievement(40, text('SCRIPT_NPC_241_C819E160'), 7, 20)
            me:dialog(npc,
                text('SCRIPT_NPC_241_7D3082AE'),
                { prev = false, next = false })
            return
        end

        if q:step() == 0 then
            ::NPC_241_0010::
            btn = me:dialog(npc, text('SCRIPT_NPC_241_8C9A2298', me:name()),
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
                { '제가 도와드리죠. 뱀을 구해 드리면 되는 건가요?', '뱀술말고 다른 술을 만드시면 되지 않나요?' }, { prev = false })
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
            me:push_achievement(40, text('SCRIPT_NPC_241_C819E160'), 7, 20)
            me:dialog(npc,
                text('SCRIPT_NPC_241_7D3082AE'),
                { prev = false, next = false })
            return
        end

        if q:step() == 1 then
            if not me:has_items({ ['뱀고기'] = 100, ['좋은뱀고기'] = 5 }) then
                me:dialog(npc, text('SCRIPT_NPC_241_D8D6A246'), { prev = false, next = false })
                return
            end
            ::NPC_241_0020::
            btn = me:dialog(npc, text('SCRIPT_NPC_241_1DFE656E'),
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
                ITEM_DELETE_TYPE.GIVE)
            if code == enum.exchange_result.LACK_CAPACITY then
                me:dialog(npc, text('SCRIPT_LIB_CASTLE_NPC_0171BD4A'), { prev = false, next = false })
                return
            elseif code == enum.exchange_result.LACK_COST then
                return
            end
            q:step(2)
            me:push_achievement(40, text('SCRIPT_NPC_241_07BC1097'), 7, 20)
            ::NPC_241_0030::
            btn = me:dialog(npc,
                text('SCRIPT_NPC_241_439CB1AC'),
                { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            ::NPC_241_0031::
            btn = me:dialog(npc, text('SCRIPT_NPC_241_A0C9808D'),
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
                me:dialog(npc, text('SCRIPT_NPC_241_43F33FD2'), { prev = false, next = false })
                return
            end
            ::NPC_241_0040::
            btn = me:dialog(npc, text('SCRIPT_NPC_241_0DD2D88F'), { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            btn = me:dialog(npc, text('SCRIPT_NPC_241_9F6AE2AA'),
                { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            local code = me:exchange({ ['item'] = materials },
                { ['item'] = { ['청심사주'] = 2 } }
            )
            if code == enum.exchange_result.LACK_COST then
                me:dialog(npc, text('SCRIPT_NPC_241_43F33FD2'), { prev = false, next = false })
                return
            end
            if code == enum.exchange_result.LACK_CAPACITY then
                me:dialog(npc, text('SCRIPT_NPC_113_73BF16CB', text('SCRIPT_NPC_241_C0813BC6')), { prev = false, next = false })
                return
            end
            if q:step() == 2 then
                q:step(3)
                me:push_achievement(40, text('SCRIPT_NPC_241_648F5A21'), 7, 20)
            end
            return
        end

        me:dialog(npc, text('SCRIPT_NPC_241_CEE02C6B'), { prev = false, next = false })
    end
}
