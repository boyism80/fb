-- npc: 오른이
local quest = require('lib.quest')
local enum = require('lib.enum')
local function run_dialogs(me, npc, messages)
    local i = 1
    while i <= #messages do
        local b = me:dialog(npc, messages[i], { prev = i > 1, next = true })
        if b == DIALOG_RESULT.QUIT then
            return false
        elseif b == DIALOG_RESULT.PREV then
            i = math.max(1, i - 1)
        else
            i = i + 1
        end
    end
    return true
end

local function handle_jingogyun_lt1(me, npc)
    local cases = {
        {
            text('SCRIPT_NPC_476_26020C3E'),
            text('SCRIPT_NPC_476_ADA9CB5D'),
            text('SCRIPT_NPC_476_A5E151C6'),
        },
        {
            text('SCRIPT_NPC_476_56823405'),
            text('SCRIPT_NPC_476_15393634'),
            text('SCRIPT_NPC_476_6F799EA4'),
            text('SCRIPT_NPC_476_3EC361C8'),
            text('SCRIPT_NPC_476_C9685174'),
            text('SCRIPT_NPC_476_6DB73240'),
            text('SCRIPT_NPC_476_02FFA3E3'),
            text('SCRIPT_NPC_476_F74C3B9D'),
        },
        {
            text('SCRIPT_NPC_476_1A54A881'),
            text('SCRIPT_NPC_476_9C14522A'),
            text('SCRIPT_NPC_476_F1C784D4'),
            text('SCRIPT_NPC_476_0E95430A'),
            text('SCRIPT_NPC_476_B67CBC1A'),
            text('SCRIPT_NPC_476_09CE4CE1'),
            text('SCRIPT_NPC_476_E40D569E'),
            text('SCRIPT_NPC_476_2650BFB5'),
            text('SCRIPT_NPC_476_B97E2F7C'),
            text('SCRIPT_NPC_476_D2B4235A'),
        },
        {
            text('SCRIPT_NPC_476_EDE1EF0F'),
            text('SCRIPT_NPC_476_4899FC5F'),
            text('SCRIPT_NPC_476_576080AB'),
            text('SCRIPT_NPC_476_27EEB7E9'),
        },
    }
    local c = cases[math.random(1, 4)]
    if not run_dialogs(me, npc, c) then
        return
    end
    me:dialog(npc, text('SCRIPT_NPC_476_62F0F119'), { prev = false, next = false })
end

local function handle_jingogyun_1(me, npc, q_jingo)
    local true_werewolf_name = id2mob(410):name()
    if not run_dialogs(me, npc, {
            text('SCRIPT_NPC_476_42D0CDCE', true_werewolf_name, true_werewolf_name),
            text('SCRIPT_NPC_476_2F2C1BC3'),
            text('SCRIPT_NPC_476_E88C6955'),
        }) then
        return true
    end
    local sel, btn = me:list(npc, text('SCRIPT_NPC_476_CB18AC3E'), {
        text('SCRIPT_NPC_476_F41B59CB'),
        text('SCRIPT_NPC_476_2246D75D'),
    }, { prev = false })
    if btn == DIALOG_RESULT.QUIT then
        return true
    end
    if sel == 2 then
        local dolsuni_name = id2npc(133):name()
        run_dialogs(me, npc, {
            text('SCRIPT_NPC_476_89789D28'),
            text('SCRIPT_NPC_476_DD6BA0AB'),
            text('SCRIPT_NPC_476_CADC4018'),
            text('SCRIPT_NPC_476_27274A6C', dolsuni_name),
            text('SCRIPT_NPC_476_198D6CA3', dolsuni_name, dolsuni_name),
            text('SCRIPT_NPC_476_FBF9855A'),
            text('SCRIPT_NPC_476_B7390D98'),
        })
        return true
    end
    if sel == 1 then
        if not run_dialogs(me, npc, {
                text('SCRIPT_NPC_476_6CA36037'),
                text('SCRIPT_NPC_476_852841EC'),
                text('SCRIPT_NPC_476_A539FCB5'),
                text('SCRIPT_NPC_476_E4925B11'),
            }) then
            return true
        end
    end
    sel, btn = me:list(npc, text('SCRIPT_NPC_476_41D659C5'), {
        text('SCRIPT_NPC_476_5F2434B1'),
        text('SCRIPT_NPC_476_B982CFB6'),
        text('SCRIPT_NPC_476_92B17558'),
    }, { prev = false })
    if btn == DIALOG_RESULT.QUIT then
        return true
    end
    if sel == 1 then
        if not run_dialogs(me, npc, {
                text('SCRIPT_NPC_476_E09535DB'),
                text('SCRIPT_NPC_476_4531B3FE'),
                text('SCRIPT_NPC_476_9C3E8640'),
                text('SCRIPT_NPC_476_A7F526BB'),
            }) then
            return true
        end
        local sub_sel, sub_btn = me:list(npc, text('SCRIPT_NPC_476_77D40A13'), {
            text('SCRIPT_NPC_476_BF38B0BA'),
            text('SCRIPT_NPC_476_27EDE65F'),
            text('SCRIPT_NPC_476_7C23E8FA'),
            text('SCRIPT_NPC_476_6489E6B3'),
        }, { prev = false })
        if sub_btn == DIALOG_RESULT.QUIT then
            return true
        end
        if sub_sel == 1 then
            run_dialogs(me, npc, {
                text('SCRIPT_NPC_476_663A3500', id2npc(125):name()),
                text('SCRIPT_NPC_476_B0DB8E9B', id2npc(476):name()),
                text('SCRIPT_NPC_476_7B4BC824'),
                text('SCRIPT_NPC_476_F325F0E5'),
                text('SCRIPT_NPC_476_6624FD9B'),
            })
        elseif sub_sel == 2 then
            run_dialogs(me, npc, {
                text('SCRIPT_NPC_476_B94AE62E', id2mob(1121):name()),
                text('SCRIPT_NPC_476_3FC7FC6E', id2mob(1121):name()),
                text('SCRIPT_NPC_476_FFBC6247', id2mob(1121):name()),
                text('SCRIPT_NPC_476_05E24D61', id2mob(1121):name()),
                text('SCRIPT_NPC_476_33DF71D3'),
                text('SCRIPT_NPC_476_72E5A231'),
                text('SCRIPT_NPC_476_79068197'),
                text('SCRIPT_NPC_476_32EAD583'),
                text('SCRIPT_NPC_476_79068197'),
                text('SCRIPT_NPC_476_BC4C2010'),
            })
        elseif sub_sel == 3 then
            run_dialogs(me, npc, {
                text('SCRIPT_NPC_476_9FA2F5AE', id2mob(1121):name()),
                text('SCRIPT_NPC_476_19BF0904'),
                text('SCRIPT_NPC_476_2896CB03'),
                text('SCRIPT_NPC_476_977D8DB0'),
                text('SCRIPT_NPC_476_0E719368'),
                text('SCRIPT_NPC_476_345391F6'),
                text('SCRIPT_NPC_476_2FE23505', true_werewolf_name, id2mob(1121):name()),
                text('SCRIPT_NPC_476_BA5B2321', true_werewolf_name, id2mob(1121):name()),
                text('SCRIPT_NPC_476_F63D06BC'),
                text('SCRIPT_NPC_476_187DB25E'),
                text('SCRIPT_NPC_476_5B7E7151'),
                text('SCRIPT_NPC_476_9DD4E825'),
            })
        end
        return true
    end
    if sel == 2 then
        if not run_dialogs(me, npc, {
                text('SCRIPT_NPC_476_24BD7974', true_werewolf_name),
                text('SCRIPT_NPC_476_2A8FF8F0'),
                text('SCRIPT_NPC_476_3E1FF0CF', id2mob(1121):name()),
                text('SCRIPT_NPC_476_26040C87'),
                text('SCRIPT_NPC_476_8C61C789'),
                text('SCRIPT_NPC_476_37820E55'),
                text('SCRIPT_NPC_476_0F3E6924'),
                text('SCRIPT_NPC_476_607C98C3'),
            }) then
            return true
        end
        if q_jingo then
            q_jingo:step(2)
        end
        return true
    end
    if sel == 3 then
        run_dialogs(me, npc, {
            text('SCRIPT_NPC_476_BACA7802'),
            text('SCRIPT_NPC_476_7D1B1CE8'),
            text('SCRIPT_NPC_476_FBBE2A42'),
            text('SCRIPT_NPC_476_49F29BAA'),
            text('SCRIPT_NPC_476_B682D8DC'),
            text('SCRIPT_NPC_476_922660AB'),
            text('SCRIPT_NPC_476_B7390D98'),
        })
    end
    return true
end

local function handle_jingogyun_2(me, npc, q_jingo)
    if not me:has_items("탄생의씨앗", 10) then
        run_dialogs(me, npc, {
            text('SCRIPT_NPC_476_26CDE60B', id2item(14236):name()),
            text('SCRIPT_NPC_476_3F99ADE3'),
            text('SCRIPT_NPC_476_0B0312BD'),
        })
        return true
    end
    if not me:rmitem("탄생의씨앗", 10, ITEM_DELETE_TYPE.GIVE) then
        me:dialog(npc, text('SCRIPT_NPC_463_11DE086F'), { prev = false, next = false })
        return true
    end
    if q_jingo then
        q_jingo:step(3)
    end
    run_dialogs(me, npc, {
        text('SCRIPT_NPC_476_A3813695'),
        text('SCRIPT_NPC_476_F8D7D52C'),
        text('SCRIPT_NPC_476_CFF7E163'),
        text('SCRIPT_NPC_476_AFEFFC56'),
        text('SCRIPT_NPC_476_392032BE'),
        text('SCRIPT_NPC_476_D5CA8BD3'),
        text('SCRIPT_NPC_476_24162F16'),
    })
    return true
end

local function handle_jingogyun_6(me, npc, q_jingo)
    if not run_dialogs(me, npc, {
            text('SCRIPT_NPC_476_0D3977AC'),
            text('SCRIPT_NPC_476_30B89EB4'),
            text('SCRIPT_NPC_476_1F4DBB1F'),
            text('SCRIPT_NPC_476_9DB48F41'),
            text('SCRIPT_NPC_476_9F9F6471'),
            text('SCRIPT_NPC_476_9B362CF9'),
            text('SCRIPT_NPC_476_FA25C0C5'),
        }) then
        return true
    end
    local sel, btn = me:list(npc, text('SCRIPT_NPC_476_19F07DFB'), {
        text('SCRIPT_NPC_476_0FBA0A4E'),
        text('SCRIPT_NPC_476_C073DD2D'),
    }, { prev = false })
    if btn == DIALOG_RESULT.QUIT then
        return true
    end
    if sel == 2 then
        me:dialog(npc, text('SCRIPT_NPC_476_48846343'), { prev = false, next = false })
        return true
    end
    if sel == 1 and q_jingo then
        q_jingo:step(7)
    end
    run_dialogs(me, npc, {
        text('SCRIPT_NPC_476_A6A287A6'),
        text('SCRIPT_NPC_476_08A0D553'),
        text('SCRIPT_NPC_476_AC6CF192'),
        text('SCRIPT_NPC_476_2F886519', id2mob(1121):name()),
    })
    return true
end

local function handle_jingogyun_7(me, npc, q_jingo)
    local sel, btn = me:list(npc, text('SCRIPT_NPC_476_FF68DA6F'), {
        text('SCRIPT_NPC_476_A94C37E3'),
        text('SCRIPT_NPC_476_FD5171C1'),
    }, { prev = false })
    if btn == DIALOG_RESULT.QUIT then
        return true
    end
    if sel == 2 then
        me:dialog(npc, text('SCRIPT_NPC_476_76A9BF31'), { prev = false, next = false })
        return true
    end
    if sel == 1 then
        local code = me:exchange({ ['item'] = { ["바람의토템"] = 4 } },
            { ['item'] = { ["영력구슬"] = 1 } }
        )
        if code == enum.exchange_result.LACK_COST then
            me:dialog(npc, text('SCRIPT_NPC_476_21D8E391', id2item(20132):name()), { prev = false, next = false })
            return true
        end
        if code == enum.exchange_result.LACK_CAPACITY then
            me:dialog(npc, text('SCRIPT_NPC_476_C905F16E', id2item(14237):name()), { prev = false, next = false })
            return true
        end
        run_dialogs(me, npc, {
            text('SCRIPT_NPC_476_4BF47908'),
            text('SCRIPT_NPC_476_1EA59737'),
            text('SCRIPT_NPC_476_B14EBD29'),
            text('SCRIPT_NPC_476_304518CC'),
            text('SCRIPT_NPC_476_8B6A8621'),
            text('SCRIPT_NPC_476_A179E77F'),
            text('SCRIPT_NPC_476_7EE14092'),
            text('SCRIPT_NPC_476_975BC0D8'),
            text('SCRIPT_NPC_476_93EA3031'),
            text('SCRIPT_NPC_476_A461651E'),
            text('SCRIPT_NPC_476_BCE38C83'),
            text('SCRIPT_NPC_476_2B48C2BA'),
            text('SCRIPT_NPC_476_CBA0BC1C'),
            text('SCRIPT_NPC_476_30DD045E'),
            text('SCRIPT_NPC_476_27CF99A9'),
            text('SCRIPT_NPC_476_618FE2D2'),
        })
        if q_jingo then
            q_jingo:step(8)
        end
    end
    return true
end

local function handle_jingogyun_ge8(me, npc)
    run_dialogs(me, npc, {
        text('SCRIPT_NPC_476_6EC5EE1A'),
        text('SCRIPT_NPC_476_F240EC1F'),
        text('SCRIPT_NPC_476_A80DFBC3'),
        text('SCRIPT_NPC_476_241049A3', id2mob(1121):name()),
        text('SCRIPT_NPC_476_EB37FA76'),
        text('SCRIPT_NPC_476_FD746A40'),
        text('SCRIPT_NPC_476_31D8BDCC'),
    })
end

return {
    on_click = function(me, npc)
        local q_jingo = me:quest(quest.QUEST_JINGOGYUN)
        local step = (q_jingo and q_jingo:step()) or 0

        if step < 1 then
            handle_jingogyun_lt1(me, npc)
            return
        end
        if step == 1 then
            if handle_jingogyun_1(me, npc, q_jingo) then
                return
            end
        end
        if step == 2 then
            if handle_jingogyun_2(me, npc, q_jingo) then
                return
            end
        end
        if step == 6 then
            if handle_jingogyun_6(me, npc, q_jingo) then
                return
            end
        end
        if step == 7 then
            if handle_jingogyun_7(me, npc, q_jingo) then
                return
            end
        end
        if step >= 8 then
            handle_jingogyun_ge8(me, npc)
            return
        end

        me:dialog(npc, text('SCRIPT_NPC_119_C2CE1EEB'), { prev = false, next = false })
    end
}
