-- npc: 경품상
local enum = require('lib.enum')
local function run_wedding_dress_sale(me, npc)
    local btn = me:dialog(npc, text('SCRIPT_NPC_490_54014353', id2item(638):name()), { prev = false, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return
    end
    local sel, list_btn = me:list(npc, text('SCRIPT_NPC_490_6BE4AC36', id2item(638):name()), {
        text('SCRIPT_NPC_490_2C8E8EDE', id2item(652):name()),
        text('SCRIPT_NPC_490_2C8E8EDE', id2item(650):name()),
        text('SCRIPT_NPC_490_204DAC10', id2item(656):name()),
        text('SCRIPT_NPC_490_2C8E8EDE', id2item(660):name()),
        text('SCRIPT_NPC_490_2C8E8EDE', id2item(663):name())
    }, { prev = false })
    if list_btn == DIALOG_RESULT.QUIT then
        return
    end
    if sel == 1 then
        btn = me:dialog(npc, text('SCRIPT_NPC_490_BD2AFC25', id2item(652):name()), { prev = false, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        local buy_sel, buy_btn = me:list(npc, text('SCRIPT_NPC_490_6099046D'), { text('SCRIPT_NPC_490_FD0901ED'), text('SCRIPT_NPC_490_4BB033A5') }, { prev = false })
        if buy_btn == DIALOG_RESULT.QUIT then
            return
        end
        if buy_sel == 1 then
            local code = me:exchange({ ['money'] = 2000000 }, { ['item'] = { ["웨딩드레스14"] = 1 } })
            if code == enum.exchange_result.LACK_COST then
                me:dialog(npc, text('SCRIPT_NPC_490_3714778D'), { prev = false, next = false })
                return
            end
            if code == enum.exchange_result.LACK_CAPACITY then
                me:dialog(npc, text('SCRIPT_NPC_490_10D494CC'), { prev = false, next = false })
                return
            end
            local btn = me:dialog(npc, text('SCRIPT_NPC_490_E6055426', id2item(652):name()), { prev = false, next = false })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
        else
            me:dialog(npc, text('SCRIPT_NPC_490_89B70BD9'), { prev = false, next = false })
        end
        return
    end
    if sel == 2 then
        btn = me:dialog(npc, text('SCRIPT_NPC_490_8BDF6E17', id2item(650):name()), { prev = false, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        local buy_sel, buy_btn = me:list(npc, text('SCRIPT_NPC_490_6099046D'), { text('SCRIPT_NPC_490_FD0901ED'), text('SCRIPT_NPC_490_4BB033A5') }, { prev = false })
        if buy_btn == DIALOG_RESULT.QUIT then
            return
        end
        if buy_sel == 1 then
            local code = me:exchange({ ['money'] = 50000000 }, { ['item'] = { ["웨딩드레스12"] = 1 } })
            if code == enum.exchange_result.LACK_COST then
                me:dialog(npc, text('SCRIPT_NPC_490_3714778D'), { prev = false, next = false })
                return
            end
            if code == enum.exchange_result.LACK_CAPACITY then
                me:dialog(npc, text('SCRIPT_NPC_490_10D494CC'), { prev = false, next = false })
                return
            end
            local btn = me:dialog(npc, text('SCRIPT_NPC_490_E6055426', id2item(650):name()), { prev = false, next = false })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
        else
            me:dialog(npc, text('SCRIPT_NPC_490_89B70BD9'), { prev = false, next = false })
        end
        return
    end
    if sel == 3 then
        btn = me:dialog(npc, text('SCRIPT_NPC_490_BF33C53E', id2item(656):name()), { prev = false, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        local buy_sel, buy_btn = me:list(npc, text('SCRIPT_NPC_490_6099046D'), { text('SCRIPT_NPC_490_FD0901ED'), text('SCRIPT_NPC_490_4BB033A5') }, { prev = false })
        if buy_btn == DIALOG_RESULT.QUIT then
            return
        end
        if buy_sel == 1 then
            local code = me:exchange({ ['money'] = 100000000 }, { ['item'] = { ["웨딩드레스18"] = 1 } })
            if code == enum.exchange_result.LACK_COST then
                me:dialog(npc, text('SCRIPT_NPC_490_3714778D'), { prev = false, next = false })
                return
            end
            if code == enum.exchange_result.LACK_CAPACITY then
                me:dialog(npc, text('SCRIPT_NPC_490_10D494CC'), { prev = false, next = false })
                return
            end
            local btn = me:dialog(npc, text('SCRIPT_NPC_490_E6055426', id2item(656):name()), { prev = false, next = false })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
        else
            me:dialog(npc, text('SCRIPT_NPC_490_89B70BD9'), { prev = false, next = false })
        end
        return
    end
    if sel == 4 then
        btn = me:dialog(npc, text('SCRIPT_NPC_490_003B832D', id2item(650):name(), id2item(656):name(), id2item(660):name()), { prev = false, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        local ex_sel, ex_btn = me:list(npc, text('SCRIPT_NPC_490_6AE4BEB4'), { text('SCRIPT_NPC_490_24F666EE'), text('SCRIPT_NPC_490_4BB033A5') }, { prev = false })
        if ex_btn == DIALOG_RESULT.QUIT then
            return
        end
        if ex_sel == 1 then
            local code = me:exchange({ ['item'] = { ["웨딩드레스12"] = 1, ["웨딩드레스18"] = 1 } },
                { ['item'] = { ["웨딩드레스22"] = 1 } }
            )
            if code == enum.exchange_result.LACK_COST then
                me:dialog(npc, text('SCRIPT_NPC_490_820FC78F', id2item(638):name()), { prev = false, next = false })
                return
            end
            if code == enum.exchange_result.LACK_CAPACITY then
                me:dialog(npc, text('SCRIPT_NPC_490_CC85348D', id2item(660):name()), { prev = false, next = false })
                return
            end
            local btn = me:dialog(npc, text('SCRIPT_NPC_490_E6055426', id2item(660):name()), { prev = false, next = false })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
        else
            me:dialog(npc, text('SCRIPT_NPC_490_89B70BD9'), { prev = false, next = false })
        end
        return
    end
    if sel == 5 then
        btn = me:dialog(npc, text('SCRIPT_NPC_490_C874A198', id2item(656):name(), id2item(660):name(), id2item(663):name()), { prev = false, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        local ex_sel, ex_btn = me:list(npc, text('SCRIPT_NPC_490_6AE4BEB4'), { text('SCRIPT_NPC_490_24F666EE'), text('SCRIPT_NPC_490_4BB033A5') }, { prev = false })
        if ex_btn == DIALOG_RESULT.QUIT then
            return
        end
        if ex_sel == 1 then
            local code = me:exchange({ ['item'] = { ["웨딩드레스18"] = 1, ["웨딩드레스22"] = 1 } },
                { ['item'] = { ["웨딩드레스25"] = 1 } }
            )
            if code == enum.exchange_result.LACK_COST then
                me:dialog(npc, text('SCRIPT_NPC_490_820FC78F', id2item(638):name()), { prev = false, next = false })
                return
            end
            if code == enum.exchange_result.LACK_CAPACITY then
                me:dialog(npc, text('SCRIPT_NPC_490_CC85348D', id2item(663):name()), { prev = false, next = false })
                return
            end
            local btn = me:dialog(npc, text('SCRIPT_NPC_490_E6055426', id2item(663):name()), { prev = false, next = false })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
        else
            me:dialog(npc, text('SCRIPT_NPC_490_89B70BD9'), { prev = false, next = false })
        end
        return
    end
end

local function run_garimbin_wing_exchange(me, npc)
    ::NPC_490_0001::
    local btn = me:dialog(npc, text('SCRIPT_NPC_490_AC28834C', id2item(663):name(), id2item(10540):name(), id2item(2915):name()), { prev = false, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return
    end
    local sel, list_btn = me:list(npc, text('SCRIPT_NPC_490_6AE4BEB4'), { text('SCRIPT_NPC_490_24F666EE'), text('SCRIPT_NPC_490_4BB033A5') }, { prev = true })
    if list_btn == DIALOG_RESULT.PREV then
        goto NPC_490_0001
    end
    if list_btn == DIALOG_RESULT.QUIT then
        return
    end
    if sel == 1 then
        local code = me:exchange({ ['item'] = { ["웨딩드레스25"] = 1, ["천사의깃털"] = 10 } },
            { ['item'] = { ["가릉빈가의날개옷"] = 1 } }
        )
        if code == enum.exchange_result.LACK_COST then
            if not me:has_items("웨딩드레스25", 1) then
                me:dialog(npc, text('SCRIPT_NPC_490_820FC78F', id2item(638):name()), { prev = false, next = false })
            else
                me:dialog(npc, text('SCRIPT_NPC_490_E669485A', id2item(10540):name()), { prev = false, next = false })
            end
            return
        end
        if code == enum.exchange_result.LACK_CAPACITY then
            me:dialog(npc, text('SCRIPT_NPC_490_B75D700B', id2item(2915):name()), { prev = false, next = false })
            return
        end
        local btn = me:dialog(npc, text('SCRIPT_NPC_490_E6055426', id2item(2915):name()), { prev = false, next = false })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
    else
        me:dialog(npc, text('SCRIPT_NPC_490_89B70BD9'), { prev = false, next = false })
    end
end

return {
    on_click = function(me, npc)
        local sel, btn = me:pursuit(npc, text('SCRIPT_NPC_490_4F604C01'), {
            text('SCRIPT_NPC_490_78B38040'),
            text('SCRIPT_NPC_490_F0ADD801'),
        })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        if sel == 1 then
            run_wedding_dress_sale(me, npc)
            return
        end
        if sel == 2 then
            run_garimbin_wing_exchange(me, npc)
            return
        end
    end
}
