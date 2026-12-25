-- npc: 하태현
local quest = require('lib.quest')
local enum = require('lib.enum')

local ACHIEVEMENT_700 = 15
local REQUIRED_ITEM = { ['나무가면'] = 50 }
local REWARD_ITEMS = { '진비투구', '경비투구', '법비모', '격비모' }
local REWARD_CLASSES = { text('PROMOTION_NAME_WARRIOR_0'), text('PROMOTION_NAME_ROGUE_0'), text('PROMOTION_NAME_MAGE_0'), text('PROMOTION_NAME_POET_0') }

return {
    on_click = function(me, npc)
        local q = me:quest(quest.QUEST_HATAEHYUN)
        local btn

        local wooden_mask_name = id2item(10107):name()
        if q == nil then
            ::NPC_190_0001::
            btn = me:dialog(npc, text('SCRIPT_NPC_190_A6DF3315'),
                { prev = false, next = true, wide = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            ::NPC_190_0002::
            btn = me:dialog(npc, text('SCRIPT_NPC_190_1A19788A'),
                { prev = true, next = true, wide = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            if btn == DIALOG_RESULT.PREV then
                goto NPC_190_0001
            end
            ::NPC_190_0003::
            btn = me:dialog(npc,
                text('SCRIPT_NPC_190_544D0A4F', wooden_mask_name, wooden_mask_name),
                { prev = true, next = true, wide = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            if btn == DIALOG_RESULT.PREV then
                goto NPC_190_0002
            end
            local sel, list_btn = me:list(npc, text('SCRIPT_NPC_190_64BBF507'),
                { text('SCRIPT_NPC_190_C61807F4'), text('SCRIPT_NPC_190_6C954DB7') }, { prev = false, wide = true })
            if list_btn == DIALOG_RESULT.QUIT then
                return
            end
            if sel == 2 then
                me:dialog(npc, text('SCRIPT_NPC_190_B1F8D88B'), { prev = false, next = false })
                return
            end
            if sel ~= 1 then
                return
            end
            q = me:start_quest(quest.QUEST_HATAEHYUN)
            if q == nil then
                me:dialog(npc, text('SCRIPT_LIB_QUEST_C6060FF7'), { prev = false, next = false })
                return
            end
            q:step(1)
            me:push_achievement(ACHIEVEMENT_700, text('SCRIPT_NPC_190_96C2C521', id2npc(190):name()), 7, 1)
            me:dialog(npc, text('SCRIPT_NPC_190_E28D864A', me:name()),
                { prev = false, next = false })
            return
        end

        if q:completed() then
            me:dialog(npc, text('SCRIPT_NPC_190_6662D1D1'), { prev = false, next = false })
            return
        end

        local step = q:step()
        if step == 1 then
            if not me:has_items(REQUIRED_ITEM) then
                me:dialog(npc, text('SCRIPT_NPC_190_B0D1C6C9', wooden_mask_name), { prev = false, next = false })
                return
            end
            ::NPC_190_0005::
            btn = me:dialog(npc, text('SCRIPT_NPC_190_E69CECE9'), { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            ::NPC_190_0006::
            btn = me:dialog(npc, text('SCRIPT_NPC_190_DC722C0B'), { prev = true, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            if btn == DIALOG_RESULT.PREV then
                goto NPC_190_0005
            end
            local jinbi_helmet = id2item(1327)
            local gyeongbi_helmet = id2item(1325)
            local beopbi_hat = id2item(1322)
            local gyeokbi_hat = id2item(1385)
            local sel2, list_btn2 = me:list(npc, text('SCRIPT_NPC_190_50CFB7A5'),
                { text('SCRIPT_NPC_190_B15A1E28', jinbi_helmet:name()), text('SCRIPT_NPC_190_B15A1E28', gyeongbi_helmet:name()), text('SCRIPT_NPC_190_B15A1E28', beopbi_hat:name()),
                    text('SCRIPT_NPC_190_B15A1E28', gyeokbi_hat:name()), text('SCRIPT_NPC_190_2368A3B5') }, { prev = false })
            if list_btn2 == DIALOG_RESULT.QUIT then
                return
            end
            if sel2 >= 0 and sel2 <= 4 then
                local item_name = REWARD_ITEMS[sel2]
                local class_name = REWARD_CLASSES[sel2]
                local code = me:exchange({ ['item'] = REQUIRED_ITEM },
                    { ['item'] = { [item_name] = 1 } }
                )
                if code == enum.exchange_result.LACK_COST then
                    me:dialog(npc, text('SCRIPT_NPC_190_B0D1C6C9', wooden_mask_name), { prev = false, next = false })
                    return
                end
                if code == enum.exchange_result.LACK_CAPACITY then
                    me:dialog(npc, text('SCRIPT_LIB_NPC_27BC3EB6', name2item(item_name):name()),
                        { prev = false, next = false })
                    return
                end
                q:complete()
                me:push_achievement(ACHIEVEMENT_700, text('SCRIPT_NPC_190_804186A4', text('MAP_NAME_976')), 7, 1)
                btn = me:dialog(npc, text('SCRIPT_NPC_190_87CB6207', name2item(item_name):name(), class_name), { prev = false, next = true })
                if btn == DIALOG_RESULT.QUIT then
                    return
                end
                btn = me:dialog(npc,
                    text('SCRIPT_NPC_190_08261566'),
                    { prev = false, next = false })
                if btn == DIALOG_RESULT.QUIT then
                    return
                end
                return
            end
            if sel2 == 5 then
                ::NPC_190_0008::
                btn = me:dialog(jinbi_helmet, text('SCRIPT_NPC_190_FA4BC990', jinbi_helmet:name()), { prev = false, next = true })
                if btn == DIALOG_RESULT.QUIT then
                    return
                end
                ::NPC_190_0009::
                btn = me:dialog(gyeongbi_helmet, text('SCRIPT_NPC_190_2FDA628E', gyeongbi_helmet:name()), { prev = true, next = true })
                if btn == DIALOG_RESULT.QUIT then
                    return
                end
                if btn == DIALOG_RESULT.PREV then
                    goto NPC_190_0008
                end
                ::NPC_190_0010::
                btn = me:dialog(beopbi_hat, text('SCRIPT_NPC_190_D7F44ACC', beopbi_hat:name()), { prev = true, next = true })
                if btn == DIALOG_RESULT.QUIT then
                    return
                end
                if btn == DIALOG_RESULT.PREV then
                    goto NPC_190_0009
                end
                ::NPC_190_0011::
                btn = me:dialog(gyeokbi_hat, text('SCRIPT_NPC_190_C02B1565', gyeokbi_hat:name()), { prev = false, next = false })
                if btn == DIALOG_RESULT.QUIT then
                    return
                end
                if btn == DIALOG_RESULT.PREV then
                    goto NPC_190_0010
                end
                return
            end
            return
        end

        me:dialog(npc, text('SCRIPT_NPC_190_6662D1D1'), { prev = false, next = false })
    end
}
