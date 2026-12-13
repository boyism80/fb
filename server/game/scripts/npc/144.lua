-- npc: 거북장군
local quest = require('lib.quest')
local enum = require('lib.enum')

local ACHIEVEMENT_RABBIT_HINT = 20
local MIN_LEVEL_RABBIT = 30
local RABBIT_LIVER_ITEM = '토끼의간'
local REWARD_ITEM = '주홍투구'

local MIN_LEVEL_SHARK_WEAPON = 99
local SHARK_WEAPON_ITEM_SCROLL = '무기제조법'
local SHARK_WEAPON_MATERIALS = { { name = '상어의핵', count = 3 }, { name = '불의수정', count = 3 } }
local SHARK_WEAPON_RESULT = '괴력선창'
local SHARK_WEAPON_SUCCESS_CHANCE = 60

local function run_rabbit_liver_quest(me, npc)
    local btn
    if me:level() < MIN_LEVEL_RABBIT then
        me:dialog(npc, text('SCRIPT_NPC_144_1BE94130'), { prev = false, next = false })
        return
    end

    local q = me:quest(quest.QUEST_RABBIT_LIVER)
    if q == nil then
        ::NPC_144_0001::
        btn = me:dialog(npc, text('SCRIPT_NPC_144_EFBA7B31'), { prev = false, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        ::NPC_144_0002::
        btn = me:dialog(npc, text('SCRIPT_NPC_144_E3DD1CC7'), { prev = true, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        if btn == DIALOG_RESULT.PREV then
            goto NPC_144_0001
        end
        ::NPC_144_0003::
        btn = me:dialog(npc, text('SCRIPT_NPC_144_1809CB2F', me:name()), { prev = true, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        if btn == DIALOG_RESULT.PREV then
            goto NPC_144_0002
        end
        ::NPC_144_0004::
        local sel, list_btn = me:list(npc, text('SCRIPT_NPC_144_D8F76C77'), { text('SCRIPT_NPC_144_F4B55DC6'), text('SCRIPT_NPC_144_F5597A12') }, { prev = false })
        if sel == nil or sel ~= 1 then
            return
        end
        q = me:start_quest(quest.QUEST_RABBIT_LIVER)
        if q == nil then
            return
        end
        q:step(1)
        me:push_achievement(ACHIEVEMENT_RABBIT_HINT, text('SCRIPT_NPC_144_89DF71DE', id2mob(37):name()), 7, 1)
        ::NPC_144_0005::
        btn = me:dialog(npc, text('SCRIPT_NPC_144_3D3D627A', me:name()), { prev = false, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        ::NPC_144_0006::
        btn = me:dialog(npc, text('SCRIPT_NPC_144_6281A396', id2npc(159):name()), { prev = true, next = false })
        if btn == DIALOG_RESULT.PREV then
            goto NPC_144_0005
        end
        return
    end

    if q:completed() then
        me:dialog(npc, text('SCRIPT_NPC_144_A8A55D51', me:name()), { prev = false, next = false })
        return
    end

    if q:step() ~= 2 or not me:has_items(RABBIT_LIVER_ITEM, 1) then
        me:dialog(npc, text('SCRIPT_NPC_144_F43D0EE4', id2item(20212):name()), { prev = false, next = false })
        return
    end

    ::NPC_144_0007::
    btn = me:dialog(npc, text('SCRIPT_NPC_144_F4CEDBB7', id2item(20212):name()), { prev = false, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return
    end
    ::NPC_144_0008::
    local sel, list_btn = me:list(npc, text('SCRIPT_NPC_144_1007ED57'), { text('SCRIPT_NPC_144_C36FE09A'), text('SCRIPT_NPC_144_3E0213E3') }, { prev = false })
    if sel == nil or sel ~= 1 then
        return
    end
    local code = me:exchange({ ['item'] = { [RABBIT_LIVER_ITEM] = 1 } },
        { ['item'] = { [REWARD_ITEM] = 1 } }
    )
    if code == enum.exchange_result.LACK_COST or code == enum.exchange_result.LACK_CAPACITY then
        return
    end
    q:complete()
    me:push_achievement(ACHIEVEMENT_RABBIT_HINT, text('SCRIPT_NPC_144_1A4EC9BD', id2npc(144):name()), 6, 1)
    ::NPC_144_0009::
    btn = me:dialog(npc, text('SCRIPT_NPC_144_47ACDF7F'), { prev = false, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return
    end
    ::NPC_144_0010::
    btn = me:dialog(npc, text('SCRIPT_NPC_144_2A4B14A0', me:name()), { prev = true, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return
    end
    if btn == DIALOG_RESULT.PREV then
        goto NPC_144_0009
    end
    ::NPC_144_0011::
    btn = me:dialog(npc, text('SCRIPT_NPC_144_E6BC2B43'), { prev = true, next = false })
    if btn == DIALOG_RESULT.PREV then
        goto NPC_144_0010
    end
end

local function run_shark_weapon_quest(me, npc)
    if me:level() < MIN_LEVEL_SHARK_WEAPON then
        me:dialog(npc, text('SCRIPT_NPC_144_1BE94130'), { prev = false, next = false })
        return
    end

    local q = me:quest(quest.QUEST_SHARK_WEAPON)
    local btn
    if q == nil then
        ::NPC_144_0020::
        btn = me:dialog(npc, text('SCRIPT_NPC_144_31C929C9', id2mob(1092):name()),
            { prev = false, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        ::NPC_144_0021::
        btn = me:dialog(npc, text('SCRIPT_NPC_144_FD126C4D'), { prev = true, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        if btn == DIALOG_RESULT.PREV then
            goto NPC_144_0020
        end
        local sel = me:list(npc, text('SCRIPT_NPC_144_F8FDFED8'), { text('SCRIPT_NPC_144_E16A773C'), text('SCRIPT_NPC_144_A7DC8480') }, { prev = false })
        if sel == nil or sel ~= 1 then
            return
        end
        q = me:start_quest(quest.QUEST_SHARK_WEAPON)
        if q == nil then
            return
        end
        if q then
            q:step(1)
        end
        me:push_achievement(24, text('SCRIPT_NPC_144_8454D596', id2mob(1092):name()), 7, 1)
        btn = me:dialog(npc, text('SCRIPT_NPC_144_D6E157A1'), { prev = false, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        me:dialog(npc, text('SCRIPT_NPC_144_1DE90B0D'),
            { prev = false, next = false })
        return
    end

    local step = q:step()
    if step >= 1 and step <= 10 then
        me:dialog(npc, text('SCRIPT_NPC_144_29027CFA'), { prev = false, next = false })
        return
    end

    if step == 11 then
        if not me:has_items(SHARK_WEAPON_ITEM_SCROLL, 1) then
            me:dialog(npc, text('SCRIPT_NPC_144_63B3FBA0'), { prev = false, next = false })
            return
        end
        ::NPC_144_0030::
        btn = me:dialog(npc, text('SCRIPT_NPC_144_097F029F'), { prev = false, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        ::NPC_144_0031::
        btn = me:dialog(npc, text('SCRIPT_NPC_144_F54C0BF7'), { prev = true, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        if btn == DIALOG_RESULT.PREV then
            goto NPC_144_0030
        end
        btn = me:dialog(npc, text('SCRIPT_NPC_144_60656E92', id2item(10238):name(), id2item(20053):name()),
            { prev = false, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        if not me:rmitem(SHARK_WEAPON_ITEM_SCROLL, 1, ITEM_DELETE_TYPE.GIVE) then
            return
        end
        if q then
            q:step(12)
        end
        me:push_achievement(24, text('SCRIPT_NPC_144_B2361445', id2mob(1092):name()), 7, 1)
        return
    end

    if step == 12 then
        local ok = true
        for _, m in ipairs(SHARK_WEAPON_MATERIALS) do
            if not me:has_items(m.name, m.count) then
                ok = false
                break
            end
        end
        if not ok then
            me:dialog(npc, text('SCRIPT_NPC_144_32B6EDE2', id2item(10238):name(), id2item(20053):name()), { prev = false, next = false })
            return
        end
        local cost = { ['item'] = {} }
        for _, m in ipairs(SHARK_WEAPON_MATERIALS) do
            cost['item'][m.name] = m.count
        end
        local reward = nil
        if math.random(1, 100) <= SHARK_WEAPON_SUCCESS_CHANCE then
            reward = { ['item'] = { [SHARK_WEAPON_RESULT] = 1 } }
        end
        local code = me:exchange(cost, reward)
        if code == enum.exchange_result.LACK_COST then
            return
        end
        if code == enum.exchange_result.LACK_CAPACITY then
            me:dialog(npc, text('SCRIPT_NPC_144_0F29E6E3'), { prev = false, next = false })
            return
        end
        if reward ~= nil then
            if q then
                q:step(13)
            end
            me:push_achievement(24, text('SCRIPT_NPC_144_625B8977', id2mob(1092):name()), 6, 1)
            ::NPC_144_0040::
            btn = me:dialog(npc, text('SCRIPT_NPC_144_1A0060D8'), { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            ::NPC_144_0041::
            btn = me:dialog(npc, text('SCRIPT_NPC_144_8400B85D', id2item(57):name()), { prev = true, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            if btn == DIALOG_RESULT.PREV then
                goto NPC_144_0040
            end
            me:dialog(npc, text('SCRIPT_NPC_144_89A3507C'), { prev = false, next = false })
        else
            me:dialog(npc, text('SCRIPT_NPC_144_B0A41909'), { prev = false, next = false })
        end
        return
    end

    if step >= 13 then
        me:dialog(npc, text('SCRIPT_NPC_144_01023DA2', id2item(57):name()), { prev = false, next = false })
    end
end

return {
    on_click = function(me, npc)
        local sel = me:list(npc, text('SCRIPT_NPC_144_2D4F56B1'), { text('SCRIPT_NPC_144_83842B9D'), text('SCRIPT_NPC_144_36E63D17', id2mob(1092):name()) }, { prev = false })
        if sel == nil then
            return
        end
        if sel == 1 then
            run_rabbit_liver_quest(me, npc)
        else
            run_shark_weapon_quest(me, npc)
        end
    end
}
