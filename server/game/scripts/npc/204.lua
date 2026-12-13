-- npc: 부여-일본섬선원
local ferry_boat = require('lib.ferry_boat')
local server = require('lib.server')

local function run_schedule_dialog_buyeo_japan(me, npc)
    ::NPC_204_0010::
    local btn = me:dialog(npc, text('SCRIPT_NPC_204_1982502E'), { prev = false, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return
    end
    ::NPC_204_0011::
    btn = me:dialog(npc, text('SCRIPT_NPC_204_04E22BC3'), { prev = true, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return
    end
    if btn == DIALOG_RESULT.PREV then
        goto NPC_204_0010
    end
    ::NPC_204_0012::
    btn = me:dialog(npc, text('SCRIPT_NPC_204_7CA1C0C7'), { prev = true, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return
    end
    if btn == DIALOG_RESULT.PREV then
        goto NPC_204_0011
    end
    ::NPC_204_0013::
    btn = me:dialog(npc, text('SCRIPT_NPC_194_E57A6B5A'), { prev = false, next = false })
    if btn == DIALOG_RESULT.PREV then
        goto NPC_204_0012
    end
end

return {
    on_click = function(me, npc)
        local sel, btn = me:list(npc, text('SCRIPT_NPC_194_FF3AFDB8'), {
            text('SCRIPT_NPC_194_72E81D07'),
            text('SCRIPT_NPC_194_D992707C')
        })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        if sel == 1 then
            run_schedule_dialog_buyeo_japan(me, npc)
            return
        end
        if sel ~= 2 then
            return
        end

        if ferry_boat.docked() == false then
            me:dialog(npc, text('SCRIPT_NPC_194_10DCBAEB'), { prev = false, next = false })
            return
        end

        ::NPC_204_0001::
        btn = me:dialog(npc, text('SCRIPT_NPC_194_1941B835'), { prev = false, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        ::NPC_204_0002::
        local board_sel, list_btn = me:list(npc, text('SCRIPT_NPC_194_E17E7FCA'), {
            text('SCRIPT_NPC_194_F2FB6597'),
            text('SCRIPT_NPC_194_E830F5D4')
        }, { prev = true })
        if list_btn == DIALOG_RESULT.QUIT then
            return
        end
        if list_btn == DIALOG_RESULT.PREV then
            goto NPC_204_0001
        end
        if board_sel == 2 then
            me:dialog(npc, text('SCRIPT_NPC_194_7971A48A'), { prev = false, next = false })
            return
        end
        if board_sel ~= 1 then
            return
        end

        if me:level() < 21 then
            me:dialog(npc, text('SCRIPT_NPC_194_50490645'), { prev = false, next = false })
            return
        end
        if not me:has_items('부여-일본쾌속승선권', 1) then
            me:dialog(npc, text('SCRIPT_NPC_194_C1087BCC', id2item(20136):name()), { prev = false, next = false })
            return
        end
        local map = id2map(6490)
        if map == nil then
            return
        end

        if me:dialog(npc, text('SCRIPT_NPC_194_F104C5ED'), { prev = false, next = true }) == DIALOG_RESULT.QUIT then
            return
        end
        if me:dialog(npc, text('SCRIPT_NPC_204_83A4C42B'), { prev = false, next = true }) == DIALOG_RESULT.QUIT then
            return
        end

        if ferry_boat.docked() == false then
            me:dialog(npc, text('SCRIPT_NPC_194_2F3606D0'), { prev = false, next = false })
            return
        end
        me:map(map, { math.random(2, 15), 7 },
            server.item_cost('scripts/npc/204.lua', '부여-일본쾌속승선권', 1, ITEM_DELETE_TYPE.GIVE))
    end,

    on_before_warp = function(me, name, count, delete_type)
        return server.pay_item(me, name, count, delete_type)
    end,
}
