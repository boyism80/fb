-- npc: 오선릉
local quest = require('lib.quest')
local enum = require('lib.enum')
local festival = require('lib.festival')

local OSEONREUNG_REWARDS = { "티라노의알", "유리의장미", "유리의거울", "유리의팔찌", "유리의빗", "유리의안경" }
local ACHIEVEMENT_OSEONREUNG = 56
local ACHIEVEMENT_SEOTDAL = 562

local OUTGOING = { '곶감', '김장김치', '말린생선' }

local function has_catch_jar(me)
    for i = 0, 10 do
        if me:has_items(text('SCRIPT_LIB_BUTTERFLY_JAR_2303E4B9', i), 1) then
            return true
        end
    end
    return false
end

local function grant_missing_outgoing(me)
    local to_give = {}
    for _, name in ipairs(OUTGOING) do
        if not me:has_items(name, 1) then
            to_give[name] = 1
        end
    end
    if next(to_give) == nil then
        return true, false
    end
    if me:mkitem(to_give) == nil then
        return false, true
    end
    return true, true
end

local function run_samjit(me, npc)
    local sel, list_btn = me:list(npc, text('SCRIPT_NPC_362_F8E33B0C'), {
        text('SCRIPT_NPC_362_00FF9347'),
        text('SCRIPT_NPC_362_1A19FF89'),
    }, { prev = false })
    if list_btn == DIALOG_RESULT.QUIT then
        return
    end
    if sel == nil then
        return
    end

    if sel == 1 then
        if has_catch_jar(me) then
            me:dialog(npc, text('SCRIPT_NPC_362_B8CE9DFC'), { prev = false, next = false })
            return
        end

        local btn = me:dialog(npc, text('SCRIPT_NPC_362_E296DA4C'), { prev = false, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        btn = me:dialog(npc, text('SCRIPT_NPC_362_D81C9DA7'),
            { prev = false, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        btn = me:dialog(npc, text('SCRIPT_NPC_362_B5D40D28'), { prev = false, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end

        local gift = { ["채집통 [0 마리]"] = 1 }
        if not me:has_items("나비채", 1) then
            gift["나비채"] = 1
        end
        if me:mkitem(gift) == nil then
            me:dialog(npc, text('SCRIPT_LIB_YUDU_GOSA_B60DD3DF'), { prev = false, next = false })
        end
        return
    end

    if sel == 2 then
        if not me:has_items("맛있는화면", 1) then
            me:dialog(npc, text('SCRIPT_NPC_362_8A5470F8'), { prev = false, next = false })
            return
        end

        local code = me:exchange({ ['item'] = { ["맛있는화면"] = 1 } },
            { ['item'] = { ["버들피리"] = 1 } }
        )
        if code == enum.exchange_result.LACK_COST then
            me:dialog(npc, text('SCRIPT_NPC_362_8A5470F8'), { prev = false, next = false })
            return
        end
        if code == enum.exchange_result.LACK_CAPACITY then
            me:dialog(npc, text('SCRIPT_NPC_362_4B03CE67'), { prev = false, next = false })
            return
        end

        local btn = me:dialog(npc, text('SCRIPT_NPC_362_6AFBE837'), { prev = false, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        me:dialog(npc, text('SCRIPT_NPC_362_64AAEBA0'), { prev = false, next = false })
    end
end

local function run_junghwa(me, npc)
    local q = quest.get_annual(me, quest.QUEST_BAEK_MONGYEON)
    if q == nil or q:step() < 1 then
        me:dialog(npc, text('SCRIPT_NPC_119_C2CE1EEB'), { prev = false, next = false })
        return
    end

    if q:progress() >= 1 then
        if me:has_items("제기", 1) then
            me:dialog(npc, text('SCRIPT_NPC_119_C2CE1EEB'), { prev = false, next = false })
            return
        end
        local button = me:dialog(npc, text('SCRIPT_NPC_362_14ABFBB3'),
            { prev = false, next = true })
        if button == DIALOG_RESULT.QUIT then
            return
        end
        button = me:dialog(npc, text('SCRIPT_NPC_362_7CD7727C'),
            { prev = false, next = true })
        if button == DIALOG_RESULT.QUIT then
            return
        end
        button = me:dialog(npc, text('SCRIPT_NPC_362_A2187D90'), { prev = false, next = true })
        if button == DIALOG_RESULT.QUIT then
            return
        end
        button = me:dialog(npc, text('SCRIPT_NPC_362_E518CEF1'), { prev = false, next = true })
        if button == DIALOG_RESULT.QUIT then
            return
        end
        if me:mkitem("제기", 1) == nil then
            me:dialog(npc, text('SCRIPT_LIB_NPC_1AE7A49E', text('SCRIPT_NPC_362_B1546989')), { prev = false, next = false })
        end
        return
    end

    if me:has_items("연", 1) and me:has_items("깨진김장독", 1) and me:has_items("찌그러진냄비", 1) and me:has_items("널", 1) and me:has_items("실패", 1) then
        local reward_name = OSEONREUNG_REWARDS[math.random(1, 6)]
        local button = me:dialog(npc,
            text('SCRIPT_NPC_362_2AFCFD62', reward_name),
            { prev = false, next = true })
        if button == DIALOG_RESULT.QUIT then
            return
        end
        local cost = { ['item'] = { ["연"] = 1, ["실패"] = 1, ["깨진김장독"] = 1, ["찌그러진냄비"] = 1, ["널"] = 1 } }
        local reward = { ['item'] = { [reward_name] = 1 } }
        local code = me:exchange(cost, reward)
        if code == enum.exchange_result.LACK_COST then
            return
        end
        if code == enum.exchange_result.LACK_CAPACITY then
            me:dialog(npc, text('SCRIPT_NPC_362_643D6CE1', reward_name),
                { prev = false, next = false })
            return
        end
        q:progress(1)
        me:push_achievement(ACHIEVEMENT_OSEONREUNG, text('SCRIPT_NPC_362_3CF40EDE'), 7, 4)
        return
    end

    if me:has_items("제기", 1) then
        me:dialog(npc, text('SCRIPT_NPC_119_C2CE1EEB'), { prev = false, next = false })
        return
    end

    local button = me:dialog(npc, text('SCRIPT_NPC_362_14ABFBB3'),
        { prev = false, next = true })
    if button == DIALOG_RESULT.QUIT then
        return
    end
    button = me:dialog(npc, text('SCRIPT_NPC_362_7CD7727C'),
        { prev = false, next = true })
    if button == DIALOG_RESULT.QUIT then
        return
    end
    button = me:dialog(npc, text('SCRIPT_NPC_362_A2187D90'), { prev = false, next = true })
    if button == DIALOG_RESULT.QUIT then
        return
    end
    button = me:dialog(npc, text('SCRIPT_NPC_362_E518CEF1'), { prev = false, next = true })
    if button == DIALOG_RESULT.QUIT then
        return
    end
    if me:mkitem("제기", 1) == nil then
        me:dialog(npc, text('SCRIPT_LIB_NPC_1AE7A49E', text('SCRIPT_NPC_362_B1546989')), { prev = false, next = false })
    end
end

local function run_seotdal(me, npc)
    local q = quest.get_annual(me, quest.QUEST_SEOTDAL_GIFTS)
    if q ~= nil and q:completed() then
        me:dialog(npc, text('SCRIPT_NPC_362_A91B23DE'), { prev = false, next = false })
        return
    end

    if q ~= nil and q:step() >= 1 then
        local w, d, b = festival.seotdal_flags(q)
        local options = { "선물을 다시 주세요." }
        if w == 1 and d == 1 and b == 1 then
            table.insert(options, 1, "선물을 다 전해줬어요.")
        end

        local sel, list_btn = me:list(npc, text('SCRIPT_NPC_362_883557E4'), options, { prev = false })
        if list_btn == DIALOG_RESULT.QUIT or sel == nil then
            return
        end

        local choice = options[sel]
        if choice == "선물을 다 전해줬어요." then
            if not me:has_items('귤', 1) or not me:has_items('제기', 1) then
                me:dialog(npc, text('SCRIPT_NPC_362_11266613'), { prev = false, next = false })
                return
            end

            local code = me:exchange({ ['item'] = { ['귤'] = 1, ['제기'] = 1 } },
                { ['item'] = { ['복조리'] = 1 } }
            )
            if code == enum.exchange_result.LACK_COST then
                me:dialog(npc, text('SCRIPT_NPC_362_63268B8F'), { prev = false, next = false })
                return
            end
            if code == enum.exchange_result.LACK_CAPACITY then
                me:dialog(npc, text('SCRIPT_NPC_362_E90B38EC'), { prev = false, next = false })
                return
            end

            q:complete()
            festival.mark_completed_year(q)
            me:push_achievement(ACHIEVEMENT_SEOTDAL, text('SCRIPT_NPC_362_0B4F6FD7'), 7, 1)
            me:dialog(npc, text('SCRIPT_NPC_362_677E3922'), { prev = false, next = false })
            return
        end

        -- Re-grant missing outgoing gifts (edible / lost).
        local ok, given = grant_missing_outgoing(me)
        if not ok then
            me:dialog(npc, text('SCRIPT_NPC_362_F61E8A08'), { prev = false, next = false })
            return
        end
        if not given then
            me:dialog(npc, text('SCRIPT_NPC_362_11171E7C'),
                { prev = false, next = false })
            return
        end
        me:dialog(npc, text('SCRIPT_NPC_362_CF92CFCE'), { prev = false, next = false })
        return
    end

    local btn = me:dialog(npc, text('SCRIPT_NPC_362_743D1137'), { prev = false, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return
    end
    btn = me:dialog(npc, text('SCRIPT_NPC_362_275CB0B8'), { prev = false, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return
    end
    btn = me:dialog(npc, text('SCRIPT_NPC_362_B244B5E6'), { prev = false, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return
    end

    local sel, list_btn = me:list(npc, text('SCRIPT_NPC_362_77675ECC'), {
        text('SCRIPT_NPC_362_148A50B6'),
    }, { prev = false })
    if list_btn == DIALOG_RESULT.QUIT or sel ~= 1 then
        return
    end

    q = me:start_quest(quest.QUEST_SEOTDAL_GIFTS)
    if q == nil then
        me:dialog(npc, text('SCRIPT_LIB_COMMAND_DA988D5F'), { prev = false, next = false })
        return
    end
    q:step(1)
    festival.set_seotdal_flags(q, 0, 0, 0)

    if me:mkitem({ ['곶감'] = 1, ['김장김치'] = 1, ['말린생선'] = 1 }) == nil then
        me:dialog(npc, text('SCRIPT_NPC_362_F61E8A08'), { prev = false, next = false })
        return
    end

    me:dialog(npc, text('SCRIPT_NPC_362_27EB5A8D'), { prev = false, next = false })
end

return {
    on_click = function(me, npc)
        local button = me:dialog(npc, text('SCRIPT_NPC_362_3D44A28C'), { prev = false, next = false })
        if button == DIALOG_RESULT.QUIT then
            return
        end

        if festival.is('섣달') then
            run_seotdal(me, npc)
        elseif festival.is('삼짇날') then
            run_samjit(me, npc)
        elseif festival.is('중화절') then
            run_junghwa(me, npc)
        else
            me:dialog(npc, text('SCRIPT_NPC_119_C2CE1EEB'), { prev = false, next = false })
        end
    end
}
