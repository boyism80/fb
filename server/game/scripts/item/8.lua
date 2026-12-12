-- item: 낙랑의두루마리8

local server = require('lib.server')

local CLASS_MAP_BY_NATION = {
    [NATION.GOGURYEO] = { 33, 37, 35, 39 },
    [NATION.BUYEO] = { 12, 19, 13, 18 },
}

local CLASS_NAMES = { '전사', '주술사', '도적', '도사' }

local CLASS_MASTERS = { '예백', '처연', '마서', '선후' }

local WARP_X_MIN, WARP_X_MAX = 3, 8

local WARP_Y_MIN, WARP_Y_MAX = 5, 8

return {
    on_activated = function(me, item)
        local btn
        local model = item:model()

        ::ON_ACTIVATED_8_0000::
        btn = me:dialog(model,
            '<임무>\n 직업가지기\n\n <내용>\n 레벨이 5가 되면 직업을 가져야만 경험치를\n얻으실 수 있습니다. 전사, 주술사, 도적, 도사\n중 마음에 드는 직업을 선택하세요!!!\n\n<보상>\n 새로운두루마리',
            { prev = false, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        ::ON_ACTIVATED_8_0001::
        btn = me:dialog(model, text('SCRIPT_ITEM_8_80EFDF56'), { prev = true, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        if btn == DIALOG_RESULT.PREV then
            goto ON_ACTIVATED_8_0000
        end
        ::ON_ACTIVATED_8_0002::
        btn = me:dialog(model,
            '<전사>\n 전사는 튼튼한 체력을 바탕으로 그룹 사냥 시\n선두에 서서 방패 역할을 하는 직업입니다.\n전사의 주무기는 칼과 힘이며 그것으로 다른\n직업의 캐릭터들을 보호합니다. 다른 직업에\n비해 사용키의 조작이 비교적 쉽다는 것도\n전사의 장점 중 하나이며, 전사의 단점이라면\n체력이 튼튼한 대신 마력이 약하다는\n것이랍니다. 즉, 전사는 체력이 튼튼한 대신\n순간이동 기술인 소환, 출두, 귀환 등의 마법이\n없으며 위기에 처했을 때 도망가기 어렵습니다.',
            { prev = true, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        if btn == DIALOG_RESULT.PREV then
            goto ON_ACTIVATED_8_0001
        end
        ::ON_ACTIVATED_8_0003::
        btn = me:dialog(model,
            '<주술사>\n 주술사는 강력한 원거리 공격 마법의\n전문가입니다. 주술사는 공격 마법을 많이\n사용하는 특징 때문에 타 직업에 비해서 마력이\n강한 것이 특징입니다. 또한 레벨이 하나 상승할\n때마다 지력이 하나씩 늘어납니다. 그에 비해서\n체력이 매우 낮기 때문에 육탄전에는 적합하지\n않은 직업입니다. 중독, 저주, 마비등의\n효과적인 보조마법과, 강력한 공격마법,\n회복마법을 골고루 사용합니다. 따라서 레벨이\n높아질수록 점점 더 강해지는 직업입니다.',
            { prev = true, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        if btn == DIALOG_RESULT.PREV then
            goto ON_ACTIVATED_8_0002
        end
        ::ON_ACTIVATED_8_0004::
        btn = me:dialog(model,
            '<도적>\n 도적은 기술을 위주로 전투를 하기 때문에\n체력과 마력이 골고루 상승하는 특징을 가지고\n있습니다. 레벨이 하나 상승할 때마다 민첩성이\n하나씩 증가합니다. 또한 체력이 높지 않으므로\n좋은 방어구를 장비할 수 있으며 투명,\n비영승보, 분신 등의 기술을 사용합니다. 투명\n마법은 도적만 가지고 있는 아주 독특한\n기술입니다. 하지만 한 번에 하나의 적만\n상대하기 때문에 사냥 속도가 느립니다. 그런\n단점이 있지만 대신 경험치는 가장 조금 필요한\n직업이라는 특징이 있습니다.',
            { prev = true, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        if btn == DIALOG_RESULT.PREV then
            goto ON_ACTIVATED_8_0003
        end
        btn = me:dialog(model,
            '<도사>\n 도사는 극히 낮은 체력과 보통의 마력을 가지고\n있습니다. 그리고 레벨이 오를 때마다 지력이\n오릅니다. 도사는 회복 마법의 전문가로 모든\n회복 마법을 배울 수 있습니다. 따라서 그룹\n사냥을 하지 않으면 혼자 전투하기 어렵다는\n단점이 있습니다. 하지만 다시 말하면 회복\n마법을 쓰는 도사가 없이는 그룹 사냥도 별\n의미가 없기도 합니다. 체력을 높여주는 도사는\n그룹사냥에 없어서는 안 될 존재입니다. 보호,\n무장, 태양의 기원, 생명의 기원, 부활 등의\n강력한 지원이 가능하며 강력한 지원군이 됩니다.',
            { prev = true, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        if btn == DIALOG_RESULT.PREV then
            goto ON_ACTIVATED_8_0004
        end

        local sel, list_btn = me:list(model,
            text('SCRIPT_ITEM_8_56E25ACC'),
            { '전사', '주술사', '도적', '도사', '좀 더 고민해보고 결정할래요' }, { prev = false })
        if list_btn == DIALOG_RESULT.QUIT then
            return
        end
        if sel == 5 then
            me:dialog(model, text('SCRIPT_ITEM_8_24ECB9B2'), { prev = false, next = true })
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
            { prev = false, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        btn = me:dialog(model, text('SCRIPT_ITEM_8_DB225C44', classmaster),
            { prev = true, next = true })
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
            me:dialog(model, text('MESSAGE_ASSET_INVALID_MAP_NAME'), { prev = false, next = false })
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

    -- on_deactivated = function(me, item)
    -- end,

    -- on_concast = function(me, item)
    -- end,

    -- on_attack = function(me, item)
    -- end
}
