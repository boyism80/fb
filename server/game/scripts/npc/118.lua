-- npc: 진진
local quest = require('lib.quest')
local enum = require('lib.enum')
local npc_lib = require('lib.npc')

return {
    on_click = function(me, npc)
        local dq = me:quest(quest.QUEST_DETECTIVE)
        if dq and not dq:completed() then
            local ds = dq:step()
            if ds == 7 then
                ::NPC_118_0001::
                local btn = me:dialog(npc, text('SCRIPT_NPC_118_E1432729'), { prev = false, next = true })
                if btn == DIALOG_RESULT.QUIT then
                    return
                end
                ::NPC_118_0002::
                local sel, list_btn = me:list(npc, text('SCRIPT_NPC_118_D8D79842'), {
                    text('SCRIPT_NPC_118_6AFAECFD'),
                    text('SCRIPT_NPC_118_ABF32F68'),
                }, { prev = true })
                if list_btn == DIALOG_RESULT.QUIT then
                    return
                end
                if list_btn == DIALOG_RESULT.PREV then
                    goto NPC_118_0001
                end
                if sel == 1 then
                    dq:step(8)
                    me:dialog(npc, text('SCRIPT_NPC_118_5E220C18'), { prev = false, next = false })
                else
                    me:dialog(npc, text('SCRIPT_NPC_118_97B09DB0'), { prev = false, next = false })
                end
                return
            end
            if ds == 9 then
                local sel, list_btn = me:list(npc, text('SCRIPT_NPC_118_7957A75C'), {
                    text('SCRIPT_NPC_118_6889A38D'),
                    text('SCRIPT_NPC_118_B6CF2AB1'),
                }, { prev = false })
                if list_btn == DIALOG_RESULT.QUIT then
                    return
                end
                if sel == 2 then
                    return
                end
                sel, list_btn = me:list(npc, text('SCRIPT_NPC_118_54606A63'), {
                    text('SCRIPT_NPC_118_0CB128C1'),
                    text('SCRIPT_NPC_118_B6CF2AB1'),
                }, { prev = false })
                if list_btn == DIALOG_RESULT.QUIT then
                    return
                end
                if sel == 2 then
                    return
                end
                sel, list_btn = me:list(npc, text('SCRIPT_NPC_118_37B620F3'), {
                    text('SCRIPT_NPC_118_2ACDD98D'),
                    text('SCRIPT_NPC_118_B6CF2AB1'),
                }, { prev = false })
                if list_btn == DIALOG_RESULT.QUIT then
                    return
                end
                if sel == 2 then
                    return
                end
                sel, list_btn = me:list(npc, text('SCRIPT_NPC_118_864C1E1C'), {
                    text('SCRIPT_NPC_118_3343AB80'),
                    text('SCRIPT_NPC_118_B6CF2AB1'),
                }, { prev = false })
                if list_btn == DIALOG_RESULT.QUIT then
                    return
                end
                if sel == 2 then
                    return
                end
                sel, list_btn = me:list(npc, text('SCRIPT_NPC_118_CAE098E7'), {
                    text('SCRIPT_NPC_118_42ED4772'),
                    text('SCRIPT_NPC_118_B6CF2AB1'),
                }, { prev = false })
                if list_btn == DIALOG_RESULT.QUIT then
                    return
                end
                if sel == 2 then
                    return
                end
                sel, list_btn = me:list(npc, text('SCRIPT_NPC_118_DB88E84D'), {
                    text('SCRIPT_NPC_118_9E4F1CA9'),
                    text('SCRIPT_NPC_118_2382D2EA'),
                }, { prev = false })
                if list_btn == DIALOG_RESULT.QUIT then
                    return
                end
                if sel == 2 then
                    return
                end
                sel, list_btn = me:list(npc, text('SCRIPT_NPC_118_B78B351A'), {
                    text('SCRIPT_NPC_118_99E6E129'),
                    text('SCRIPT_NPC_118_4B4A56FB'),
                    text('SCRIPT_NPC_118_327A005E'),
                    text('SCRIPT_NPC_118_1325FBD8'),
                }, { prev = false })
                if list_btn == DIALOG_RESULT.QUIT then
                    return
                end
                if sel == 1 or sel == 3 or sel == 4 then
                    me:dialog(npc, text('SCRIPT_NPC_118_5497A77C'), { prev = false, next = false })
                    return
                end
                sel, list_btn = me:list(npc, text('SCRIPT_NPC_118_3D9B3BB1'), {
                    text('SCRIPT_NPC_118_8D86203D'),
                    text('SCRIPT_NPC_118_B6CF2AB1'),
                }, { prev = false })
                if list_btn == DIALOG_RESULT.QUIT then
                    return
                end
                if sel == 2 then
                    return
                end
                sel, list_btn = me:list(npc, text('SCRIPT_NPC_118_1F0D2B47'), {
                    text('SCRIPT_NPC_118_8A4D62B7'),
                    text('SCRIPT_NPC_118_F149D479'),
                    text('SCRIPT_NPC_118_2822F772'),
                    text('SCRIPT_NPC_118_44F95541'),
                }, { prev = false })
                if list_btn == DIALOG_RESULT.QUIT then
                    return
                end
                if sel == 1 or sel == 2 or sel == 3 then
                    me:dialog(npc, text('SCRIPT_NPC_118_5497A77C'), { prev = false, next = false })
                    return
                end
                sel, list_btn = me:list(npc, text('SCRIPT_NPC_118_9B6F05E9'), {
                    text('SCRIPT_NPC_118_A622D710'),
                    text('SCRIPT_NPC_118_1E0BF3C2'),
                }, { prev = false })
                if list_btn == DIALOG_RESULT.QUIT then
                    return
                end
                if sel == 1 then
                    me:dialog(npc, text('SCRIPT_NPC_118_A56C27E6'), { prev = false, next = false })
                    return
                end
                ::NPC_118_0009::
                local btn = me:dialog(npc, text('SCRIPT_NPC_118_699ED9D0'), { prev = false, next = true })
                if btn == DIALOG_RESULT.QUIT then
                    return
                end
                ::NPC_118_0010::
                btn = me:dialog(npc, text('SCRIPT_NPC_118_0FEA2351'), { prev = true, next = true })
                if btn == DIALOG_RESULT.QUIT then
                    return
                end
                if btn == DIALOG_RESULT.PREV then
                    goto NPC_118_0009
                end
                btn = me:dialog(npc, text('SCRIPT_NPC_118_75522382'), { prev = false, next = true })
                if btn == DIALOG_RESULT.QUIT then
                    return
                end
                dq:step(10)
                me:dialog(npc, text('SCRIPT_NPC_118_4973DDFE'), { prev = false, next = false })
                return
            end
            if ds > 0 and ds < 10 then
                me:dialog(npc, text('SCRIPT_NPC_118_C37ABC0C'), { prev = false, next = false })
                return
            end
            if ds >= 10 and ds < 16 then
                me:dialog(npc, text('SCRIPT_NPC_118_6C6AC092'), { prev = false, next = false })
                return
            end
        end

        local q = me:quest(quest.QUEST_JINJIN)
        local lighthouse = me:quest(quest.QUEST_LIGHTHOUSE)

        if q ~= nil and lighthouse ~= nil and not lighthouse:completed() and npc_lib.reissue_quest_item(me, npc, '선장의일기1', { ['초보도시락'] = 1 }, id2item(3057):name()) then
            return
        end

        if q == nil then
            if lighthouse == nil or lighthouse:completed() or lighthouse:step() ~= 1 then
                goto NPC_118_DEFAULT
            end
            if not me:has_items('초보도시락', 1) then
                goto NPC_118_DEFAULT
            end
            local sel, lb = me:list(npc, text('SCRIPT_NPC_118_920DF8DF'), { text('SCRIPT_NPC_118_87A57286'), text('SCRIPT_NPC_118_C474687F') })
            if lb == DIALOG_RESULT.QUIT then
                return
            end
            if sel == nil or sel ~= 1 then
                return
            end
            local code = me:exchange({ ['item'] = { ['초보도시락'] = 1 } },
                { ['item'] = { ['선장의일기1'] = 1 } }
            )
            if code == enum.exchange_result.LACK_COST then
                me:dialog(npc, text('SCRIPT_NPC_118_94666F90'), { prev = false, next = false })
                return
            elseif code == enum.exchange_result.LACK_CAPACITY then
                me:dialog(npc, text('SCRIPT_NPC_118_73BF16CB', id2item(20144):name()), { prev = false, next = false })
                return
            end
            q = me:start_quest(quest.QUEST_JINJIN)
            if q == nil then
                me:dialog(npc, text('SCRIPT_LIB_QUEST_C6060FF7'), { prev = false, next = false })
                return
            end
            q:complete()
            lighthouse:step(2)
            me:push_achievement(32, text('SCRIPT_NPC_118_660D7E43', id2npc(174):name()), 7, 1)
            me:dialog(npc, text('SCRIPT_NPC_118_CE864813'), { prev = false, next = false })
            return
        end

        ::NPC_118_DEFAULT::
        me:dialog(npc, text('SCRIPT_NPC_118_45EB3201'),
            { prev = false, next = false })
    end
}
