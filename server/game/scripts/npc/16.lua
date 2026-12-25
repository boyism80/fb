-- npc: 떼보
local npc = require('lib.npc')
local enum = require('lib.enum')

local SELL_CATEGORIES = {
    { text('SCRIPT_NPC_16_7C80A08A'), 11 },
    { text('SCRIPT_NPC_16_24D2E375'), 12 },
    { text('SCRIPT_NPC_16_8077F84A'), 13 },
    { text('SCRIPT_NPC_16_758CBA3E'), 14 },
    { text('SCRIPT_NPC_16_4FF73DAD'), 15 },
    { text('SCRIPT_NPC_16_A4DDE459'), 16 },
    { text('SCRIPT_NPC_16_A443792F'), 17 },
    { text('SCRIPT_NPC_16_98008D49'), 18 },
}

local AMBER_STAR = {
    { base = '황호박', label = text('SCRIPT_NPC_16_5D6C268E', id2item(10103):name()) },
    { base = '적호박', label = text('SCRIPT_NPC_16_5D6C268E', id2item(10100):name()) },
    { base = '녹호박', label = text('SCRIPT_NPC_16_5D6C268E', id2item(10093):name()) },
    { base = '청호박', label = text('SCRIPT_NPC_16_5D6C268E', id2item(10101):name()) },
    { base = '회호박', label = text('SCRIPT_NPC_16_5D6C268E', id2item(10104):name()) },
    { base = '갈호박', label = text('SCRIPT_NPC_16_5D6C268E', id2item(10094):name()) },
    { base = '자호박', label = text('SCRIPT_NPC_16_5D6C268E', id2item(10095):name()) },
}

local function craft_amber_star(me, ch)
    local options = {}
    for i = 1, #AMBER_STAR do
        options[i] = AMBER_STAR[i].label
    end
    local sel, btn = me:list(ch, text('SCRIPT_NPC_16_6A0CA485'), options, { prev = true })
    if btn == DIALOG_RESULT.QUIT then
        return DIALOG_RESULT.QUIT
    end
    if btn == DIALOG_RESULT.PREV then
        return DIALOG_RESULT.NEXT
    end
    if sel == nil or sel < 1 or sel > 7 then
        return DIALOG_RESULT.QUIT
    end

    local p = AMBER_STAR[sel]
    local gem = p.base .. '보석'
    local star = p.base .. '별'
    local code = me:exchange({ ['item'] = { [gem] = 5 } },
        { ['item'] = { [star] = 1 } }
    )
    if code == enum.exchange_result.LACK_COST then
        return me:dialog(ch, text('SCRIPT_NPC_16_1E1D578B', name2item(gem):name()), { prev = false, next = false })
    end
    if code == enum.exchange_result.LACK_CAPACITY then
        return me:dialog(ch, text('SCRIPT_NPC_110_F790317A', name2item(star):name()), { prev = false, next = false })
    end
    return me:dialog(ch, text('SCRIPT_NPC_16_539F9598', name2item(star):name()), { prev = false, next = false })
end

return {
    on_click = function(me, npc_obj)
        npc.shop(me, npc_obj, {
            greeting = text('SCRIPT_NPC_16_4F604C01'),
            menu = {
                { npc.label_buy(), function(me, ch)
                    return npc.show_sell_menu(me, ch, SELL_CATEGORIES)
                end },
                { npc.label_sell(), function(me, ch)
                    return npc.show_buy_menu(me, ch)
                end },
                { text('SCRIPT_NPC_16_54782BF3'), function(me, ch)
                    return craft_amber_star(me, ch)
                end },
            },
        })
    end
}
