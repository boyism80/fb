-- npc: 조염
local quest = require('lib.quest')
local enum = require('lib.enum')

local ITEM_BONG_BOOK = '봉래산전설'

return {
    on_click = function(me, npc)
        local dq = me:quest(quest.QUEST_DETECTIVE)
        if dq and not dq:completed() then
            local ds = dq:step()
            if ds == 3 or ds == 4 then
                local sel, list_btn = me:list(npc, text('SCRIPT_NPC_117_B1A8864E'), {
                    text('SCRIPT_NPC_117_582C35B0'),
                    text('SCRIPT_NPC_117_10680024'),
                    text('SCRIPT_NPC_117_57BF1A9C'),
                    text('SCRIPT_NPC_117_C16E29D8'),
                }, { prev = false })
                if list_btn == DIALOG_RESULT.QUIT then
                    return
                end
                if sel == 1 then
                    goto NPC_117_BOOK
                end
                if sel == 2 then
                    ::NPC_117_0010::
                    local btn = me:dialog(npc, text('SCRIPT_NPC_117_822B893A'),
                        { prev = false, next = true })
                    if btn == DIALOG_RESULT.QUIT then
                        return
                    end
                    btn = me:dialog(npc, text('SCRIPT_NPC_117_CA124BAC'), { prev = true, next = true })
                    if btn == DIALOG_RESULT.QUIT then
                        return
                    end
                    if btn == DIALOG_RESULT.PREV then
                        goto NPC_117_0010
                    end
                    dq:step(4)
                elseif sel == 3 then
                    ::NPC_117_0020::
                    local btn = me:dialog(npc, text('SCRIPT_NPC_117_9D45DFD9'),
                        { prev = false, next = true })
                    if btn == DIALOG_RESULT.QUIT then
                        return
                    end
                    btn = me:dialog(npc, text('SCRIPT_NPC_117_3D5D937B'),
                        { prev = true, next = true })
                    if btn == DIALOG_RESULT.QUIT then
                        return
                    end
                    if btn == DIALOG_RESULT.PREV then
                        goto NPC_117_0020
                    end
                    dq:step(4)
                else
                    ::NPC_117_0030::
                    local btn = me:dialog(npc, text('SCRIPT_NPC_117_7CD62672'),
                        { prev = false, next = true })
                    if btn == DIALOG_RESULT.QUIT then
                        return
                    end
                    btn = me:dialog(npc, text('SCRIPT_NPC_117_88A3CBD0'),
                        { prev = true, next = true })
                    if btn == DIALOG_RESULT.QUIT then
                        return
                    end
                    if btn == DIALOG_RESULT.PREV then
                        goto NPC_117_0030
                    end
                    dq:step(4)
                end
                return
            end
            if ds == 6 then
                local sel, list_btn = me:list(npc, text('SCRIPT_NPC_117_217CE928'), {
                    text('SCRIPT_NPC_117_FD0999AD'),
                    text('SCRIPT_NPC_117_1639D65A'),
                    text('SCRIPT_NPC_117_2F10B0E5'),
                }, { prev = false })
                if list_btn == DIALOG_RESULT.QUIT then
                    return
                end
                if sel == 1 then
                    dq:step(7)
                    me:dialog(npc, text('SCRIPT_NPC_117_F443660D'), { prev = false, next = false })
                end
                return
            end
            if ds == 14 then
                local sel, list_btn = me:list(npc, text('SCRIPT_NPC_117_5CD900A5'), {
                    text('SCRIPT_NPC_117_3D9687E2'),
                    text('SCRIPT_NPC_117_80422067'),
                    text('SCRIPT_NPC_117_5065A779'),
                }, { prev = false })
                if list_btn == DIALOG_RESULT.QUIT then
                    return
                end
                if sel == 1 then
                    ::NPC_117_0001::
                    local btn = me:dialog(npc, text('SCRIPT_NPC_117_19962C07'), { prev = false, next = true })
                    if btn == DIALOG_RESULT.QUIT then
                        return
                    end
                    ::NPC_117_0002::
                    btn = me:dialog(npc, text('SCRIPT_NPC_117_AC045488'), { prev = true, next = true })
                    if btn == DIALOG_RESULT.QUIT then
                        return
                    end
                    if btn == DIALOG_RESULT.PREV then
                        goto NPC_117_0001
                    end
                    dq:step(15)
                    me:dialog(npc, text('SCRIPT_NPC_117_5B1688FA'),
                        { prev = false, next = false })
                end
                return
            end
        end

        ::NPC_117_BOOK::
        local q = me:quest(quest.QUEST_BONG_BOOK)
        local has_book = me:has_items(ITEM_BONG_BOOK, 1)

        if q == nil then
            local selected = me:list(npc, text('SCRIPT_NPC_117_F34753A7'), { text('SCRIPT_NPC_117_337268FA'), text('SCRIPT_NPC_117_78F83245') })
            if selected == nil then
                return
            end
            if selected == 1 then
                if me:mkitem(ITEM_BONG_BOOK, 1) == nil then
                    me:dialog(npc, text('SCRIPT_NPC_117_5A605341'), { prev = false, next = false })
                    return
                end
                local q = me:start_quest(quest.QUEST_BONG_BOOK)
                if q == nil then
                    me:dialog(npc, text('SCRIPT_LIB_QUEST_C6060FF7'), { prev = false, next = false })
                    return
                end
                local btn = me:dialog(npc, text('SCRIPT_NPC_117_E0FB8948'), { prev = false, next = false })
                if btn == DIALOG_RESULT.QUIT then
                    return
                end
            else
                me:dialog(npc, text('SCRIPT_NPC_117_692DDF99'), { prev = false, next = false })
            end
            return
        end

        if not has_book then
            local btn = me:dialog(npc, text('SCRIPT_NPC_117_0E292B0F'), { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            local selected = me:list(npc, text('SCRIPT_NPC_117_AE21F9D9'), { text('SCRIPT_NPC_117_71BEBC2F', id2item(10230):name()), text('SCRIPT_NPC_117_531E57EF') })
            if selected == nil or selected ~= 1 then
                return
            end
            local code = me:exchange({ ['money'] = 1000 },
                { ['item'] = { [ITEM_BONG_BOOK] = 1 } }
            )
            if code == enum.exchange_result.LACK_COST then
                me:dialog(npc, text('SCRIPT_NPC_117_B844C86E'), { prev = false, next = false })
                return
            end
            if code == enum.exchange_result.LACK_CAPACITY then
                me:dialog(npc, text('SCRIPT_NPC_117_5A605341'), { prev = false, next = false })
                return
            end
            local btn = me:dialog(npc, text('SCRIPT_NPC_117_5A4A6C74'), { prev = false, next = false })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
        else
            me:dialog(npc, text('SCRIPT_NPC_117_44D9A2E5', id2item(10230):name()), { prev = false, next = false })
        end
    end
}
