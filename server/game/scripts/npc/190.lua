-- npc: 하태현
local quest = require('lib.quest')
local enum = require('lib.enum')

local ACHIEVEMENT_700 = 15
local REQUIRED_ITEM = { ['나무가면'] = 50 }
local REWARD_ITEMS = { '진비투구', '경비투구', '법비모', '격비모' }
local REWARD_CLASSES = { '전사', '도적', '주술사', '도사' }

return {
    on_click = function(me, npc)
        local q = me:quest(quest.QUEST_HATAEHYUN)
        local btn

        if q == nil then
            ::NPC_190_0001::
            btn = me:dialog(npc, text('SCRIPT_NPC_190_A6DF3315'),
                { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            ::NPC_190_0002::
            btn = me:dialog(npc, text('SCRIPT_NPC_190_1A19788A'),
                { prev = true, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            if btn == DIALOG_RESULT.PREV then
                goto NPC_190_0001
            end
            ::NPC_190_0003::
            btn = me:dialog(npc,
                '그중에 가면종류가 신기한것이 많죠. 각종 나무가면과 또 철이나 다른 금속으로 만든 가면도 있다더군요.\n\n제가 그런 물건에 관심이 많아서 부탁드립니다만 나무가면 50개를 모아다 주실수 없으신가요? 50개면 종류별로 다 모을 수 있을것 같아서..',
                { prev = true, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            if btn == DIALOG_RESULT.PREV then
                goto NPC_190_0002
            end
            local sel, list_btn = me:list(npc, text('SCRIPT_NPC_190_64BBF507'),
                { '그런일이라면 맡겨만 주세요.', '가면이라. 전 그런것에 관심이 없어서요.' }, { prev = false })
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
            me:push_achievement(ACHIEVEMENT_700, text('SCRIPT_NPC_190_65497969'), 7, 1)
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
                me:dialog(npc, text('SCRIPT_NPC_190_1DD24948'), { prev = false, next = false })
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
            local sel2, list_btn2 = me:list(npc, text('SCRIPT_NPC_190_50CFB7A5'),
                { '진비투구를 주십시오.', '경비투구를 주십시오.', '법비모를 주십시오.', '격비모를 주십시오.', '어떤 투구들이 있는지 알려주십시오.' }, { prev = false })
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
                    me:dialog(npc, text('SCRIPT_NPC_190_1DD24948'), { prev = false, next = false })
                    return
                end
                if code == enum.exchange_result.LACK_CAPACITY then
                    me:dialog(npc, text('SCRIPT_LIB_NPC_27BC3EB6', item_name),
                        { prev = false, next = false })
                    return
                end
                q:complete()
                me:push_achievement(ACHIEVEMENT_700, text('SCRIPT_NPC_190_5B1B99AF'), 7, 1)
                btn = me:dialog(npc, text('SCRIPT_NPC_190_87CB6207', item_name, class_name), { prev = false, next = true })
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
                btn = me:dialog(id2item(1327), '진비투구는 전사를 위한 투구입니다.', { prev = false, next = true })
                if btn == DIALOG_RESULT.QUIT then
                    return
                end
                ::NPC_190_0009::
                btn = me:dialog(id2item(1325), '경비투구는 도적을 위한 투구입니다.', { prev = true, next = true })
                if btn == DIALOG_RESULT.QUIT then
                    return
                end
                if btn == DIALOG_RESULT.PREV then
                    goto NPC_190_0008
                end
                ::NPC_190_0010::
                btn = me:dialog(id2item(1322), '법비모는 주술사를 위한 투구입니다.', { prev = true, next = true })
                if btn == DIALOG_RESULT.QUIT then
                    return
                end
                if btn == DIALOG_RESULT.PREV then
                    goto NPC_190_0009
                end
                ::NPC_190_0011::
                btn = me:dialog(id2item(1385), '격비모는 도사를 위한 투구입니다.', { prev = false, next = false })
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
