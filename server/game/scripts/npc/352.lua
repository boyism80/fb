-- npc: 촌장부인
local quest = require('lib.quest')
local enum = require('lib.enum')
local festival = require('lib.festival')
local function run_junghwa(me, npc)
    if not festival.is('중화절') then
        return false
    end
    local q = quest.get_annual(me, quest.QUEST_BAEK_MONGYEON)
    if q == nil or q:step() < 1 then
        return false
    end
    if me:has_items("벌레쫓는부적", 2) then
        return false
    end
    local btn = me:dialog(npc, text('SCRIPT_NPC_352_203827F6'), { prev = false, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return true
    end
    btn = me:dialog(npc, text('SCRIPT_NPC_352_C0D869D7'),
        { prev = false, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return true
    end
    btn = me:dialog(npc, text('SCRIPT_NPC_352_357EBEF9'), { prev = false, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return true
    end
    if me:mkitem("벌레쫓는부적", 1) == nil then
        me:dialog(npc, text('SCRIPT_LIB_NPC_1AE7A49E', id2item(12428):name()), { prev = false, next = false })
    end
    return true
end

local function run_seokka(me, npc)
    if not festival.is('석가탄신일') then
        return false
    end
    if me:has_items("색비단", 1) then
        me:dialog(npc, text('SCRIPT_NPC_352_C35FE2FC', id2item(12433):name()), { prev = false, next = false })
        return true
    end
    local btn = me:dialog(npc, text('SCRIPT_NPC_352_6255F3FF', id2item(12433):name()), { prev = false, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return true
    end
    btn = me:dialog(npc, text('SCRIPT_NPC_352_D87D6D33'), { prev = false, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return true
    end
    me:mkitem("색비단", 1)
    return true
end

local function run_dano(me, npc)
    if not festival.is('단오') then
        return false
    end
    local btn = me:dialog(npc, text('SCRIPT_NPC_352_E6CF8970'), { prev = false, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return true
    end
    btn = me:dialog(npc, text('SCRIPT_NPC_352_8FEC2C20'), { prev = false, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return true
    end
    local sel, list_btn = me:list(npc, text('SCRIPT_NPC_352_0D756388'), { text('SCRIPT_NPC_352_012B0F3F'), text('SCRIPT_NPC_352_39AC1373') }, { prev = false })
    if list_btn == DIALOG_RESULT.QUIT then
        return true
    end
    if sel == 2 then
        me:dialog(npc, text('SCRIPT_NPC_352_A107AD34'), { prev = false, next = false })
        return true
    end
    if sel ~= 1 then
        return true
    end
    local code = me:exchange({ ['money'] = 100 },
        { ['item'] = { ["창포"] = 1 } }
    )
    if code == enum.exchange_result.LACK_COST then
        me:dialog(npc, text('SCRIPT_NPC_352_4BD15226'), { prev = false, next = false })
        return true
    end
    if code == enum.exchange_result.LACK_CAPACITY then
        me:dialog(npc, text('SCRIPT_NPC_352_0498A81C'), { prev = false, next = false })
        return true
    end
    me:dialog(npc, text('SCRIPT_NPC_352_C8B85047'), { prev = false, next = false })
    return true
end

local function run_yudu(me, npc)
    if not festival.is('유두') then
        return false
    end

    local btn = me:dialog(npc, text('SCRIPT_NPC_352_AFF20484', id2item(21003):name(), id2item(21004):name(), id2item(21005):name()), { prev = false, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return true
    end
    btn = me:dialog(npc, text('SCRIPT_NPC_352_CBA11746', id2item(21003):name(), id2item(21004):name(), id2item(21005):name()), { prev = false, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return true
    end

    local sel, list_btn = me:list(npc, text('SCRIPT_NPC_352_6BED16BE'), {
        text('SCRIPT_NPC_352_59BDD7A7'),
        text('SCRIPT_NPC_352_AB4DAD57'),
    }, { prev = false })
    if list_btn == DIALOG_RESULT.QUIT then
        return true
    end
    if sel ~= 1 then
        return true
    end

    local code = me:exchange({ ['item'] = { ["벼"] = 1, ["콩"] = 1, ["조"] = 1 } },
        { ['item'] = { ["유두벼"] = 1, ["유두콩"] = 1, ["유두조"] = 1 } }
    )
    if code == enum.exchange_result.LACK_COST then
        me:dialog(npc, text('SCRIPT_NPC_352_058F9BE5'), { prev = false, next = false })
        return true
    end
    if code == enum.exchange_result.LACK_CAPACITY then
        me:dialog(npc, text('SCRIPT_NPC_352_1446AA17'), { prev = false, next = false })
        return true
    end
    me:dialog(npc, text('SCRIPT_NPC_352_A81C2817'), { prev = false, next = false })
    return true
end

local function run_chilseok(me, npc)
    if not festival.is('칠석') then
        return false
    end
    local edible_pumpkin_name = id2item(12411):name()
    local sel, list_btn = me:list(npc, text('SCRIPT_NPC_352_CE3F1D93'), { text('SCRIPT_NPC_352_2165C119'), text('SCRIPT_NPC_352_A9DE55DC', edible_pumpkin_name) }, { prev = false })
    if list_btn == DIALOG_RESULT.QUIT then
        return true
    end
    if sel == nil then
        return true
    end
    if sel == 1 then
        local btn = me:dialog(npc, text('SCRIPT_NPC_352_47B066B6'), { prev = false, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return true
        end
        btn = me:dialog(npc, text('SCRIPT_NPC_352_CE1711EF'), { prev = false, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return true
        end
        me:mkitem("그물", 1)
        return true
    end
    local btn = me:dialog(npc, text('SCRIPT_NPC_352_931896EF', edible_pumpkin_name, edible_pumpkin_name), { prev = false, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return true
    end
    btn = me:dialog(npc, text('SCRIPT_NPC_352_89C14BC5', edible_pumpkin_name), { prev = false, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return true
    end
    me:mkitem("식용호박", 1)
    return true
end

local function run_chuseok(me, npc)
    if not festival.is('추석') then
        return false
    end
    local q = quest.get_annual(me, quest.QUEST_BAEKRIHYANG)
    local edible_pumpkin_name = id2item(12411):name()
    local sel, list_btn = me:list(npc, text('SCRIPT_NPC_352_CE3F1D93'), { text('SCRIPT_NPC_352_63489351'), text('SCRIPT_NPC_352_CB0D6485', edible_pumpkin_name) }, { prev = false })
    if list_btn == DIALOG_RESULT.QUIT then
        return true
    end
    if sel == nil then
        return true
    end
    if sel == 1 then
        local btn = me:dialog(npc, text('SCRIPT_NPC_352_9C7023B2'), { prev = false, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return true
        end
        if q == nil or q:step() < 1 or q:progress() < 1 then
            me:dialog(npc, text('SCRIPT_NPC_352_CBCAF0FF'), { prev = false, next = false })
            return true
        end
        local given = quest.get_annual(me, quest.QUEST_CHUSEOK_OLGESIMNI)
        local olgesimni_name = id2item(12412):name()
        if given ~= nil and given:completed() then
            me:dialog(npc, text('SCRIPT_NPC_352_095CA833', olgesimni_name), { prev = false, next = false })
            return true
        end
        local btn = me:dialog(npc, text('SCRIPT_NPC_352_F284E534', olgesimni_name, olgesimni_name),
            { prev = false, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return true
        end
        if not festival.is('추석') then
            return true
        end
        given = quest.get_annual(me, quest.QUEST_CHUSEOK_OLGESIMNI)
        if given ~= nil and given:completed() then
            return true
        end
        if me:mkitem("올게심니", 1) == nil then
            me:dialog(npc, text('SCRIPT_NPC_352_51EBE817', olgesimni_name), { prev = false, next = false })
            return true
        end
        if given == nil then
            given = me:start_quest(quest.QUEST_CHUSEOK_OLGESIMNI)
        end
        if given ~= nil then
            given:complete()
            festival.mark_completed_year(given)
        end
        q:progress(0)
        return true
    end
    local btn = me:dialog(npc, text('SCRIPT_NPC_352_A4D7FC80', edible_pumpkin_name, edible_pumpkin_name), { prev = false, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return true
    end
    me:mkitem("식용호박", 1)
    me:dialog(npc, text('SCRIPT_NPC_352_89C14BC5', edible_pumpkin_name), { prev = false, next = false })
    return true
end

local function run_jungyang(me, npc)
    if not festival.is('중양절') then
        return false
    end

    local btn = me:dialog(npc, text('SCRIPT_NPC_352_2DBC8B1D'), { prev = false, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return true
    end

    local t = datetime()
    local day_key = 0
    if t ~= nil then
        day_key = (t.year or 0) * 10000 + (t.month or 0) * 100 + (t.day or 0)
    end

    local q = quest.get_annual(me, quest.QUEST_JUNGYANG_GUKHWA)
    local given = 0
    local last_day = 0
    if q ~= nil then
        local a, b = string.match(festival.payload(q), "^(%d+):(%d+)$")
        last_day = tonumber(a) or 0
        given = tonumber(b) or 0
        if last_day ~= day_key then
            given = 0
        end
    end

    if given >= 10 then
        me:dialog(npc, text('SCRIPT_NPC_352_BEE75DB4'), { prev = false, next = false })
        return true
    end

    if me:mkitem("국화", 1) == nil then
        me:dialog(npc, text('SCRIPT_NPC_352_BBE92F79'), { prev = false, next = false })
        return true
    end

    given = given + 1
    if q == nil then
        q = me:start_quest(quest.QUEST_JUNGYANG_GUKHWA)
    end
    if q ~= nil then
        festival.save_payload(q, string.format("%d:%d", day_key, given))
    end

    me:dialog(npc, text('SCRIPT_NPC_352_54C631ED'), { prev = false, next = false })
    return true
end

local function run_seotdal(me, npc)
    if not festival.is('섣달') then
        return false
    end

    local q = quest.get_annual(me, quest.QUEST_SEOTDAL_GIFTS)
    if q == nil or q:step() < 1 or q:completed() then
        return false
    end

    local w, d, b = festival.seotdal_flags(q)
    if w == 1 then
        me:dialog(npc, text('SCRIPT_NPC_352_AD617F36'), { prev = false, next = false })
        return true
    end

    if not me:has_items('김장김치', 1) then
        return false
    end

    local btn = me:dialog(npc, text('SCRIPT_NPC_352_88A77907'), { prev = false, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return true
    end
    btn = me:dialog(npc, text('SCRIPT_NPC_352_257CBAED'), { prev = false, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return true
    end

    local code = me:exchange({ ['item'] = { ['김장김치'] = 1 } },
        { ['item'] = { ['제기'] = 1 } }
    )
    if code == enum.exchange_result.LACK_COST then
        me:dialog(npc, text('SCRIPT_NPC_352_8CFECA92'), { prev = false, next = false })
        return true
    end
    if code == enum.exchange_result.LACK_CAPACITY then
        me:dialog(npc, text('SCRIPT_NPC_352_6C23A242'), { prev = false, next = false })
        return true
    end

    festival.set_seotdal_flags(q, 1, d, b)
    me:dialog(npc, text('SCRIPT_NPC_352_1D83E713'), { prev = false, next = false })
    return true
end

local function run_kimjang(me, npc)
    if not me:has_items('파김치', 1) then
        return false
    end

    local q = quest.get_annual(me, quest.QUEST_KIMJANG)
    if q ~= nil and q:completed() then
        return false
    end

    -- yeondailyy screenshots
    local btn = me:dialog(npc, text('SCRIPT_NPC_352_DFE272A7', id2item(60070):name()), { prev = false, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return true
    end

    local sel, list_btn = me:list(npc, text('SCRIPT_NPC_352_5232873C', id2item(60070):name()), {
        text('SCRIPT_NPC_352_9C2FDEBE'),
        text('SCRIPT_NPC_352_395A3F96'),
    }, { prev = false })
    if list_btn == DIALOG_RESULT.QUIT or sel == nil then
        return true
    end
    if sel ~= 1 then
        return true
    end

    local code = me:exchange({ ['item'] = { ['파김치'] = 1 } },
        { ['item'] = { ['고사반'] = 1 } }
    )
    if code == enum.exchange_result.LACK_COST or code == enum.exchange_result.LACK_CAPACITY then
        return true
    end

    if q == nil then
        q = me:start_quest(quest.QUEST_KIMJANG)
    end
    if q ~= nil then
        q:complete()
        festival.mark_completed_year(q)
    end

    btn = me:dialog(npc, text('SCRIPT_NPC_352_902A5CAE'), { prev = false, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return true
    end
    local gosaban_name = id2item(60071):name()
    btn = me:dialog(npc, text('SCRIPT_NPC_352_025B1141', gosaban_name, gosaban_name, id2item(14221):name()), { prev = false, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return true
    end
    me:dialog(npc, text('SCRIPT_NPC_352_3A950031', gosaban_name), { prev = false, next = false })
    return true
end

return {
    on_click = function(me, npc)
        local btn = me:dialog(npc, text('SCRIPT_NPC_352_F46130ED'), { prev = false, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end

        if run_junghwa(me, npc) then
            return
        end
        if run_seokka(me, npc) then
            return
        end
        if run_dano(me, npc) then
            return
        end
        if run_yudu(me, npc) then
            return
        end
        if run_chilseok(me, npc) then
            return
        end
        if run_chuseok(me, npc) then
            return
        end
        if run_jungyang(me, npc) then
            return
        end
        if run_seotdal(me, npc) then
            return
        end
        if run_kimjang(me, npc) then
            return
        end
    end
}
