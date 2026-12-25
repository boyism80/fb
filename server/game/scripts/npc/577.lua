-- npc: 고구려경품상
local enum = require('lib.enum')
local NORMAL_EXCHANGE_REWARDS = {
    { "장안성비서", 5 },
    { "부여성비서", 5 },
    { "국내성비서", 5 },
    { "신부여성비서", 1 },
    { "백세주", 1 },
}

local function run_normal_exchange(me, npc)
    local normal_voucher_name = id2item(9118):name()
    local sel, btn = me:list(npc, text('SCRIPT_NPC_577_3F8506E7', normal_voucher_name), {
        text('SCRIPT_NPC_577_1134C201'),
        text('SCRIPT_NPC_577_9D781E51')
    }, { prev = false })
    if btn == DIALOG_RESULT.QUIT then
        return
    end
    if sel ~= 1 then
        return
    end
    local idx = math.random(1, #NORMAL_EXCHANGE_REWARDS)
    local entry = NORMAL_EXCHANGE_REWARDS[idx]
    local code = me:exchange({ ['item'] = { ["일반교환권"] = 1 } },
        { ['item'] = { [entry[1]] = entry[2] } }
    )
    if code == enum.exchange_result.LACK_COST then
        me:dialog(npc, text('SCRIPT_NPC_577_C6196788', normal_voucher_name, normal_voucher_name), { prev = false, next = false })
        return
    elseif code == enum.exchange_result.LACK_CAPACITY then
        me:dialog(npc, text('SCRIPT_NPC_577_168D121F'), { prev = false, next = false })
        return
    end
    me:dialog(npc, text('SCRIPT_NPC_577_077E6096', name2item(entry[1]):name()), { prev = false, next = false })
end

local SPECIAL_EXCHANGE_REWARDS = {
    { "부여성비서", 50 },
    { "장안성비서", 5 },
    { "부여성비서", 5 },
    { "국내성비서", 5 },
    { "신부여성비서", 1 },
    { "백세주", 1 },
    { "도삭산400층비서", 3 },
    { "도삭산300층비서", 3 },
    { "의태시약10", 3 },
    { "의태시약10", 1 },
    { "정령인형", 1 },
    { "부활시약", 1 },
    { "맑은시약", 1 },
    { "이백세주", 1 },
    { "오백세주", 1 },
    { "삼백세주", 1 },
    { "장인의돌", 1 },
    { "건괘", 1 },
    { "녹호박장갑", 1 },
    { "녹호박팔찌", 1 },
}

local function run_special_exchange(me, npc)
    local special_voucher_name = id2item(9119):name()
    local sel, btn = me:list(npc, text('SCRIPT_NPC_577_3F8506E7', special_voucher_name), {
        text('SCRIPT_NPC_577_1134C201'),
        text('SCRIPT_NPC_577_9D781E51')
    }, { prev = false })
    if btn == DIALOG_RESULT.QUIT then
        return
    end
    if sel ~= 1 then
        return
    end
    local idx = math.random(1, #SPECIAL_EXCHANGE_REWARDS)
    local entry = SPECIAL_EXCHANGE_REWARDS[idx]
    local code = me:exchange({ ['item'] = { ["특별교환권"] = 1 } },
        { ['item'] = { [entry[1]] = entry[2] } }
    )
    if code == enum.exchange_result.LACK_COST then
        me:dialog(npc, text('SCRIPT_NPC_577_C6196788', special_voucher_name, special_voucher_name), { prev = false, next = false })
        return
    elseif code == enum.exchange_result.LACK_CAPACITY then
        me:dialog(npc, text('SCRIPT_NPC_577_168D121F'), { prev = false, next = false })
        return
    end
    me:dialog(npc, text('SCRIPT_NPC_577_4CA6F40F', name2item(entry[1]):name()), { prev = false, next = false })
end

return {
    on_click = function(me, npc)
        local map = me:map()
        if map == nil then
            return
        end

        if map:model():named("고구려경품상2") then
            run_normal_exchange(me, npc)
            return
        end
        if map:model():named("고구려경품상3") then
            run_special_exchange(me, npc)
            return
        end
        if map:model():named("고구려경품상4") then
            me:dialog(npc, ".............", { prev = false, next = false })
            return
        end
    end
}
