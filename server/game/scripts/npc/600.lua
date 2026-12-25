-- npc: 북극상인
local enum = require('lib.enum')
local VOUCHER_BASE_PRICE = 500000
local VOUCHER_PRICE_PER_WEEK = 10000
local REF_TIMESTAMP = 1510704000
local SEC_PER_WEEK = 604800

local function voucher_price()
    local now_ts = now()
    if not now_ts or now_ts <= 0 then
        return VOUCHER_BASE_PRICE
    end
    local weeks = math.floor((now_ts - REF_TIMESTAMP) / SEC_PER_WEEK)
    if weeks < 0 then
        weeks = 0
    end
    return VOUCHER_BASE_PRICE + (weeks * VOUCHER_PRICE_PER_WEEK)
end

return {
    on_click = function(me, npc)
        ::MENU::
        local badge_exchange_slip_name = id2item(14019):name()
        local sel, btn = me:list(npc, text('SCRIPT_NPC_600_33205901'), {
            text('SCRIPT_NPC_600_4FAF2474', badge_exchange_slip_name),
            text('SCRIPT_NPC_600_3722C21C'),
            text('SCRIPT_NPC_600_62B66407')
        }, { prev = false })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        if sel == nil then
            return
        end

        if sel == 1 then
            local price = voucher_price()
            local d = me:dialog(npc,
                text('SCRIPT_NPC_600_5A352E92', price, badge_exchange_slip_name, badge_exchange_slip_name),
                { prev = false, next = true })
            if d == DIALOG_RESULT.QUIT then
                return
            end
            local sel2, btn2 = me:list(npc, text('SCRIPT_NPC_600_548887FB'), {
                text('SCRIPT_NPC_600_EA54C3D4'),
                text('SCRIPT_NPC_600_4784B351')
            }, { prev = false })
            if btn2 == DIALOG_RESULT.QUIT then
                return
            end
            if sel2 == 2 then
                me:dialog(npc, text('SCRIPT_NPC_600_6475819B'), { prev = false, next = false })
                return
            end
            if sel2 ~= 1 then
                goto MENU
            end
            local code = me:exchange({ ['money'] = price },
                { ['item'] = { ["비패교환증"] = 1 } }
            )
            if code == enum.exchange_result.LACK_COST then
                me:dialog(npc, text('SCRIPT_NPC_600_E1ECD9EC', price),
                    { prev = false, next = false })
                return
            end
            if code == enum.exchange_result.LACK_CAPACITY then
                me:dialog(npc, text('SCRIPT_NPC_600_9EA56727', badge_exchange_slip_name), { prev = false, next = false })
                return
            end
            goto MENU
        end

        if sel == 2 then
            local d = me:dialog(npc, text('SCRIPT_NPC_600_C8302BBC', badge_exchange_slip_name),
                { prev = false, next = true })
            if d == DIALOG_RESULT.QUIT then
                return
            end
            d = me:dialog(npc, text('SCRIPT_NPC_600_45C8916E'), { prev = false, next = true })
            if d == DIALOG_RESULT.QUIT then
                return
            end
            local sel2, btn2 = me:list(npc, text('SCRIPT_NPC_600_A27B94D5'), {
                text('SCRIPT_NPC_600_06E642AA', id2item(20210):name()),
                text('SCRIPT_NPC_600_06E642AA', id2item(20098):name()),
                text('SCRIPT_NPC_600_06E642AA', id2item(20204):name()),
                text('SCRIPT_NPC_600_06E642AA', id2item(20125):name()),
                text('SCRIPT_NPC_600_06E642AA', id2item(20167):name())
            }, { prev = true })
            if btn2 == DIALOG_RESULT.QUIT then
                return
            end
            if btn2 == DIALOG_RESULT.PREV then
                goto MENU
            end
            if sel2 == nil or sel2 < 1 or sel2 > 5 then
                goto MENU
            end
            local names = { "파랑문파비패", "노랑문파비패", "초록문파비패", "보라문파비패", "연두문파비패" }
            local name = names[sel2]
            local code = me:exchange({ ['item'] = { ["비패교환증"] = 1 } },
                { ['item'] = { [name] = 1 } }
            )
            if code == enum.exchange_result.LACK_COST then
                me:dialog(npc, text('SCRIPT_NPC_600_AF9F43E4', badge_exchange_slip_name), { prev = false, next = false })
                return
            end
            if code == enum.exchange_result.LACK_CAPACITY then
                me:dialog(npc, text('SCRIPT_NPC_600_18EA3304'), { prev = false, next = false })
                return
            end
            goto MENU
        end

        local btn = me:dialog(npc, text('SCRIPT_NPC_600_4CB88E82'), { prev = false, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        goto MENU
    end
}
