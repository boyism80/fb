-- npc: 도성연
local quest = require('lib.quest')
local enum = require('lib.enum')

return {
    on_click = function(me, npc)
        local q = me:quest(quest.QUEST_DOJAEYOUNG_HERB)
        if q == nil then
            me:dialog(npc, text('SCRIPT_NPC_108_2665FFDB'), { prev = false, next = false })
            return
        end

        if q:step() < 2 then
            ::NPC_108_0001::
            local btn = me:dialog(npc, text('SCRIPT_NPC_108_2665FFDB'), { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            ::NPC_108_0002::
            btn = me:dialog(npc, text('SCRIPT_NPC_108_96721212'), { prev = true, next = false })
            if btn == DIALOG_RESULT.PREV then
                goto NPC_108_0001
            end
            return
        end

        if q:step() == 2 then
            ::NPC_108_0010::
            local btn = me:dialog(npc, text('SCRIPT_NPC_108_17B2814D', me:name()),
                { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            ::NPC_108_0011::
            btn = me:dialog(npc,
                text('SCRIPT_NPC_108_2BECEB7C', me:name()), { prev = true, next = true })
            if btn == DIALOG_RESULT.PREV then
                goto NPC_108_0010
            end
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            ::NPC_108_0012::
            btn = me:dialog(npc, text('SCRIPT_NPC_108_B7EE0006', text('MAP_NAME_976'), id2item(10184):name()),
                { prev = true, next = true })
            if btn == DIALOG_RESULT.PREV then
                goto NPC_108_0011
            end
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            ::NPC_108_0013::
            btn = me:dialog(npc,
                text('SCRIPT_NPC_108_C01D6FDE', text('MAP_NAME_976')),
                { prev = true, next = true })
            if btn == DIALOG_RESULT.PREV then
                goto NPC_108_0012
            end
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            local sel = me:list(npc, text('SCRIPT_NPC_108_9EC21437', me:name()), { text('SCRIPT_NPC_108_7E0E4AE6'), text('SCRIPT_NPC_108_21752834') }, { prev = false })
            if sel == nil then
                return
            end
            if sel == 2 then
                me:dialog(npc, text('SCRIPT_NPC_108_EE44BA9C'), { prev = false, next = false })
                return
            end
            if sel ~= 1 then
                return
            end
            q:step(3)
            me:push_achievement(9, text('SCRIPT_NPC_108_96C2C521', id2npc(108):name()), 7, 1)
            ::NPC_108_0015::
            btn = me:dialog(npc, text('SCRIPT_NPC_108_BBF50C73', id2item(10184):name()),
                { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            ::NPC_108_0016::
            btn = me:dialog(npc, text('SCRIPT_NPC_108_CFE59F97', me:name()), { prev = true, next = true })
            if btn == DIALOG_RESULT.PREV then
                goto NPC_108_0015
            end
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            local warp_sel, warp_btn = me:list(npc, text('SCRIPT_NPC_108_58D270D5'), { text('SCRIPT_NPC_108_C67C946B'), text('SCRIPT_NPC_108_DDEA43C2') })
            if warp_btn ~= DIALOG_RESULT.QUIT and warp_sel == 1 then
                local map = id2map(1091)
                if map ~= nil then
                    me:map(map, { 16, 37 })
                end
            end
            return
        end

        if q:step() == 3 then
            local btn
            if not me:has_items('인어의방울', 1) then
                local warp_sel, warp_btn = me:list(npc, text('SCRIPT_NPC_108_4FF3D9D6', id2item(10184):name()),
                    { text('SCRIPT_NPC_108_C67C946B'), text('SCRIPT_NPC_108_DDEA43C2') })
                if warp_btn ~= DIALOG_RESULT.QUIT and warp_sel == 1 then
                    local map = id2map(1091)
                    if map ~= nil then
                        me:map(map, { 16, 37 })
                    end
                end
                return
            end
            ::NPC_108_0020::
            btn = me:dialog(npc, text('SCRIPT_NPC_108_A0045A21'), { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            ::NPC_108_0021::
            btn = me:dialog(npc, text('SCRIPT_NPC_108_91E21459', id2item(10185):name()),
                { prev = true, next = true })
            if btn == DIALOG_RESULT.PREV then
                goto NPC_108_0020
            end
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            ::NPC_108_0022::
            btn = me:dialog(npc, text('SCRIPT_NPC_108_D3A2151F', id2item(10185):name()), { prev = true, next = true })
            if btn == DIALOG_RESULT.PREV then
                goto NPC_108_0021
            end
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            local sel = me:list(npc, text('SCRIPT_NPC_108_D23FC7EA', me:name(), id2item(10185):name()),
                { text('SCRIPT_NPC_108_56E154AA'), text('SCRIPT_NPC_108_0A57AA2C') }, { prev = false })
            if sel == nil then
                return
            end
            if sel == 2 then
                me:dialog(npc, text('SCRIPT_NPC_108_2B43162B'), { prev = false, next = false })
                return
            end
            if sel ~= 1 then
                return
            end
            if not me:rmitem('인어의방울', 1, ITEM_DELETE_TYPE.GIVE) then
                return
            end
            q:step(4)
            btn = me:dialog(npc, text('SCRIPT_NPC_108_B25ACF20', id2item(10185):name(), id2mob(586):name()), { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            local warp_sel, warp_btn = me:list(npc, text('SCRIPT_NPC_108_3D5AFF90'), { text('SCRIPT_NPC_108_C67C946B'), text('SCRIPT_NPC_108_DDEA43C2') })
            if warp_btn ~= DIALOG_RESULT.QUIT and warp_sel == 1 then
                local map = id2map(1091)
                if map ~= nil then
                    me:map(map, { 16, 37 })
                end
            end
            return
        end

        if q:step() == 4 then
            local btn
            if not me:has_items('인어의거울', 1) then
                local warp_sel, warp_btn = me:list(npc, text('SCRIPT_NPC_108_4FF3D9D6', id2item(10185):name()),
                    { text('SCRIPT_NPC_108_C67C946B'), text('SCRIPT_NPC_108_DDEA43C2') })
                if warp_btn ~= DIALOG_RESULT.QUIT and warp_sel == 1 then
                    local map = id2map(1091)
                    if map ~= nil then
                        me:map(map, { 16, 37 })
                    end
                end
                return
            end
            ::NPC_108_0030::
            btn = me:dialog(npc, text('SCRIPT_NPC_108_9A233E42'), { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            ::NPC_108_0031::
            btn = me:dialog(npc,
                text('SCRIPT_NPC_108_5206DF46', id2item(2136):name()),
                { prev = true, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            if btn == DIALOG_RESULT.PREV then
                goto NPC_108_0030
            end
            local code = me:exchange({ ['item'] = { ['인어의거울'] = 1 } },
                { ['item'] = { ['봉마의목걸이'] = 1 } }
            )
            if code == enum.exchange_result.LACK_COST then
                me:dialog(npc, text('SCRIPT_NPC_108_6A419106', id2item(10185):name()), { prev = false, next = false })
                return
            end
            if code == enum.exchange_result.LACK_CAPACITY then
                me:dialog(npc, text('SCRIPT_NPC_108_5E49A0C5', id2item(2136):name()), { prev = false, next = false })
                return
            end
            q:step(5)
            me:push_achievement(9, text('SCRIPT_NPC_108_CF5FB4F0', text('MAP_NAME_976')), 7, 1)
            me:dialog(npc, text('SCRIPT_NPC_108_44ECAA5C'), { prev = false, next = false })
            return
        end

        me:dialog(npc, text('SCRIPT_NPC_108_A4A61734', me:name()), { prev = false, next = false })
    end
}
