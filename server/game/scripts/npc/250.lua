-- npc: 시계장인
local enum = require('lib.enum')

local CLOCK_PRICE = 10000
local CLOCK_ITEM_NAME = '장인의회중시계'
local BATTERY_PRICE = 5000
local BATTERY_ITEM_NAME = '건전지'

local function run_clock_purchase(me, npc)
    ::NPC_250_0002::
    local btn = me:dialog(npc, text('SCRIPT_NPC_250_DCF62098'), { prev = false, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return
    end
    ::NPC_250_0003::
    btn = me:dialog(npc, text('SCRIPT_NPC_250_97876416'), { prev = true, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return
    end
    if btn == DIALOG_RESULT.PREV then
        goto NPC_250_0002
    end
    local confirm = me:list(npc, text('SCRIPT_NPC_250_BDD98738'), { text('SCRIPT_NPC_250_8EB7ACFB'), text('SCRIPT_NPC_250_677235AF') }, { prev = false })
    if confirm == nil or confirm ~= 1 then
        return
    end
    local code = me:exchange({ ['money'] = CLOCK_PRICE },
        { ['item'] = { [CLOCK_ITEM_NAME] = 1 } }
    )
    if code == enum.exchange_result.LACK_COST then
        me:dialog(npc, text('SCRIPT_NPC_250_83FB0595'), { prev = false, next = false })
        return
    end
    if code == enum.exchange_result.LACK_CAPACITY then
        me:dialog(npc, text('SCRIPT_NPC_250_7E7C3E75'), { prev = false, next = false })
        return
    end
    me:dialog(npc, text('SCRIPT_NPC_250_11CC9F7D'), { prev = false, next = false })
end

local function run_battery_purchase(me, npc)
    local stock = property("clock_time_item")
    if stock == nil then
        stock = 0
    end

    local btn = me:dialog(npc, text('SCRIPT_NPC_250_F4C9C5AA', id2item(10273):name()), { prev = false, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return
    end

    local msg = text('SCRIPT_NPC_250_A375D287', BATTERY_PRICE, stock, id2item(10273):name(), id2item(10273):name())
    local choice = me:list(npc, msg, { text('SCRIPT_NPC_250_00C24FC7', id2item(10273):name()), text('SCRIPT_NPC_250_100D85CC') }, { prev = false })
    if choice == nil or choice ~= 1 then
        return
    end

    if stock == 0 then
        me:dialog(npc, text('SCRIPT_NPC_250_3B7B5428'), { prev = false, next = false })
        return
    end
    local code = me:exchange({ ['money'] = BATTERY_PRICE },
        { ['item'] = { [BATTERY_ITEM_NAME] = 1 } }
    )
    if code == enum.exchange_result.LACK_COST then
        me:dialog(npc, text('SCRIPT_NPC_250_D524EF80', id2item(10273):name()), { prev = false, next = false })
        return
    end
    if code == enum.exchange_result.LACK_CAPACITY then
        me:dialog(npc, text('SCRIPT_NPC_250_C829F920', id2item(10273):name()), { prev = false, next = false })
        return
    end
    property("clock_time_item", stock - 1)
    me:dialog(npc, text('SCRIPT_NPC_250_BAE632D0'), { prev = false, next = false })
end

return {
    on_click = function(me, npc)
        ::NPC_250_0001::
        local sel = me:list(npc, text('SCRIPT_NPC_250_A16593AE'), { text('SCRIPT_NPC_250_449B1D8E'), text('SCRIPT_NPC_250_1C5B4350', id2item(10273):name()) }, { prev = false })
        if sel == nil then
            return
        end

        if sel == 1 then
            run_clock_purchase(me, npc)
        elseif sel == 2 then
            run_battery_purchase(me, npc)
        end
    end
}
