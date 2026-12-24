-- item: 낙랑의두루마리8

local server = require('lib.server')

local CLASS_MAP_BY_NATION = {
    [NATION.GOGURYEO] = { 33, 37, 35, 39 },
    [NATION.BUYEO] = { 12, 19, 13, 18 },
}

local CLASS_NAMES = { text('PROMOTION_NAME_WARRIOR_0'), text('PROMOTION_NAME_MAGE_0'), text('PROMOTION_NAME_ROGUE_0'), text('PROMOTION_NAME_POET_0') }

local CLASS_MASTERS = { id2npc(22):name(), id2npc(24):name(), id2npc(20):name(), id2npc(26):name() }

local WARP_X_MIN, WARP_X_MAX = 3, 8

local WARP_Y_MIN, WARP_Y_MAX = 5, 8

return {
    on_activated = function(me, item)
        local btn
        local model = item:model()

        ::ON_ACTIVATED_8_0000::
        btn = me:dialog(model,
            text('SCRIPT_ITEM_8_0590DF99'),
            { prev = false, next = true, wide = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        ::ON_ACTIVATED_8_0001::
        btn = me:dialog(model, text('SCRIPT_ITEM_8_80EFDF56'), { prev = true, next = true, wide = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        if btn == DIALOG_RESULT.PREV then
            goto ON_ACTIVATED_8_0000
        end
        ::ON_ACTIVATED_8_0002::
        btn = me:dialog(model,
            text('SCRIPT_ITEM_8_23CF1AAB'),
            { prev = true, next = true, wide = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        if btn == DIALOG_RESULT.PREV then
            goto ON_ACTIVATED_8_0001
        end
        ::ON_ACTIVATED_8_0003::
        btn = me:dialog(model,
            text('SCRIPT_ITEM_8_303A3A5A'),
            { prev = true, next = true, wide = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        if btn == DIALOG_RESULT.PREV then
            goto ON_ACTIVATED_8_0002
        end
        ::ON_ACTIVATED_8_0004::
        btn = me:dialog(model,
            text('SCRIPT_ITEM_8_5E00BE76', id2spell(2015):name()),
            { prev = true, next = true, wide = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        if btn == DIALOG_RESULT.PREV then
            goto ON_ACTIVATED_8_0003
        end
        btn = me:dialog(model,
            text('SCRIPT_ITEM_8_0AFFBF10'),
            { prev = true, next = true, wide = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        if btn == DIALOG_RESULT.PREV then
            goto ON_ACTIVATED_8_0004
        end

        local sel, list_btn = me:list(model,
            text('SCRIPT_ITEM_8_56E25ACC'),
            { text('PROMOTION_NAME_WARRIOR_0'), text('PROMOTION_NAME_MAGE_0'), text('PROMOTION_NAME_ROGUE_0'), text('PROMOTION_NAME_POET_0'), text('SCRIPT_ITEM_8_D02106B2') },
            { prev = false, wide = true })
        if list_btn == DIALOG_RESULT.QUIT then
            return
        end
        if sel == 5 then
            me:dialog(model, text('SCRIPT_ITEM_8_24ECB9B2'), { prev = false, next = true, wide = true })
            return
        end
        if sel == nil or sel < 1 or sel > 4 then
            return
        end

        local class_idx = sel
        local classname = CLASS_NAMES[class_idx]
        local classmaster = CLASS_MASTERS[class_idx]

        ::ON_ACTIVATED_8_0005::
        btn = me:dialog(model,
            text('SCRIPT_ITEM_8_DA80F0AE', classname, classname, classmaster, classname),
            { prev = false, next = true, wide = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        btn = me:dialog(model, text('SCRIPT_ITEM_8_DB225C44', classmaster),
            { prev = true, next = true, wide = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        if btn == DIALOG_RESULT.PREV then
            goto ON_ACTIVATED_8_0005
        end

        local nation = me:nation()
        local map_ids = CLASS_MAP_BY_NATION[nation]
        if not map_ids then
            map_ids = CLASS_MAP_BY_NATION[NATION.BUYEO]
        end
        local map = id2map(map_ids[class_idx])
        if map == nil then
            me:dialog(model, text('MESSAGE_ASSET_INVALID_MAP_NAME'), { prev = false, next = false, wide = true })
            return
        end

        local x, y
        repeat
            x = math.random(WARP_X_MIN, WARP_X_MAX)
            y = math.random(WARP_Y_MIN, WARP_Y_MAX)
        until not (x == 6 and y == 6)
        me:map(map, { x, y }, server.item_cost('scripts/item/8.lua', item:model():name()))
    end,

    on_before_warp = function(me, name)
        return server.pay_item(me, name)
    end,

    -- on_concast = function(me, item)
    -- end,

    -- on_init = function(model)
    -- end
}
