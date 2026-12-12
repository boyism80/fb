-- npc: 전전
local enum = require('lib.enum')

local function try_craft_weapon(me, npc, materials, price, reward_name)
    local materials_table = {}
    for _, m in ipairs(materials) do
        materials_table[m[1]] = m[2]
    end
    local btn = me:dialog(npc, text('SCRIPT_NPC_167_BA11436B'), { prev = false, next = false })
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
        me:dialog(npc, text('SCRIPT_NPC_167_64227991', reward_name), { prev = false, next = false })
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
            '안녕, 보시다시피 나는 사냥꾼이야. 요즘 잡스러운 괴물들이 다시 들끓더니 외부인까지 들어오더만\n\n뭐 나쁜 일만은 아니야. 괴물들을 상대하려면 사람들이 많이 필요하거든. 이를테면 자네가 도와준다거나 할 수 있으니까.',
            { prev = false, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end

        ::NPC_167_0002::
        btn = me:dialog(npc,
            '아무튼 자네의 두 눈에 정의감이 흘러넘치는걸 보니 괴물들과 싸울 작정인가 보군. 그래, 그럴거야.\n\n그렇다면, 나도 가만히 있을수는 없지. 우리 가문에 대대로 전해져 내려오는 가문의 비밀 무기들을 만들어주지',
            { prev = true, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        if btn == DIALOG_RESULT.PREV then
            goto NPC_167_0001
        end

        ::NPC_167_0003::
        btn = me:dialog(npc, text('SCRIPT_NPC_167_B56B17A6'),
            { prev = true, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        if btn == DIALOG_RESULT.PREV then
            goto NPC_167_0002
        end

        ::NPC_167_0004::
        local list = me:list(npc, text('SCRIPT_NPC_167_01412C92'),
            { '이 거미독창이란게 마음에 드네요', '이 저주의단검이란게 마음에 들어요', '에이, 별로 좋은건 없어보이는데요.' })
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
                { '만들어주세요', '음, 다시 생각해볼래요' }, { prev = true })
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
            btn = me:dialog(npc, text('SCRIPT_NPC_167_4D08959F'),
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
            btn = me:dialog(npc, text('SCRIPT_NPC_167_E9B8EEA5'),
                { prev = true, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            if btn == DIALOG_RESULT.PREV then
                goto NPC_167_0020
            end
            local list_3 = me:list(npc, text('SCRIPT_NPC_167_EA86AA49'),
                { '좋아요! 만들어주세요!', '사냥꾼이 아니라 장사꾼 같은데요...그만 둘래요.' })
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
