-- npc: 장안성대장간
local npc = require('lib.npc')
local enum = require('lib.enum')

local function sell_black_flag(me, npc_obj)
    ::NPC_218_0001::
    if me:dialog(npc_obj, text('SCRIPT_NPC_218_F8D901E6'), { prev = false, next = true }) == DIALOG_RESULT.QUIT then
        return
    end
    local button = me:dialog(npc_obj, text('SCRIPT_NPC_218_A5F3932D'), { prev = true, next = true })
    if button == DIALOG_RESULT.QUIT then
        return
    end
    if button == DIALOG_RESULT.PREV then
        goto NPC_218_0001
    end
    local selected, list_button = me:list(npc_obj, text('SCRIPT_NPC_218_2CAA50A6'), { text('SCRIPT_NPC_218_3D5FC912'), text('SCRIPT_NPC_218_EB1E9113') })
    if list_button == DIALOG_RESULT.QUIT then
        return
    end
    if selected ~= 1 then
        return
    end
    local black_flag_price = 5000
    local code = me:exchange({ money = black_flag_price }, { item = { ['검정깃발'] = 1 } })
    if code == enum.exchange_result.LACK_COST then
        me:dialog(npc_obj, text('MESSAGE_NOT_ENOUGH_MONEY'), { prev = false, next = true })
        return
    elseif code ~= enum.exchange_result.OK then
        me:dialog(npc_obj, text('SCRIPT_LIB_CASTLE_NPC_82119633'), { prev = false, next = true })
        return
    end
    me:dialog(npc_obj, text('SCRIPT_NPC_218_0253148B'), { prev = false, next = false })
end

return {
    on_click = function(me, npc_obj)
        npc.shop(me, npc_obj, {
            greeting = '안녕하세요. 어떻게 오셨나요?',
            menu = {
                { npc.label_buy(), function(me, ch)
                    return npc.show_sell_menu(me, ch)
                end },
                { npc.label_sell(), function(me, ch)
                    return npc.show_buy_menu(me, ch)
                end },
            },
        })
    end,

    on_black_flag = function(me, npc_obj)
        sell_black_flag(me, npc_obj)
        return true
    end
}
