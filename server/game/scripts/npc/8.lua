-- npc: 연실네
local hired_merchant = require('lib.hired_merchant')
local npc = require('lib.npc')

-- Only the inn of Baekdu village sells the contract.
local BAEKDU_INN = 46001

return {
    on_click = function(me, npc_obj)
        local menu = {
            { '물건 사기', function(me, ch)
                return npc.show_sell_menu(me, ch)
            end },
            { '물건 팔기', function(me, ch)
                return npc.show_buy_menu(me, ch)
            end },
            { '금전 맡기기', function(me, ch)
                return npc.show_hold_money_menu(me, ch)
            end },
            { '물건 맡기기', function(me, ch)
                return npc.show_hold_item_menu(me, ch)
            end },
            { '금전 찾기', function(me, ch)
                return npc.show_return_money_menu(me, ch)
            end },
            { '물건 찾기', function(me, ch)
                return npc.show_return_item_menu(me, ch)
            end },
        }

        if me:map():model():id() == BAEKDU_INN then
            table.insert(menu, { '고용상인계약서 사기', hired_merchant.sell_contract })
        end

        npc.shop(me, npc_obj, { menu = menu })
    end
}
