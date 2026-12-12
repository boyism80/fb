-- npc: 화화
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

local function in_hwahwa_time_window()
    local t = datetime()
    local hour = t and t.hour or 0
    local minute = t and t.minute or 0
    local allowed_hours = { [1] = true, [4] = true, [7] = true, [10] = true, [13] = true, [16] = true, [19] = true, [22] = true }
    return allowed_hours[hour] == true and minute >= 10 and minute <= 40
end

local function get_smile_count(me)
    local q = me:quest(quest.QUEST_HWAHWA_SMILE)
    if not q then
        return 0
    end
    return q:step() or 0
end

local function add_smile(me, delta)
    local q = me:quest(quest.QUEST_HWAHWA_SMILE)
    if not q then
        q = me:start_quest(quest.QUEST_HWAHWA_SMILE)
        if q == nil then
            return
        end
    end
    if q then
        q:step((q:step() or 0) + delta)
        me:push_achievement(55, text('SCRIPT_NPC_126_B5E5503E', tostring(q:step())), 7, 1)
    end
end

local function handle_jingogyun_4(me, npc, q_jingo)
    if not q_jingo or q_jingo:step() ~= 4 then
        return false
    end
    local sel, btn = me:list(npc, text('SCRIPT_NPC_126_7A836169'), {
        text('SCRIPT_NPC_126_AB0207C4'),
        text('SCRIPT_NPC_126_5695B908'),
    }, { prev = false })
    if btn == DIALOG_RESULT.QUIT then
        return true
    end
    if sel == 1 or sel == 2 then
        run_dialogs(me, npc, {
            text('SCRIPT_NPC_126_8D15D595'),
            text('SCRIPT_NPC_126_3DF5DDF6'),
            text('SCRIPT_NPC_126_9C6B0695'),
            text('SCRIPT_NPC_126_AE50CA07'),
        })
        q_jingo:step(5)
    end
    return true
end

local function handle_jingogyun_2(me, npc, q_jingo)
    if not q_jingo or q_jingo:step() ~= 2 then
        return false
    end
    local sel, btn = me:list(npc, text('SCRIPT_NPC_126_CF006549'), {
        text('SCRIPT_NPC_126_72AC82A8'),
        text('SCRIPT_NPC_126_5DC916B1'),
        text('SCRIPT_NPC_126_F134D67E'),
    }, { prev = false })
    if btn == DIALOG_RESULT.QUIT then
        return true
    end
    if sel == 1 then
        local reward = nil
        if math.random(1, 1000) < 12 then
            reward = { ['item'] = { ["탄생의씨앗"] = 1 } }
        end
        local code = me:exchange({ ['item'] = { ["해바라기씨"] = 1 } }, reward)
        if code == enum.exchange_result.LACK_COST then
            me:dialog(npc, text('SCRIPT_NPC_126_E2E80164'), { prev = false, next = false })
            return true
        end
        if code == enum.exchange_result.LACK_CAPACITY then
            me:dialog(npc, text('SCRIPT_NPC_126_731DD0D1'), { prev = false, next = false })
            return true
        end
        if reward == nil then
            local msgs = {
                text('SCRIPT_NPC_126_924C0A74'),
                text('SCRIPT_NPC_126_7389168E'),
                text('SCRIPT_NPC_126_8F0A0A06'),
                text('SCRIPT_NPC_126_2C758E61'),
                text('SCRIPT_NPC_126_310B80CC'),
            }
            me:dialog(npc, msgs[math.random(1, #msgs)], { prev = false, next = false })
        else
            me:dialog(npc, text('SCRIPT_NPC_126_3CE98DA6'), { prev = false, next = false })
        end
        return true
    end
    if sel == 2 then
        run_dialogs(me, npc, {
            "음. 폭염왕은 부하 거미들을 시켜서 해바라기씨를 모으고 있어.",
            "인성초들은 선택받은 해바라기 씨에서 태어나거든. 폭염왕은 그렇게",
            "모든 해바라기 씨에서 인성초들을 태어나게 만든 다음 바로 자기 부하로 만들고 있어.",
        })
        return true
    end
    if sel == 3 then
        me:dialog(npc, text('SCRIPT_NPC_126_33AEAF5F'), { prev = false, next = false })
        return true
    end
    return true
end

local function do_frolic(me, npc)
    local sel, btn = me:list(npc, text('SCRIPT_NPC_126_28EA4B0B'), {
        text('SCRIPT_NPC_126_3F7F963F'),
        text('SCRIPT_NPC_126_CEC5F387'),
        text('SCRIPT_NPC_126_F45AE10F'),
    }, { prev = false })
    if btn == DIALOG_RESULT.QUIT then
        return
    end
    if sel == 1 then
        if me:has_items("비장의도시락", 1) and me:rmitem("비장의도시락", 1, ITEM_DELETE_TYPE.GIVE) then
            add_smile(me, 40)
            run_dialogs(me, npc, {
                text('SCRIPT_NPC_126_68AE617C'),
                text('SCRIPT_NPC_126_72CF4C9F'),
                text('SCRIPT_NPC_126_87CBDEC9'),
            })
        else
            me:dialog(npc, text('SCRIPT_NPC_126_981BD84D'), { prev = false, next = false })
        end
        return
    end
    if sel == 2 then
        local btn = me:dialog(npc, text('SCRIPT_NPC_126_DCA17082'), { prev = false, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        local s2, b2 = me:list(npc, text('SCRIPT_NPC_126_6288DAD6'), {
            text('SCRIPT_NPC_126_04F9722C'),
            text('SCRIPT_NPC_126_41D414C1'),
            text('SCRIPT_NPC_126_CDE09827'),
        }, { prev = false })
        if b2 == DIALOG_RESULT.QUIT then
            return
        end
        if s2 ~= nil and s2 >= 1 and s2 <= 3 then
            if math.random(1, 100) > 5 then
                if math.random(1, 2) == 1 then
                    me:dialog(npc, text('SCRIPT_NPC_126_66D76D1B'),
                        { prev = false, next = false })
                else
                    me:dialog(npc, text('SCRIPT_NPC_126_3046221C'), { prev = false, next = false })
                end
            else
                add_smile(me, 1)
                if math.random(1, 2) == 1 then
                    run_dialogs(me, npc, {
                        text('SCRIPT_NPC_126_647D2DAF'),
                        text('SCRIPT_NPC_126_28F12B8F'),
                    })
                else
                    run_dialogs(me, npc, {
                        "와~ 내가 이겼다. 헤헤헤헷\n\n엉덩이가 씰룩거리네. 하하하하. 너무 웃겨!",
                        "음, 그것봐 내가 이긴다고 했잖아. 음, 재미있었어. 또 놀자!",
                    })
                end
            end
        end
        return
    end
    if sel == 3 then
        local r = math.random(1, 1000)
        if r <= 2 then
            run_dialogs(me, npc, {
                "와, 돌순이 이야기보다 재미있을거같아! 이야기해줘!",
                "우와, 정말 신기하다! 그거 진짜야? 정말이야?",
                "와, 정말 재미있었어. 살아있으면 그런 이야기도 들을 수 있는거구나! 또 놀자!",
            })
            add_smile(me, 3)
        elseif r <= 15 then
            me:dialog(npc, text('SCRIPT_NPC_126_0DF4239B'), { prev = false, next = false })
            add_smile(me, 2)
        else
            local msgs = {
                "그건 전에 돌순이에게 들었던 이야기인데?",
                "별루 재미없다...",
                "에이, 벌써 다 아는 이야기네...시시해.",
            }
            me:dialog(npc, msgs[math.random(1, #msgs)], { prev = false, next = false })
        end
    end
end

return {
    on_click = function(me, npc)
        local x, y = me:position()
        if (x and x > 20) or (y and (y < 75 or y > 94)) then
            me:dialog(npc, text('SCRIPT_NPC_126_A7C6A1C8'), { prev = false, next = false })
            return
        end


        if not in_hwahwa_time_window() then
            me:dialog(npc, text('SCRIPT_NPC_126_1441987C'),
                { prev = false, next = false })
            return
        end

        local q_hwahwa = me:quest(quest.QUEST_HWAHWA)
        local q_jingo = me:quest(quest.QUEST_JINGOGYUN)
        local jingo_step = (q_jingo and q_jingo:step()) or 0
        local hwahwa_friend = (q_hwahwa and q_hwahwa:step() >= 1)
        local smile = get_smile_count(me)

        if handle_jingogyun_4(me, npc, q_jingo) then
            return
        end
        if handle_jingogyun_2(me, npc, q_jingo) then
            return
        end

        if hwahwa_friend then
            if jingo_step < 9 and not me:has_items("고균의영검", 1) and not me:has_items("진'고균의영검", 1) then
                if me:mkitem("고균의영검", 1) == nil then
                    me:dialog(npc, text('SCRIPT_NPC_126_35B1EBEE'), { prev = false, next = false })
                    return
                end
                me:dialog(npc, text('SCRIPT_NPC_126_BF3B173F'), { prev = false, next = false })
                return
            end
            me:dialog(npc, me:name() .. ", 잘 지내?", { prev = false, next = false })
            return
        end

        if smile >= 1500 then
            local btn = me:dialog(npc, text('SCRIPT_NPC_126_BDA2406B'), { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            local sel, btn = me:list(npc, me:name() .. "!!\n우리 친구하자! 어때?", {
                text('SCRIPT_NPC_126_3D785F31'),
                text('SCRIPT_NPC_126_E43E4957'),
            }, { prev = false })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            if sel == 1 then
                if me:mkitem("고균의영검", 1) == nil then
                    me:dialog(npc, text('SCRIPT_NPC_126_35B1EBEE'), { prev = false, next = false })
                    return
                end
                local q = (not q_hwahwa) and me:start_quest(quest.QUEST_HWAHWA) or me:quest(quest.QUEST_HWAHWA)
                if q == nil then
                    return
                end
                q:step(1)
                me:dialog(npc, text('SCRIPT_NPC_126_C85BDB2D'), { prev = false, next = false })
                return
            end
            if sel == 2 then
                local q = me:quest(quest.QUEST_HWAHWA_SMILE)
                if q and q:step() > 0 then
                    q:step(math.max(0, (q:step() or 0) - 50))
                end
                me:dialog(npc, text('SCRIPT_NPC_126_0EA404CB'), { prev = false, next = false })
                return
            end
        end

        if smile > 0 then
            do_frolic(me, npc)
            return
        end

        if me:has_items("비장의도시락", 1) then
            if not run_dialogs(me, npc, {
                    text('SCRIPT_NPC_126_737B017C'),
                    text('SCRIPT_NPC_126_EBDBECF0'),
                }) then
                return
            end
            local sel, btn = me:list(npc, text('SCRIPT_NPC_126_FB4579AD'), {
                text('SCRIPT_NPC_126_A2A61570'),
                text('SCRIPT_NPC_126_53EF4BF3'),
            }, { prev = false })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            if sel == 1 then
                if not run_dialogs(me, npc, {
                        text('SCRIPT_NPC_126_A802D456'),
                        text('SCRIPT_NPC_126_CB707110'),
                        text('SCRIPT_NPC_126_83374A80'),
                    }) then
                    return
                end
                local sel2, btn2 = me:list(npc, text('SCRIPT_NPC_126_2EA4D4D9'), {
                    text('SCRIPT_NPC_126_7E42D639'),
                    text('SCRIPT_NPC_126_1B9EFC90'),
                }, { prev = false })
                if btn2 == DIALOG_RESULT.QUIT then
                    return
                end
                if sel2 == 1 or sel2 == 2 then
                    do_frolic(me, npc)
                end
                return
            end
            if sel == 2 then
                me:dialog(npc, text('SCRIPT_NPC_126_1BF2DF6F'), { prev = false, next = false })
                return
            end
            return
        end

        me:dialog(npc, text('SCRIPT_NPC_126_5BAFDC3D'),
            { prev = false, next = false })
    end
}
