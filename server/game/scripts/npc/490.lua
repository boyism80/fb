-- npc: 경품상
local enum = require('lib.enum')
local function run_wedding_dress_sale(me, npc)
    local btn = me:dialog(npc, text('SCRIPT_NPC_490_F819BC08'), { prev = false, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return
    end
    local sel, list_btn = me:list(npc, text('SCRIPT_NPC_490_36640207'), {
        text('SCRIPT_NPC_490_090E05A2'),
        text('SCRIPT_NPC_490_1E25ABC2'),
        text('SCRIPT_NPC_490_3209A1B8'),
        text('SCRIPT_NPC_490_9DE10DF7'),
        text('SCRIPT_NPC_490_8638FD3F')
    }, { prev = false })
    if list_btn == DIALOG_RESULT.QUIT then
        return
    end
    if sel == 1 then
        btn = me:dialog(npc, text('SCRIPT_NPC_490_A5F42523'), { prev = false, next = true })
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
            local btn = me:dialog(npc, text('SCRIPT_NPC_490_6D17EE17'), { prev = false, next = false })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
        else
            me:dialog(npc, text('SCRIPT_NPC_490_89B70BD9'), { prev = false, next = false })
        end
        return
    end
    if sel == 2 then
        btn = me:dialog(npc, text('SCRIPT_NPC_490_62F009AE'), { prev = false, next = true })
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
            local btn = me:dialog(npc, text('SCRIPT_NPC_490_F408CFC7'), { prev = false, next = false })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
        else
            me:dialog(npc, text('SCRIPT_NPC_490_89B70BD9'), { prev = false, next = false })
        end
        return
    end
    if sel == 3 then
        btn = me:dialog(npc, text('SCRIPT_NPC_490_565D603D'), { prev = false, next = true })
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
            local btn = me:dialog(npc, text('SCRIPT_NPC_490_00145698'), { prev = false, next = false })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
        else
            me:dialog(npc, text('SCRIPT_NPC_490_89B70BD9'), { prev = false, next = false })
        end
        return
    end
    if sel == 4 then
        btn = me:dialog(npc, text('SCRIPT_NPC_490_46FBC833'), { prev = false, next = true })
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
                me:dialog(npc, text('SCRIPT_NPC_490_87ECE61E'), { prev = false, next = false })
                return
            end
            if code == enum.exchange_result.LACK_CAPACITY then
                me:dialog(npc, text('SCRIPT_NPC_490_100C7519'), { prev = false, next = false })
                return
            end
            local btn = me:dialog(npc, text('SCRIPT_NPC_490_4C8BEDD2'), { prev = false, next = false })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
        else
            me:dialog(npc, text('SCRIPT_NPC_490_89B70BD9'), { prev = false, next = false })
        end
        return
    end
    if sel == 5 then
        btn = me:dialog(npc, text('SCRIPT_NPC_490_BC761C52'), { prev = false, next = true })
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
                me:dialog(npc, text('SCRIPT_NPC_490_87ECE61E'), { prev = false, next = false })
                return
            end
            if code == enum.exchange_result.LACK_CAPACITY then
                me:dialog(npc, text('SCRIPT_NPC_490_52BD9692'), { prev = false, next = false })
                return
            end
            local btn = me:dialog(npc, text('SCRIPT_NPC_490_955FD5B5'), { prev = false, next = false })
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
    local btn = me:dialog(npc, text('SCRIPT_NPC_490_06765B60'), { prev = false, next = true })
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
                me:dialog(npc, text('SCRIPT_NPC_490_87ECE61E'), { prev = false, next = false })
            else
                me:dialog(npc, text('SCRIPT_NPC_490_846372A1'), { prev = false, next = false })
            end
            return
        end
        if code == enum.exchange_result.LACK_CAPACITY then
            me:dialog(npc, text('SCRIPT_NPC_490_74D2EF21'), { prev = false, next = false })
            return
        end
        local btn = me:dialog(npc, text('SCRIPT_NPC_490_E7E4332E'), { prev = false, next = false })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
    else
        me:dialog(npc, text('SCRIPT_NPC_490_89B70BD9'), { prev = false, next = false })
    end
end

return {
    on_click = function(me, npc)
        local sel, btn = me:pursuit(npc, "안녕하세요. 어떻게 오셨나요?", {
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
