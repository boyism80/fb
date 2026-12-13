-- npc: 무두

local quest = require('lib.quest')
local enum = require('lib.enum')

return {
    on_click = function(me, npc)
        ::NPC_158_0001::
        local index, button = me:pursuit(npc, text('SCRIPT_NPC_158_4F604C01'), { text('SCRIPT_NPC_158_A8E51F16'), text('SCRIPT_NPC_158_924540E1'), text('SCRIPT_NPC_158_A82A4FF9') })
        if button == DIALOG_RESULT.QUIT then
            return
        end

        if index == 1 then
            local q = me:quest(quest.QUEST_SHARK_WEAPON)
            if q == nil then
                if me:dialog(npc, text('SCRIPT_NPC_157_5975E405'), { prev = false, next = true }) == DIALOG_RESULT.QUIT then
                    return
                end
                goto NPC_158_0001
            end
            local step = q:step()
            if step < 3 then
                if me:dialog(npc, text('SCRIPT_NPC_157_5975E405'), { prev = false, next = true }) == DIALOG_RESULT.QUIT then
                    return
                end
                goto NPC_158_0001
            end
            if step == 3 then
                ::NPC_158_0002::
                local btn = me:dialog(npc, text('SCRIPT_NPC_158_2BAFD1B0', id2mob(1092):name()), { prev = false, next = true })
                if btn == DIALOG_RESULT.QUIT then
                    return
                end
                ::NPC_158_0003::
                btn = me:dialog(npc, text('SCRIPT_NPC_158_0F14E019'), { prev = true, next = true })
                if btn == DIALOG_RESULT.QUIT then
                    return
                end
                if btn == DIALOG_RESULT.PREV then
                    goto NPC_158_0002
                end
                btn = me:dialog(npc, text('SCRIPT_NPC_158_D1A4DAA4'), { prev = false, next = true })
                if btn == DIALOG_RESULT.QUIT then
                    return
                end
                if q then
                    q:step(4)
                end
                me:push_achievement(24, text('SCRIPT_NPC_158_03CF102A'), 7, 11)
                goto NPC_158_0001
            end
            if step >= 4 and step <= 9 then
                if me:dialog(npc, text('SCRIPT_NPC_158_AE8F3930'), { prev = false, next = true }) == DIALOG_RESULT.QUIT then
                    return
                end
                goto NPC_158_0001
            end
            if step == 10 then
                local required_jungki = { ['용궁의정기1'] = 1, ['용궁의정기2'] = 1, ['용궁의정기3'] = 1, ['용궁의정기4'] = 1, ['용궁의정기5'] = 1 }
                ::NPC_158_0004::
                local btn = me:dialog(npc, text('SCRIPT_NPC_158_7ACA4AD1'), { prev = false, next = true })
                if btn == DIALOG_RESULT.QUIT then
                    return
                end
                ::NPC_158_0005::
                btn = me:dialog(npc, text('SCRIPT_NPC_158_E0B43C37'), { prev = true, next = true })
                if btn == DIALOG_RESULT.QUIT then
                    return
                end
                if btn == DIALOG_RESULT.PREV then
                    goto NPC_158_0004
                end
                local ex_code = me:exchange({ ['item'] = required_jungki },
                    { ['item'] = { ['무기제조법'] = 1 } }
                )
                if ex_code == enum.exchange_result.LACK_COST then
                    if me:dialog(npc, text('SCRIPT_NPC_158_AE8F3930'), { prev = false, next = true }) == DIALOG_RESULT.QUIT then
                        return
                    end
                    goto NPC_158_0001
                end
                if ex_code == enum.exchange_result.LACK_CAPACITY then
                    if me:dialog(npc, text('SCRIPT_NPC_158_8332087A', id2item(10227):name()), { prev = false, next = true }) == DIALOG_RESULT.QUIT then
                        return
                    end
                    goto NPC_158_0001
                end
                if q then
                    q:step(11)
                end
                me:push_achievement(24, text('SCRIPT_NPC_158_D621A798', id2item(10227):name()), 7, 11)
                if me:dialog(npc, text('SCRIPT_NPC_158_331E24F2', id2mob(1092):name()), { prev = false, next = true }) == DIALOG_RESULT.QUIT then
                    return
                end
                goto NPC_158_0001
            end
            if step >= 11 then
                if me:dialog(npc, '......', { prev = false, next = true }) == DIALOG_RESULT.QUIT then
                    return
                end
            end
            goto NPC_158_0001
        end

        if index == 2 then
            local price = 1000
            index = me:list(npc, text('SCRIPT_NPC_157_FD82B07F', price, price),
                { text('MESSAGE_YES'), text('MESSAGE_NO') })
            if index == nil then
                return
            end

            if index ~= 1 then
                return
            end

            index = me:list(npc, text('SCRIPT_NPC_157_85467DED'),
                { text('SCRIPT_NPC_157_638A10F8'), text('SCRIPT_NPC_157_7A5A7435'), text('SCRIPT_NPC_157_48938C9D'), text('SCRIPT_NPC_157_1A303ABC') })
            if index == nil then
                return
            end

            if me:consume({ money = price }) ~= true then
                me:dialog(npc, text('MESSAGE_NOT_ENOUGH_MONEY'))
                return
            end

            if index == 1 then
                me:armor_color(10);
            elseif index == 2 then
                me:armor_color(31);
            elseif index == 3 then
                me:armor_color(17);
            elseif index == 4 then
                me:armor_color(11);
            else
            end

            ::NPC_158_0010::
            if me:dialog(npc, text('SCRIPT_NPC_157_0395B76D', price), { prev = false, next = true }) == DIALOG_RESULT.QUIT then
                return
            end

            button = me:dialog(npc, text('SCRIPT_NPC_157_3AAD7C71'), { prev = true, next = true })
            if button == DIALOG_RESULT.QUIT then
                return
            end

            if button == DIALOG_RESULT.PREV then
                goto NPC_158_0010
            end

            goto NPC_158_0001

        elseif index == 3 then
            index = me:list(npc, text('SCRIPT_NPC_157_BFB8B15E'), { text('MESSAGE_YES'), text('MESSAGE_NO') })
            if index == nil then
                return
            end

            if index ~= 1 then
                return
            end

            me:armor_color(nil)
            button = me:dialog(npc, text('SCRIPT_NPC_157_3F220726'), { prev = false, next = true })
            if button == DIALOG_RESULT.QUIT then
                return
            end

            goto NPC_158_0001
        else
        end
    end
}
