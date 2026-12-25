-- npc: 전전
local enum = require('lib.enum')

local function try_craft_weapon(me, npc, materials, price, reward_name)
    local materials_table = {}
    for _, m in ipairs(materials) do
        materials_table[m[1]] = m[2]
    end
    local btn = me:dialog(npc, text('SCRIPT_NPC_167_BA11436B'), { prev = false, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return false
    end
    local cost = { ['item'] = materials_table }
    if price > 0 then
        cost['money'] = price
    end
    local code = me:exchange(cost, { ['item'] = { [reward_name] = 1 } })
    if code == enum.exchange_result.LACK_COST then
        me:dialog(npc, text('SCRIPT_NPC_167_7FAC2C5E'), { prev = false, next = false })
        return false
    end
    if code == enum.exchange_result.LACK_CAPACITY then
        me:dialog(npc, text('SCRIPT_NPC_167_64227991', name2item(reward_name):name()), { prev = false, next = false })
        return false
    end
    return true
end

return {
    on_click = function(me, npc)
        local PRICE = 5000
        local SPIDER_FANG = '거미의이빨'
        local SPIDER_WEB = '독거미줄'
        local SPIDER_FANG_COUNT = 25
        local SPIDER_WEB_COUNT = 50
        local SPIDER_SPEAR = '거미독창'
        local WOLF_FANG = '늑대의이빨'
        local WOLF_FANG_COUNT = 50
        local WOLF_FANG_CURVED = '늑대의송곳니'
        local WOLF_FANG_CURVED_COUNT = 10
        local CURSED_DAGGER = '저주의단검'

        ::NPC_167_0001::
        local btn = me:dialog(npc,
            text('SCRIPT_NPC_167_A392BC62'),
            { prev = false, next = true, wide = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end

        ::NPC_167_0002::
        btn = me:dialog(npc,
            text('SCRIPT_NPC_167_6DD01541'),
            { prev = true, next = true, wide = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        if btn == DIALOG_RESULT.PREV then
            goto NPC_167_0001
        end

        ::NPC_167_0003::
        btn = me:dialog(npc, text('SCRIPT_NPC_167_1BEA377A', id2item(179):name(), id2item(115):name()),
            { prev = true, next = true, wide = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        if btn == DIALOG_RESULT.PREV then
            goto NPC_167_0002
        end

        ::NPC_167_0004::
        local list = me:list(npc, text('SCRIPT_NPC_167_01412C92'),
            { text('SCRIPT_NPC_167_14344CF9'), text('SCRIPT_NPC_167_E4D2EBA8'), text('SCRIPT_NPC_167_0B1B00A9') }, { wide = true })
        if list == nil then
            return
        end
        if list == 3 then
            me:dialog(npc, text('SCRIPT_NPC_167_A59B0A6A'), { prev = false, next = false })
            return
        end

        if list == 1 then
            ::NPC_167_0010::
            local list_2, list_2_btn = me:list(npc, text('SCRIPT_NPC_167_276E7652'),
                { text('SCRIPT_NPC_167_3890B830'), text('SCRIPT_NPC_167_FAA6E8D4') }, { prev = true })
            if list_2_btn == DIALOG_RESULT.QUIT then
                return
            end
            if list_2_btn == DIALOG_RESULT.PREV then
                goto NPC_167_0004
            end
            if list_2 == nil then
                return
            end
            if list_2 == 2 then
                me:dialog(npc, text('SCRIPT_NPC_167_570768E2'), { prev = false, next = false })
                return
            end
            ::NPC_167_0011::
            btn = me:dialog(npc, text('SCRIPT_NPC_167_A34C12CB', id2item(179):name(), id2item(10031):name(), id2item(10116):name()),
                { prev = true, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            if btn == DIALOG_RESULT.PREV then
                goto NPC_167_0010
            end
            local list_3 = me:list(npc, text('SCRIPT_NPC_167_BA80152E'), { text('SCRIPT_NPC_167_72991F53'), text('SCRIPT_NPC_167_CE86B8E6') })
            if list_3 == nil then
                return
            end
            if list_3 == 2 then
                me:dialog(npc, text('SCRIPT_NPC_167_ABB0FE1D'), { prev = false, next = false })
                return
            end
            if try_craft_weapon(me, npc, { { SPIDER_FANG, SPIDER_FANG_COUNT }, { SPIDER_WEB, SPIDER_WEB_COUNT } }, PRICE, SPIDER_SPEAR) then
                me:dialog(npc, text('SCRIPT_NPC_167_41A8EBBA'), { prev = false, next = false })
            end
            return
        end

        if list == 2 then
            ::NPC_167_0020::
            local list_2, list_2_btn = me:list(npc, text('SCRIPT_NPC_167_B5DA8589'), { text('SCRIPT_NPC_167_3890B830'), text('SCRIPT_NPC_167_FAA6E8D4') },
                { prev = true })
            if list_2_btn == DIALOG_RESULT.QUIT then
                return
            end
            if list_2_btn == DIALOG_RESULT.PREV then
                goto NPC_167_0004
            end
            if list_2 == nil then
                return
            end
            if list_2 == 2 then
                me:dialog(npc, text('SCRIPT_NPC_167_570768E2'), { prev = false, next = false })
                return
            end
            ::NPC_167_0021::
            btn = me:dialog(npc, text('SCRIPT_NPC_167_45B4E917', id2item(115):name(), id2item(10110):name(), id2item(10109):name()),
                { prev = true, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            if btn == DIALOG_RESULT.PREV then
                goto NPC_167_0020
            end
            local list_3 = me:list(npc, text('SCRIPT_NPC_167_EA86AA49'),
                { text('SCRIPT_NPC_167_43CA6F8C'), text('SCRIPT_NPC_167_C7DDEBD3') })
            if list_3 == nil then
                return
            end
            if list_3 == 2 then
                me:dialog(npc, text('SCRIPT_NPC_167_ABB0FE1D'), { prev = false, next = false })
                return
            end
            if try_craft_weapon(me, npc, { { WOLF_FANG, WOLF_FANG_COUNT }, { WOLF_FANG_CURVED, WOLF_FANG_CURVED_COUNT } }, PRICE, CURSED_DAGGER) then
                me:dialog(npc, text('SCRIPT_NPC_167_41A8EBBA'), { prev = false, next = false })
            end
            return
        end
    end
}
