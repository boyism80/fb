-- npc: 암표상
local enum = require('lib.enum')

return {
    on_click = function(me, npc)
        local TICKET_PRICE = 8000

        ::NPC_53_0001::
        local button = me:dialog(npc, text('SCRIPT_NPC_53_7F83B146'), { prev = false, next = true })
        if button == DIALOG_RESULT.QUIT then
            return
        end

        ::NPC_53_0002::
        local selected, button = me:list(npc, text('SCRIPT_NPC_53_CB3ED0A2', id2item(20241):name()), { text('SCRIPT_NPC_53_6880859C'), text('SCRIPT_NPC_53_06F299EE') },
            { prev = true })
        if button == DIALOG_RESULT.QUIT then
            return
        end
        if button == DIALOG_RESULT.PREV then
            goto NPC_53_0001
        end

        if selected == 1 then
            local selected2, button2 = me:list(npc, text('SCRIPT_NPC_53_2070D1A4', id2item(20241):name()), { text('SCRIPT_NPC_53_B4FC3FA5'), text('SCRIPT_NPC_53_BB1027EF') },
                { prev = false })
            if button2 == DIALOG_RESULT.QUIT then
                return
            end

            if selected2 == 1 then
                button = me:dialog(npc, text('SCRIPT_NPC_53_4E1F87E1'), { prev = false, next = true })
                if button == DIALOG_RESULT.QUIT then
                    return
                end

                local code = me:exchange({ ['money'] = TICKET_PRICE },
                    { ['item'] = { ['부여-일본쾌속승선권'] = 1 } }
                )
                if code == enum.exchange_result.LACK_COST then
                    me:dialog(npc, text('SCRIPT_NPC_53_A89C446A'), { prev = false, next = false })
                    return
                end
                if code == enum.exchange_result.LACK_CAPACITY then
                    me:dialog(npc, text('SCRIPT_NPC_117_5A605341'), { prev = false, next = false })
                    return
                end
                me:dialog(npc, text('SCRIPT_NPC_53_8BCAC1FE'), { prev = false, next = false })
                return
            elseif selected2 == 2 then
                ::NPC_53_0003::
                button = me:dialog(npc, text('SCRIPT_NPC_53_DD4E1CB3'), { prev = false, next = true })
                if button == DIALOG_RESULT.QUIT then
                    return
                end

                ::NPC_53_0004::
                button = me:dialog(npc, text('SCRIPT_NPC_53_3D0598D1', id2item(4000):name()), { prev = true, next = true })
                if button == DIALOG_RESULT.QUIT then
                    return
                end
                if button == DIALOG_RESULT.PREV then
                    goto NPC_53_0003
                end

                ::NPC_53_0005::
                local selected3, button3 = me:list(npc, text('SCRIPT_NPC_53_2F20D064'), { text('SCRIPT_NPC_53_C8604568'), text('SCRIPT_NPC_250_677235AF') }, { prev = true })
                if button3 == DIALOG_RESULT.QUIT then
                    return
                end
                if button3 == DIALOG_RESULT.PREV then
                    goto NPC_53_0004
                end

                if selected3 == 1 then
                    ::NPC_53_0006::
                    button = me:dialog(npc, text('SCRIPT_NPC_53_695738F0'), { prev = false, next = true })
                    if button == DIALOG_RESULT.QUIT then
                        return
                    end

                    local code = me:exchange({ ['money'] = TICKET_PRICE },
                        { ['item'] = { ['노란비서'] = 1, ['부여-일본쾌속승선권'] = 1 } }
                    )
                    if code == enum.exchange_result.LACK_COST then
                        me:dialog(npc, text('SCRIPT_NPC_53_A89C446A'), { prev = false, next = false })
                        return
                    end
                    if code == enum.exchange_result.LACK_CAPACITY then
                        me:dialog(npc, text('SCRIPT_NPC_117_5A605341'), { prev = false, next = false })
                        return
                    end
                    me:dialog(npc, text('SCRIPT_NPC_53_8BCAC1FE'), { prev = false, next = false })
                    return
                elseif selected3 == 2 then
                    me:dialog(npc, text('SCRIPT_NPC_53_8F9C935A'), { prev = false, next = false })
                    return
                end
            end
        elseif selected == 2 then
            me:dialog(npc, text('SCRIPT_NPC_53_CEE54E3C'), { prev = false, next = false })
            return
        end
    end
}
