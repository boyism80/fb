-- npc: 인랑
local quest = require('lib.quest')
local enum = require('lib.enum')
local function run_dialogs(me, npc, messages)
    local i = 1
    while i <= #messages do
        local b = me:dialog(npc, messages[i], { prev = i > 1, next = i < #messages })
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

local function handle_hwahwa_not_friend(me, npc)
    if math.random(1, 2) == 1 then
        me:dialog(npc, text('SCRIPT_NPC_475_AE5FE915'), { prev = false, next = false })
    else
        me:dialog(npc, text('SCRIPT_NPC_475_6236BF3F'), { prev = false, next = false })
    end
    return true
end

local function handle_jingogyun_lt1(me, npc, q_jingo)
    local jingo_step = (q_jingo and q_jingo:step()) or 0
    if jingo_step >= 1 then
        return false
    end
    ::NPC_475_0001::
    local b = me:dialog(npc, text('SCRIPT_NPC_475_1FB17A05'), { prev = false, next = true })
    if b == DIALOG_RESULT.QUIT then
        return true
    end
    ::NPC_475_0002::
    b = me:dialog(npc, text('SCRIPT_NPC_475_573C0235'), { prev = true, next = true })
    if b == DIALOG_RESULT.QUIT then
        return true
    end
    if b == DIALOG_RESULT.PREV then
        goto NPC_475_0001
    end
    ::NPC_475_0003::
    b = me:dialog(npc, text('SCRIPT_NPC_475_383C1C84'), { prev = true, next = true })
    if b == DIALOG_RESULT.QUIT then
        return true
    end
    if b == DIALOG_RESULT.PREV then
        goto NPC_475_0002
    end
    local sel, btn = me:list(npc, text('SCRIPT_NPC_475_AA4D90E3'), {
        text('SCRIPT_NPC_475_F29885E6'),
        text('SCRIPT_NPC_475_DFF80840'),
    }, { prev = false })
    if btn == DIALOG_RESULT.QUIT then
        return true
    end
    if sel == 1 then
        run_dialogs(me, npc, {
            text('SCRIPT_NPC_475_E92519D4'),
            text('SCRIPT_NPC_475_669E388F'),
            text('SCRIPT_NPC_475_DC3C3E1D'),
        })
        return true
    end
    if sel == 2 then
        if not run_dialogs(me, npc, {
                text('SCRIPT_NPC_475_5B1A5EA4'),
                text('SCRIPT_NPC_475_94804551'),
                text('SCRIPT_NPC_475_B9904ADA'),
                text('SCRIPT_NPC_475_C981D298'),
            }) then
            return true
        end
        if not q_jingo then
            q_jingo = me:start_quest(quest.QUEST_JINGOGYUN)
            if q_jingo == nil then
                return true
            end
        end
        if q_jingo then
            q_jingo:step(1)
        end
    end
    return true
end

local function handle_jingogyun_3(me, npc, q_jingo)
    local jingo_step = (q_jingo and q_jingo:step()) or 0
    if jingo_step ~= 3 then
        return false
    end
    if not run_dialogs(me, npc, {
            text('SCRIPT_NPC_475_7C89285A'),
            text('SCRIPT_NPC_475_B351DA80'),
            text('SCRIPT_NPC_475_78964EA6'),
            text('SCRIPT_NPC_475_1055C8E0'),
        }) then
        return true
    end
    local list_opts = {
        text('SCRIPT_NPC_475_3E958A1E'),
        text('SCRIPT_NPC_475_630B67B5'),
        text('SCRIPT_NPC_475_D305986B'),
        text('SCRIPT_NPC_475_835A21F4', id2mob(1121):name()),
        text('SCRIPT_NPC_475_E216179A'),
        text('SCRIPT_NPC_475_4B6E4E1D'),
        text('SCRIPT_NPC_475_FE04EB43'),
    }
    local sel, btn = me:list(npc, text('SCRIPT_NPC_475_5E3167DD'), list_opts, { prev = false })
    if btn == DIALOG_RESULT.QUIT then
        return true
    end
    if sel == 1 then
        if not run_dialogs(me, npc, {
                text('SCRIPT_NPC_475_440680B6'),
                text('SCRIPT_NPC_475_0FDE2174'),
                text('SCRIPT_NPC_475_489F7680', id2item(221):name()),
                text('SCRIPT_NPC_475_BB103165'),
                text('SCRIPT_NPC_475_C41EB219'),
            }) then
            return true
        end
        local sub_sel, sub_btn = me:list(npc, text('SCRIPT_NPC_475_ACDCF2CC'), {
            text('SCRIPT_NPC_475_C1F05D6F'),
            text('SCRIPT_NPC_475_BC9884AD'),
        }, { prev = false })
        if sub_btn == DIALOG_RESULT.QUIT then
            return true
        end
        if sub_sel == 1 then
            run_dialogs(me, npc, {
                text('SCRIPT_NPC_475_F5EF9C36'),
                text('SCRIPT_NPC_475_4ED2CAAA'),
                text('SCRIPT_NPC_475_A733D53F'),
            })
        else
            run_dialogs(me, npc, {
                text('SCRIPT_NPC_475_C90DC534'),
                text('SCRIPT_NPC_475_81156179'),
                text('SCRIPT_NPC_475_CFEFC55E', id2item(14237):name()),
                text('SCRIPT_NPC_475_B55C81D6', id2item(14237):name()),
                text('SCRIPT_NPC_475_9309F68A'),
            })
            if q_jingo then
                q_jingo:step(4)
            end
        end
        return true
    end
    if sel == 2 then
        run_dialogs(me, npc, {
            text('SCRIPT_NPC_475_A1143116', id2mob(410):name(), id2mob(410):name()),
            text('SCRIPT_NPC_475_E67FC63F'),
            text('SCRIPT_NPC_475_CF2AC7B8', id2mob(1121):name()),
            text('SCRIPT_NPC_475_F5B7CD1F'),
            text('SCRIPT_NPC_475_869A2FE5', id2mob(1121):name()),
            text('SCRIPT_NPC_475_63ADE983'),
        })
        return true
    end
    if sel == 3 then
        run_dialogs(me, npc, {
            text('SCRIPT_NPC_475_EB4D0089'),
            text('SCRIPT_NPC_475_9F6692D2', text('MAP_NAME_1596')),
            text('SCRIPT_NPC_475_DED665B0'),
            text('SCRIPT_NPC_475_25060720', id2mob(1121):name()),
            text('SCRIPT_NPC_475_59362E60', id2mob(1121):name()),
            text('SCRIPT_NPC_475_473DCED6'),
            text('SCRIPT_NPC_475_D3499B58', id2mob(1121):name()),
            text('SCRIPT_NPC_475_CE308C90'),
            text('SCRIPT_NPC_475_96344922', id2mob(1121):name()),
            text('SCRIPT_NPC_475_A653C0A7', id2mob(1121):name()),
            text('SCRIPT_NPC_475_39D28373'),
            text('SCRIPT_NPC_475_C8C22787', id2mob(1121):name()),
            text('SCRIPT_NPC_475_ADF11847'),
            text('SCRIPT_NPC_475_624E39E7'),
            text('SCRIPT_NPC_475_72FA4B06'),
            text('SCRIPT_NPC_475_536DD88E'),
            text('SCRIPT_NPC_475_B41F8277'),
            text('SCRIPT_NPC_475_E899B7E8', id2mob(1121):name(), id2mob(1121):name()),
            text('SCRIPT_NPC_475_D06A5AB0'),
            text('SCRIPT_NPC_475_962F8556'),
            text('SCRIPT_NPC_475_33E2896E', id2mob(1121):name(), id2mob(1121):name()),
            text('SCRIPT_NPC_475_B5F72FEF', text('MAP_NAME_1698'), text('MAP_NAME_1596')),
            text('SCRIPT_NPC_475_565D0B71'),
            text('SCRIPT_NPC_475_2C9F2C0D'),
            text('SCRIPT_NPC_475_FB81E002'),
            text('SCRIPT_NPC_475_94A302DE'),
            text('SCRIPT_NPC_475_25C4174A'),
            text('SCRIPT_NPC_475_AAFABA8F'),
        })
        return true
    end
    if sel == 4 then
        run_dialogs(me, npc, {
            text('SCRIPT_NPC_475_D7DC2AAD', id2mob(1121):name()),
            text('SCRIPT_NPC_475_D26EA560'),
            text('SCRIPT_NPC_475_3DF75413'),
            text('SCRIPT_NPC_475_DBEEA41D', id2mob(1121):name()),
            text('SCRIPT_NPC_475_21CEE042', id2mob(1121):name()),
            text('SCRIPT_NPC_475_350DEDA8'),
            text('SCRIPT_NPC_475_35E4ADE9', id2mob(1121):name()),
            text('SCRIPT_NPC_475_5185E771', id2mob(1121):name()),
            text('SCRIPT_NPC_475_EE7F7A7B', id2mob(1121):name()),
            text('SCRIPT_NPC_475_1D65FC9F'),
        })
        return true
    end
    if sel == 5 then
        run_dialogs(me, npc, {
            text('SCRIPT_NPC_475_085D7F89'),
            text('SCRIPT_NPC_475_BD2C5784'),
            text('SCRIPT_NPC_475_C03840A7'),
            text('SCRIPT_NPC_475_77EAB3A7'),
            text('SCRIPT_NPC_475_EB7916AD'),
        })
        return true
    end
    if sel == 6 then
        run_dialogs(me, npc, {
            text('SCRIPT_NPC_475_CB7CC1C7'),
            text('SCRIPT_NPC_475_78A95D8B', id2npc(133):name()),
            text('SCRIPT_NPC_475_A3087B1B'),
            text('SCRIPT_NPC_475_993F775E'),
            text('SCRIPT_NPC_475_A67341EB'),
        })
        return true
    end
    if sel == 7 then
        run_dialogs(me, npc, {
            text('SCRIPT_NPC_475_122E68A6', id2mob(1121):name()),
            text('SCRIPT_NPC_475_F3B7666C', id2mob(1121):name()),
            text('SCRIPT_NPC_475_5BC3F100'),
            text('SCRIPT_NPC_475_6779C5B5'),
            text('SCRIPT_NPC_475_8CF3D537', id2mob(1121):name()),
            text('SCRIPT_NPC_475_E1C1718A'),
            text('SCRIPT_NPC_475_1CD47BC3'),
        })
        return true
    end
    return true
end

local function handle_jingogyun_4_to_8(me, npc, q_jingo)
    local jingo_step = (q_jingo and q_jingo:step()) or 0
    if jingo_step < 4 or jingo_step > 8 then
        return false
    end
    local sel, btn = me:list(npc, text('SCRIPT_NPC_475_949D51F8'), {
        text('SCRIPT_NPC_475_E84F82D2', id2item(14237):name()),
        text('SCRIPT_NPC_475_43546AE1'),
    }, { prev = false })
    if btn == DIALOG_RESULT.QUIT then
        return true
    end
    if sel == 1 then
        run_dialogs(me, npc, {
            text('SCRIPT_NPC_475_55DAFD2F'),
            text('SCRIPT_NPC_475_739C498D'),
            text('SCRIPT_NPC_475_6C32C9BB'),
        })
        return true
    end
    if sel == 2 then
        if not me:has_items("영력구슬", 1) then
            me:dialog(npc, text('SCRIPT_NPC_475_B4149C7A', id2item(14237):name()), { prev = false, next = false })
            return true
        end
        if not me:has_items("고균의영검", 1) then
            me:dialog(npc, text('SCRIPT_NPC_475_27161EFC'), { prev = false, next = false })
            return true
        end
        if not run_dialogs(me, npc, {
                text('SCRIPT_NPC_475_9EC0540A'),
                text('SCRIPT_NPC_475_052BDC73'),
                text('SCRIPT_NPC_475_E326B27A'),
                text('SCRIPT_NPC_475_00B88CD4'),
            }) then
            return true
        end
        local code = me:exchange({ ['item'] = { ["영력구슬"] = 1, ["고균의영검"] = 1 } },
            { ['item'] = { ["진'고균의영검"] = 1 } }
        )
        if code == enum.exchange_result.LACK_COST then
            me:dialog(npc, text('SCRIPT_NPC_463_11DE086F'), { prev = false, next = false })
            return true
        elseif code == enum.exchange_result.LACK_CAPACITY then
            me:dialog(npc, text('SCRIPT_NPC_475_222438C6'), { prev = false, next = false })
            return true
        end
        if q_jingo then
            q_jingo:step(9)
        end
        run_dialogs(me, npc, {
            text('SCRIPT_NPC_475_C79B86CF'),
            text('SCRIPT_NPC_475_58781FF5'),
            text('SCRIPT_NPC_475_9344D6E2'),
        })
    end
    return true
end

local function handle_jingogyun_ge9(me, npc, q_jingo)
    local jingo_step = (q_jingo and q_jingo:step()) or 0
    if jingo_step < 9 then
        return false
    end
    run_dialogs(me, npc, {
        text('SCRIPT_NPC_475_7EEBA9EC'),
        text('SCRIPT_NPC_475_79237658', id2mob(1121):name()),
        text('SCRIPT_NPC_475_78E74BF1'),
    })
    return true
end

return {
    on_click = function(me, npc)
        local q_hwahwa = me:quest(quest.QUEST_HWAHWA)
        local q_jingo = me:quest(quest.QUEST_JINGOGYUN)
        local hwahwa_friend = (q_hwahwa and q_hwahwa:step() >= 1)

        if not hwahwa_friend then
            handle_hwahwa_not_friend(me, npc)
            return
        end

        if handle_jingogyun_lt1(me, npc, q_jingo) then
            return
        end
        if handle_jingogyun_3(me, npc, q_jingo) then
            return
        end
        if handle_jingogyun_4_to_8(me, npc, q_jingo) then
            return
        end
        if handle_jingogyun_ge9(me, npc, q_jingo) then
            return
        end

        me:dialog(npc, text('SCRIPT_NPC_119_C2CE1EEB'), { prev = false, next = false })
    end
}
