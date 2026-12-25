-- npc: 용왕
local quest = require('lib.quest')
local enum = require('lib.enum')

local ACHIEVEMENT_DRAGON_KING = 19

local function run_puffer_general_accept(me, npc)
    local min_level = 40
    if me:level() < min_level then
        me:dialog(npc, text('SCRIPT_NPC_75_4A9E2BA6'), { prev = false, next = false })
        return
    end
    local btn
    ::NPC_75_0001::
    local sel, list_btn = me:list(npc, text('SCRIPT_NPC_75_8FFF69CF'), { text('SCRIPT_NPC_75_73D03258'), text('SCRIPT_NPC_75_67CB6C56') },
        { prev = false })
    if list_btn == DIALOG_RESULT.QUIT then
        return
    end
    if sel == nil or sel ~= 1 then
        return
    end
    ::NPC_75_0002::
    btn = me:dialog(npc, text('SCRIPT_NPC_75_63027942'),
        { prev = true, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return
    end
    if btn == DIALOG_RESULT.PREV then
        goto NPC_75_0001
    end
    ::NPC_75_0003::
    btn = me:dialog(npc, text('SCRIPT_NPC_75_622D09C5', id2mob(1000):name()),
        { prev = true, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return
    end
    if btn == DIALOG_RESULT.PREV then
        goto NPC_75_0002
    end
    ::NPC_75_0004::
    btn = me:dialog(npc, text('SCRIPT_NPC_75_03FA1B1E', id2mob(1000):name()), { prev = true, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return
    end
    if btn == DIALOG_RESULT.PREV then
        goto NPC_75_0003
    end
    ::NPC_75_0005::
    local sel2, list_btn2 = me:list(npc, text('SCRIPT_NPC_75_DF543235', id2mob(1000):name()),
        { text('SCRIPT_NPC_75_C4904F83'), text('SCRIPT_NPC_75_964B3338') }, { prev = false })
    if list_btn2 == DIALOG_RESULT.QUIT then
        return
    end
    if sel2 == nil or sel2 ~= 1 then
        return
    end
    local q = me:start_quest(quest.QUEST_DRAGON_KING)
    if q == nil then
        return
    end
    q:step(1)
    me:push_achievement(ACHIEVEMENT_DRAGON_KING, text('SCRIPT_NPC_75_C3A7D0AA', id2mob(1000):name()), 7, 1)
    me:dialog(npc, text('SCRIPT_NPC_75_006AF0EC', id2mob(1000):name()), { prev = false, next = false })
end

local function run_puffer_general_complete(me, npc)
    local item_document = "태자전음문서"
    if not me:has_items(item_document, 1) then
        me:dialog(npc, text('SCRIPT_NPC_75_917BBF45', id2mob(1000):name()), { prev = false, next = false })
        return
    end
    local btn
    ::NPC_75_0006::
    btn = me:dialog(npc, text('SCRIPT_NPC_75_79FFC7B1'), { prev = false, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return
    end
    ::NPC_75_0007::
    btn = me:dialog(npc, text('SCRIPT_NPC_75_5A95C177'), { prev = true, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return
    end
    if btn == DIALOG_RESULT.PREV then
        goto NPC_75_0006
    end
    ::NPC_75_0008::
    local gift_sel, gift_btn = me:list(npc, text('SCRIPT_NPC_75_7F1B14CB'), { text('SCRIPT_NPC_75_CEF79EDD'), text('SCRIPT_NPC_75_E7F395AE'), text('SCRIPT_NPC_75_64CD4D72') },
        { prev = true })
    if gift_btn == DIALOG_RESULT.QUIT then
        return
    end
    if gift_btn == DIALOG_RESULT.PREV then
        goto NPC_75_0007
    end
    if gift_sel == nil or gift_sel < 1 or gift_sel > 3 then
        return
    end
    if not me:rmitem(item_document, 1, ITEM_DELETE_TYPE.GIVE) then
        return
    end
    if gift_sel == 1 then
        me:base_str(me:base_str() + 1)
    elseif gift_sel == 2 then
        me:base_int(me:base_int() + 1)
    else
        me:base_dex(me:base_dex() + 1)
    end
    local q = me:quest(quest.QUEST_DRAGON_KING)
    if q ~= nil then
        q:step(2)
        q:progress(0)
    end
    me:push_achievement(ACHIEVEMENT_DRAGON_KING, text('SCRIPT_NPC_75_1547B486', id2mob(1000):name()), 7, 1)
    me:dialog(npc, text('SCRIPT_NPC_75_CE137C98'), { prev = false, next = false })
end

local function run_crab_general_accept(me, npc)
    local min_level = 50
    if me:level() < min_level then
        me:dialog(npc, text('SCRIPT_NPC_75_4A9E2BA6'), { prev = false, next = false })
        return
    end
    local crab_general_name = id2mob(1081):name()
    local btn = me:dialog(npc, text('SCRIPT_NPC_75_0B261479', id2mob(1000):name(), crab_general_name), { prev = false, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return
    end
    local sel, list_btn = me:list(npc, text('SCRIPT_NPC_75_4543643D', crab_general_name, crab_general_name), { text('SCRIPT_NPC_159_EF989D90'), text('SCRIPT_NPC_75_B9A29057') },
        { prev = false })
    if list_btn == DIALOG_RESULT.QUIT or sel ~= 1 then
        return
    end
    local q = me:quest(quest.QUEST_DRAGON_KING)
    if q == nil then
        return
    end
    q:step(3)
    me:push_achievement(ACHIEVEMENT_DRAGON_KING, text('SCRIPT_NPC_75_C3A7D0AA', crab_general_name), 7, 1)
    ::NPC_75_0011::
    btn = me:dialog(npc, text('SCRIPT_NPC_75_09A24293', crab_general_name),
        { prev = false, next = true, wide = true })
    if btn == DIALOG_RESULT.QUIT then
        return
    end
    ::NPC_75_0012::
    btn = me:dialog(npc,
        text('SCRIPT_NPC_75_5D0D8F5A', crab_general_name, crab_general_name),
        { prev = true, next = false, wide = true })
    if btn == DIALOG_RESULT.QUIT then
        return
    end
    if btn == DIALOG_RESULT.PREV then
        goto NPC_75_0011
    end
end

local function run_crab_general_complete(me, npc)
    local q = me:quest(quest.QUEST_DRAGON_KING)
    if q == nil or q:progress() < 1 then
        me:dialog(npc, text('SCRIPT_NPC_75_D8FFAB7C', id2mob(1081):name()), { prev = false, next = false })
        return
    end
    if me:mkitem("산해진미", 1) == nil then
        me:dialog(npc, text('SCRIPT_NPC_75_511DD5A5'), { prev = false, next = false })
        return
    end
    q:step(4)
    q:progress(0)
    me:push_achievement(ACHIEVEMENT_DRAGON_KING, text('SCRIPT_NPC_75_1547B486', id2mob(1081):name()), 7, 1)
    local btn
    ::NPC_75_0013::
    btn = me:dialog(npc, text('SCRIPT_NPC_75_5ECB5921', id2item(3065):name()), { prev = false, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return
    end
    ::NPC_75_0014::
    btn = me:dialog(npc, text('SCRIPT_NPC_75_33585D16'), { prev = true, next = false })
    if btn == DIALOG_RESULT.QUIT then
        return
    end
    if btn == DIALOG_RESULT.PREV then
        goto NPC_75_0013
    end
end

local function run_octopus_general_accept(me, npc)
    local min_level = 60
    if me:level() < min_level then
        me:dialog(npc, text('SCRIPT_NPC_75_4A9E2BA6'), { prev = false, next = false })
        return
    end
    local btn = me:dialog(npc, text('SCRIPT_NPC_75_FD1455AD'),
        { prev = false, next = true, wide = true })
    if btn == DIALOG_RESULT.QUIT then
        return
    end
    local sel, list_btn = me:list(npc, text('SCRIPT_NPC_75_2E42D960', id2mob(1084):name()), { text('SCRIPT_NPC_75_4BDEF26B'), text('SCRIPT_NPC_75_BBF0E1C0') },
        { prev = false, wide = true })
    if list_btn == DIALOG_RESULT.QUIT or sel ~= 1 then
        return
    end
    local q = me:quest(quest.QUEST_DRAGON_KING)
    if q == nil then
        return
    end
    q:step(5)
    me:push_achievement(ACHIEVEMENT_DRAGON_KING, text('SCRIPT_NPC_75_F8F4E686', id2mob(1084):name()), 7, 1)
    me:dialog(npc, text('SCRIPT_NPC_75_3524E5C4', id2mob(1084):name()), { prev = false, next = false })
end

local function run_octopus_general_complete(me, npc)
    local octopus_general_name = id2mob(1084):name()
    if me:quest(quest.QUEST_DRAGON_KING) == nil or me:quest(quest.QUEST_DRAGON_KING):progress() < 1 then
        me:dialog(npc, text('SCRIPT_NPC_75_38232833', octopus_general_name), { prev = false, next = false })
        return
    end
    local q = me:quest(quest.QUEST_DRAGON_KING)
    local sel, list_btn = me:list(npc, text('SCRIPT_NPC_75_7FE835B9', octopus_general_name), { text('SCRIPT_NPC_75_75D76F44', octopus_general_name), text('SCRIPT_NPC_75_14C3F767') },
        { prev = false })
    if list_btn == DIALOG_RESULT.QUIT or sel < 1 or sel > 2 then
        return
    end
    ::NPC_75_0090::
    sel, list_btn = me:list(npc, text('SCRIPT_NPC_75_56CABE24'),
        { text('SCRIPT_NPC_75_260BEEE6'), text('SCRIPT_NPC_75_10DB9A42'), text('SCRIPT_NPC_75_F5D55FFD'), text('SCRIPT_NPC_75_3B394756', id2item(169):name()) }, { prev = false })
    if list_btn == DIALOG_RESULT.QUIT or sel < 1 or sel > 4 then
        return
    end
    ::NPC_75_0091::
    sel, list_btn = me:list(npc, text('SCRIPT_NPC_75_01FCAB22'), { "..." }, { prev = true })
    if list_btn == DIALOG_RESULT.QUIT then
        return
    end
    if list_btn == DIALOG_RESULT.PREV then
        goto NPC_75_0090
    end
    if sel ~= 1 then
        return
    end
    sel, list_btn = me:list(npc, text('SCRIPT_NPC_75_502EEBC3', id2item(169):name(), octopus_general_name), { text('SCRIPT_NPC_75_34ACE855') }, { prev = false })
    if list_btn == DIALOG_RESULT.QUIT or sel ~= 1 then
        return
    end
    if me:mkitem("다문창", 1) == nil then
        me:dialog(npc, text('SCRIPT_NPC_75_511DD5A5'), { prev = false, next = false })
        return
    end
    q:step(6)
    q:progress(0)
    me:push_achievement(ACHIEVEMENT_DRAGON_KING, text('SCRIPT_NPC_75_1547B486', octopus_general_name), 7, 1)
end

local SEAHORSE_SOLDIER_MAX = 500

local function run_seahorse_accept(me, npc)
    local min_level = 70
    if me:level() < min_level then
        me:dialog(npc, text('SCRIPT_NPC_75_4A9E2BA6'), { prev = false, next = false })
        return
    end
    local sel, list_btn = me:list(npc, text('SCRIPT_NPC_75_9DFB5403'), { text('SCRIPT_NPC_75_29A43BB9') }, { prev = false })
    if list_btn == DIALOG_RESULT.QUIT or sel ~= 1 then
        return
    end
    local btn = me:dialog(npc,
        text('SCRIPT_NPC_75_50203BC6'),
        { prev = false, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return
    end
    sel, list_btn = me:list(npc, text('SCRIPT_NPC_75_E5D0375C'), { text('SCRIPT_NPC_157_287AD66D'), text('SCRIPT_NPC_75_3DAD844E') }, { prev = false })
    if list_btn == DIALOG_RESULT.QUIT or sel ~= 1 then
        return
    end
    local q = me:quest(quest.QUEST_DRAGON_KING)
    if q == nil then
        return
    end
    q:step(7)
    q:progress(0)
    q:param("")
    me:push_achievement(ACHIEVEMENT_DRAGON_KING, text('SCRIPT_NPC_75_D54B0934', id2mob(1086):name()), 7, 1)
    ::NPC_75_0092::
    local btn = me:dialog(npc, text('SCRIPT_NPC_75_FDDDCD9E'), { prev = false, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return
    end
    ::NPC_75_0093::
    btn = me:dialog(npc, text('SCRIPT_NPC_75_16C8C516', id2mob(1086):name()),
        { prev = true, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return
    end
    if btn == DIALOG_RESULT.PREV then
        goto NPC_75_0092
    end
    ::NPC_75_0094::
    btn = me:dialog(npc, text('SCRIPT_NPC_75_2E97C939'), { prev = true, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return
    end
    if btn == DIALOG_RESULT.PREV then
        goto NPC_75_0093
    end
    btn = me:dialog(npc, text('SCRIPT_NPC_75_04875AA2', id2mob(1086):name()), { prev = true, next = false })
    if btn == DIALOG_RESULT.QUIT then
        return
    end
    if btn == DIALOG_RESULT.PREV then
        goto NPC_75_0094
    end
end

local function run_seahorse_complete(me, npc)
    local q = me:quest(quest.QUEST_DRAGON_KING)
    if q == nil then
        return
    end
    local king_killed = (q:param() == "1")
    local soldier_count = q:progress()
    local is_taoist = (me:class() == CLASS.POET)
    if not king_killed then
        me:dialog(npc, text('SCRIPT_NPC_75_29CAFAA2', id2mob(1086):name()), { prev = false, next = false })
        return
    end
    if not is_taoist and soldier_count < SEAHORSE_SOLDIER_MAX then
        me:dialog(npc, text('SCRIPT_NPC_75_4C9D1A2E', id2mob(1086):name()), { prev = false, next = false })
        return
    end
    if me:mkitem("진주반지", 1) == nil then
        me:dialog(npc, text('SCRIPT_NPC_75_511DD5A5'), { prev = false, next = false })
        return
    end
    q:step(8)
    q:progress(0)
    q:param("")
    me:push_achievement(ACHIEVEMENT_DRAGON_KING, text('SCRIPT_NPC_75_1547B486', id2mob(1086):name()), 7, 1)
    local btn
    ::NPC_75_0030::
    btn = me:dialog(npc, text('SCRIPT_NPC_75_D01CAE17', id2mob(1086):name()), { prev = false, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return
    end
    ::NPC_75_0031::
    btn = me:dialog(npc, text('SCRIPT_NPC_75_71468D62', id2mob(1086):name()),
        { prev = true, next = false })
    if btn == DIALOG_RESULT.QUIT then
        return
    end
    if btn == DIALOG_RESULT.PREV then
        goto NPC_75_0030
    end
end

local ITEM_MERMAID_DOC = "내통문서"
local ITEM_MERMAID_DOC_TRANSLATED = "번역된내통문서"
local ITEM_MERMAID_STAFF = "인어장군지팡이"

local function run_mermaid_accept(me, npc)
    local min_level = 99
    if me:level() < min_level then
        me:dialog(npc, text('SCRIPT_NPC_75_4A9E2BA6'), { prev = false, next = false })
        return
    end
    local btn
    ::NPC_75_0032::
    btn = me:dialog(npc, text('SCRIPT_NPC_75_D0011CC0'), { prev = false, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return
    end
    ::NPC_75_0033::
    btn = me:dialog(npc, text('SCRIPT_NPC_75_9C6FF91D'), { prev = true, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return
    end
    if btn == DIALOG_RESULT.PREV then
        goto NPC_75_0032
    end
    ::NPC_75_0034::
    local crab_general_name = id2mob(1081):name()
    btn = me:dialog(npc,
        text('SCRIPT_NPC_75_3499BCD0', crab_general_name, crab_general_name),
        { prev = true, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return
    end
    if btn == DIALOG_RESULT.PREV then
        goto NPC_75_0033
    end
    ::NPC_75_0035::
    local mermaid_general_name = id2mob(1089):name()
    btn = me:dialog(npc, text('SCRIPT_NPC_75_57135ED8', crab_general_name, mermaid_general_name, mermaid_general_name),
        { prev = true, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return
    end
    if btn == DIALOG_RESULT.PREV then
        goto NPC_75_0034
    end
    local sel, list_btn = me:list(npc, text('SCRIPT_NPC_75_DDA2000A', mermaid_general_name), { text('SCRIPT_NPC_75_FB3444D4'), text('SCRIPT_NPC_75_2F6CFB43') },
        { prev = false })
    if list_btn == DIALOG_RESULT.QUIT or sel ~= 1 then
        return
    end
    local q = me:quest(quest.QUEST_DRAGON_KING)
    if q == nil then
        return
    end
    q:step(9)
    q:progress(0)
    me:push_achievement(ACHIEVEMENT_DRAGON_KING, text('SCRIPT_NPC_75_C3A7D0AA', mermaid_general_name), 7, 1)
    me:dialog(npc, text('SCRIPT_NPC_75_1A55AF9A'), { prev = false, next = false })
end

local function run_mermaid_complete(me, npc)
    local q = me:quest(quest.QUEST_DRAGON_KING)
    local mermaid_general_name = id2mob(1089):name()
    if q == nil or q:progress() < 1 then
        me:dialog(npc, text('SCRIPT_NPC_75_4F6AC2E7', mermaid_general_name), { prev = false, next = false })
        return
    end
    local sel, list_btn = me:list(npc, text('SCRIPT_NPC_75_099E813F', mermaid_general_name), { text('SCRIPT_NPC_75_52D5DAC7', mermaid_general_name), text('SCRIPT_NPC_75_B8CCAD30') },
        { prev = false })
    if list_btn == DIALOG_RESULT.QUIT or sel < 1 or sel > 2 then
        return
    end
    sel, list_btn = me:list(npc, text('SCRIPT_NPC_75_82A3AAB2', mermaid_general_name),
        { text('SCRIPT_NPC_75_53F7AC85', mermaid_general_name), text('SCRIPT_NPC_75_E4CA0A73'), text('SCRIPT_NPC_75_7133BBFF', id2item(10226):name()), text('SCRIPT_NPC_75_03F5C2F8'),
            text('SCRIPT_NPC_75_0856BCDE') }, { prev = false })
    if list_btn == DIALOG_RESULT.QUIT or sel < 1 or sel > 5 then
        return
    end
    sel, list_btn = me:list(npc, text('SCRIPT_NPC_75_B8F685AD', id2item(10226):name()), { "..." }, { prev = false })
    if list_btn == DIALOG_RESULT.QUIT or sel ~= 1 then
        return
    end
    if not me:has_items(ITEM_MERMAID_DOC, 1) then
        me:dialog(npc, text('SCRIPT_NPC_75_3D53DD30', id2item(10226):name()), { prev = false, next = false })
        return
    end
    ::NPC_75_0095::
    sel, list_btn = me:list(npc, text('SCRIPT_NPC_75_F7981851'), { "..." }, { prev = false })
    if list_btn == DIALOG_RESULT.QUIT or sel ~= 1 then
        return
    end
    ::NPC_75_0096::
    sel, list_btn = me:list(npc, text('SCRIPT_NPC_75_456BE5B1'), { "..." },
        { prev = true })
    if list_btn == DIALOG_RESULT.QUIT then
        return
    end
    if list_btn == DIALOG_RESULT.PREV then
        goto NPC_75_0095
    end
    if sel ~= 1 then
        return
    end
    sel, list_btn = me:list(npc, text('SCRIPT_NPC_75_798B955C', mermaid_general_name), { "..." },
        { prev = false })
    if list_btn == DIALOG_RESULT.QUIT or sel ~= 1 then
        return
    end
    sel, list_btn = me:list(npc, text('SCRIPT_NPC_75_7259E8DA', mermaid_general_name), { text('SCRIPT_NPC_75_A7FDB656') },
        { prev = false })
    if list_btn == DIALOG_RESULT.QUIT or sel ~= 1 then
        return
    end
    sel, list_btn = me:list(npc, " ",
        { "This is the secret document....", text('SCRIPT_NPC_75_A169A5B8'), text('SCRIPT_NPC_75_3026A370', mermaid_general_name), text('SCRIPT_NPC_75_A12D71AE',
            mermaid_general_name),
            text('SCRIPT_NPC_75_45EF02FC') }, { prev = false })
    if list_btn == DIALOG_RESULT.QUIT or sel < 1 or sel > 5 then
        return
    end
    sel, list_btn = me:list(npc, " ", { text('SCRIPT_NPC_75_CBD1E465'), text('SCRIPT_NPC_75_846E3334'), text('SCRIPT_NPC_75_E69D4349'), text('SCRIPT_NPC_75_8EC119D3') },
        { prev = false })
    if list_btn == DIALOG_RESULT.QUIT or sel < 1 or sel > 4 then
        return
    end
    sel, list_btn = me:list(npc, text('SCRIPT_NPC_75_A2E44722'), { text('SCRIPT_NPC_75_623D1679') }, { prev = false })
    if list_btn == DIALOG_RESULT.QUIT or sel ~= 1 then
        return
    end
    q:step(10)
    q:progress(0)
end

local function run_mermaid_turnin(me, npc)
    if not me:has_items(ITEM_MERMAID_DOC_TRANSLATED, 1) then
        me:dialog(npc, text('SCRIPT_NPC_75_847ABCCA', id2item(10226):name()), { prev = false, next = false })
        return
    end
    local sel, list_btn = me:list(npc, text('SCRIPT_NPC_75_4901AB31', id2item(10226):name()), { text('SCRIPT_NPC_75_1F985540') }, { prev = false })
    if list_btn == DIALOG_RESULT.QUIT or sel ~= 1 then
        return
    end
    local q = me:quest(quest.QUEST_DRAGON_KING)
    if q == nil then
        return
    end
    local code = me:exchange({ ['item'] = { [ITEM_MERMAID_DOC_TRANSLATED] = 1 } },
        { ['item'] = { [ITEM_MERMAID_STAFF] = 1 } }
    )
    if code == enum.exchange_result.LACK_COST then
        me:dialog(npc, text('SCRIPT_NPC_463_11DE086F'), { prev = false, next = false })
        return
    elseif code == enum.exchange_result.LACK_CAPACITY then
        me:dialog(npc, text('SCRIPT_NPC_75_73F674DF'), { prev = false, next = false })
        return
    end
    q:step(11)
    me:push_achievement(ACHIEVEMENT_DRAGON_KING, text('SCRIPT_NPC_75_1547B486', id2mob(1089):name()), 7, 1)
    me:dialog(npc, text('SCRIPT_NPC_75_4332DF73'), { prev = false, next = false })
end

local SHARK_ANGER_SEC = 10

local function run_shark_accept(me, npc)
    local min_level = 99
    if me:level() < min_level then
        me:dialog(npc, text('SCRIPT_NPC_75_4A9E2BA6'), { prev = false, next = false })
        return
    end
    local sel, list_btn = me:list(npc, text('SCRIPT_NPC_75_E151A6FE'), { text('SCRIPT_NPC_465_1BA26DF1') }, { prev = false })
    if list_btn == DIALOG_RESULT.QUIT or sel ~= 1 then
        return
    end
    local btn
    ::NPC_75_0040::
    btn = me:dialog(npc, text('SCRIPT_NPC_75_D5C9C56F', id2item(10226):name()), { prev = false, next = true, wide = true })
    if btn == DIALOG_RESULT.QUIT then
        return
    end
    ::NPC_75_0041::
    local octopus_general_name = id2mob(1084):name()
    btn = me:dialog(npc, text('SCRIPT_NPC_75_6AFA4F46', octopus_general_name, octopus_general_name, octopus_general_name),
        { prev = true, next = true, wide = true })
    if btn == DIALOG_RESULT.QUIT then
        return
    end
    if btn == DIALOG_RESULT.PREV then
        goto NPC_75_0040
    end
    ::NPC_75_0042::
    btn = me:dialog(npc, text('SCRIPT_NPC_75_8D422B9E', octopus_general_name), { prev = true, next = true, wide = true })
    if btn == DIALOG_RESULT.QUIT then
        return
    end
    if btn == DIALOG_RESULT.PREV then
        goto NPC_75_0041
    end
    ::NPC_75_0043::
    btn = me:dialog(npc,
        text('SCRIPT_NPC_75_A246353B', id2item(10226):name(), id2mob(1092):name()),
        { prev = true, next = true, wide = true })
    if btn == DIALOG_RESULT.QUIT then
        return
    end
    if btn == DIALOG_RESULT.PREV then
        goto NPC_75_0042
    end
    sel, list_btn = me:list(npc, text('SCRIPT_NPC_75_FBD234F9'), { text('SCRIPT_NPC_75_1FC77CF5'), text('SCRIPT_NPC_75_F62C5389') },
        { prev = false, wide = true })
    if list_btn == DIALOG_RESULT.QUIT or sel ~= 1 then
        return
    end
    local q = me:quest(quest.QUEST_DRAGON_KING)
    if q == nil then
        return
    end
    q:step(12)
    q:progress(0)
    q:param("0")
    me:push_achievement(ACHIEVEMENT_DRAGON_KING, text('SCRIPT_NPC_75_31558860', id2mob(1092):name()), 7, 1)
    ::NPC_75_0045::
    btn = me:dialog(npc, text('SCRIPT_NPC_75_389125C0', id2mob(1092):name()),
        { prev = false, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return
    end
    btn = me:dialog(npc, text('SCRIPT_NPC_75_A1D5E42E', id2mob(1092):name()), { prev = true, next = false })
    if btn == DIALOG_RESULT.QUIT then
        return
    end
    if btn == DIALOG_RESULT.PREV then
        goto NPC_75_0045
    end
end

local function run_shark_report(me, npc)
    local q = me:quest(quest.QUEST_DRAGON_KING)
    local shark_general_name = id2mob(1092):name()
    if q == nil or q:progress() < 1 then
        me:dialog(npc, text('SCRIPT_NPC_75_D8FFAB7C', shark_general_name), { prev = false, next = false })
        return
    end
    ::NPC_75_0097::
    local sel, list_btn = me:list(npc, text('SCRIPT_NPC_75_366F0C45', shark_general_name), { text('SCRIPT_NPC_75_FF359805') }, { prev = false })
    if list_btn == DIALOG_RESULT.QUIT or sel ~= 1 then
        return
    end
    ::NPC_75_0098::
    sel, list_btn = me:list(npc, text('SCRIPT_NPC_75_8525AFA5', shark_general_name), { text('SCRIPT_NPC_75_6DC6AB28'), text('SCRIPT_NPC_75_A523A067', shark_general_name) },
        { prev = true })
    if list_btn == DIALOG_RESULT.QUIT then
        return
    end
    if list_btn == DIALOG_RESULT.PREV then
        goto NPC_75_0097
    end
    if sel < 1 or sel > 2 then
        return
    end
    local btn = me:dialog(npc, text('SCRIPT_NPC_75_D00BE1B2', shark_general_name), { prev = false, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return
    end
    sel, list_btn = me:list(npc, " ", { text('SCRIPT_NPC_75_D2A40235') }, { prev = false })
    if list_btn == DIALOG_RESULT.QUIT or sel ~= 1 then
        return
    end
    q:step(13)
    q:progress(0)
    me:push_achievement(ACHIEVEMENT_DRAGON_KING, text('SCRIPT_NPC_75_AEE21D6D', shark_general_name), 7, 1)
    me:dialog(npc, text('SCRIPT_NPC_75_47CFE839'), { prev = false, next = false })
end

local function run_shark_complete(me, npc)
    local q = me:quest(quest.QUEST_DRAGON_KING)
    if q == nil then
        return
    end
    local progress = q:progress()
    local t = now()
    if progress == 2 then
        local btn
        ::NPC_75_0047::
        btn = me:dialog(npc, text('SCRIPT_NPC_75_54C2B390'), { prev = false, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        btn = me:dialog(npc, text('SCRIPT_NPC_75_5487FFD9'),
            { prev = true, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        if btn == DIALOG_RESULT.PREV then
            goto NPC_75_0047
        end
        local _, bribed = quest.shark_bribe_state(q)
        quest.set_shark_bribe_state(q, t + SHARK_ANGER_SEC, bribed)
        q:progress(0)
        return
    end
    local anger_end = quest.shark_bribe_state(q)
    if anger_end and t < anger_end then
        me:dialog(npc, text('SCRIPT_NPC_75_C1B2DB64'), { prev = false, next = false })
        return
    end
    local shark_general_name = id2mob(1092):name()
    if progress < 1 then
        me:dialog(npc, text('SCRIPT_NPC_75_7655B3E8', shark_general_name), { prev = false, next = false })
        return
    end
    local btn
    ::NPC_75_0049::
    btn = me:dialog(npc, text('SCRIPT_NPC_75_F1E5231C', shark_general_name, shark_general_name), { prev = false, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return
    end
    ::NPC_75_0050::
    btn = me:dialog(npc, text('SCRIPT_NPC_75_482E001B'), { prev = true, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return
    end
    if btn == DIALOG_RESULT.PREV then
        goto NPC_75_0049
    end
    btn = me:dialog(npc, text('SCRIPT_NPC_75_0AD8B64C'), { prev = true, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return
    end
    if btn == DIALOG_RESULT.PREV then
        goto NPC_75_0050
    end
    q:step(14)
    q:progress(0)
    q:param("")
    me:base_hp(me:base_hp() + 500)
    me:base_mp(me:base_mp() + 250)
    me:push_achievement(ACHIEVEMENT_DRAGON_KING, text('SCRIPT_NPC_75_F9FD553A', shark_general_name), 7, 1)
end

local ITEM_JELLYFISH_STRATEGY = "전략문서"
local ITEM_DRAGON_KING_RING = "용왕의반지"

local function run_jellyfish_accept(me, npc)
    local min_promotion = 1
    if me:promotion() < min_promotion then
        me:dialog(npc, text('SCRIPT_NPC_75_4A9E2BA6'), { prev = false, next = false })
        return
    end
    local sel, list_btn = me:list(npc, text('SCRIPT_NPC_75_847A5947'), { text('SCRIPT_NPC_75_4E833446') }, { prev = false })
    if list_btn == DIALOG_RESULT.QUIT or sel ~= 1 then
        return
    end
    local btn
    ::NPC_75_0053::
    btn = me:dialog(npc, text('SCRIPT_NPC_75_97DF0EF3'),
        { prev = false, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return
    end
    ::NPC_75_0054::
    btn = me:dialog(npc, text('SCRIPT_NPC_75_E6E737A9'), { prev = true, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return
    end
    if btn == DIALOG_RESULT.PREV then
        goto NPC_75_0053
    end
    sel, list_btn = me:list(npc, text('SCRIPT_NPC_75_9D0B0B63'), { text('SCRIPT_NPC_75_CED0DE0D'), text('SCRIPT_NPC_75_75F9988E') }, { prev = false })
    if list_btn == DIALOG_RESULT.QUIT or sel ~= 1 then
        return
    end
    local q = me:quest(quest.QUEST_DRAGON_KING)
    if q == nil then
        return
    end
    q:step(15)
    q:progress(0)
    q:param("0")
    me:push_achievement(ACHIEVEMENT_DRAGON_KING, text('SCRIPT_NPC_75_C3A7D0AA', id2mob(1093):name()), 7, 1)
    me:dialog(npc, text('SCRIPT_NPC_75_DEC29DCE'), { prev = false, next = false })
end

local function run_jellyfish_report(me, npc)
    local q = me:quest(quest.QUEST_DRAGON_KING)
    if q == nil or q:progress() < 1 then
        me:dialog(npc, text('SCRIPT_NPC_75_28D51C53', id2mob(1093):name()), { prev = false, next = false })
        return
    end
    local sel, list_btn = me:list(npc, text('SCRIPT_NPC_75_48FF4E6E', id2mob(1093):name()), { text('MESSAGE_YES') }, { prev = false })
    if list_btn == DIALOG_RESULT.QUIT or sel ~= 1 then
        return
    end
    sel, list_btn = me:list(npc, text('SCRIPT_NPC_75_ABCB390F'), { text('SCRIPT_NPC_75_DD3A851A') }, { prev = false })
    if list_btn == DIALOG_RESULT.QUIT or sel ~= 1 then
        return
    end
    sel, list_btn = me:list(npc, text('SCRIPT_NPC_75_6E7B9027'), { "..." }, { prev = false })
    if list_btn == DIALOG_RESULT.QUIT or sel ~= 1 then
        return
    end
    sel, list_btn = me:list(npc, text('SCRIPT_NPC_75_4CB82311', id2mob(1007):name(), id2mob(1008):name()),
        { text('SCRIPT_NPC_75_7DC33AD9'), text('SCRIPT_NPC_75_0E2F4305') }, { prev = false })
    if list_btn == DIALOG_RESULT.QUIT or sel < 1 or sel > 2 then
        return
    end
    q:step(16)
    me:push_achievement(ACHIEVEMENT_DRAGON_KING, text('SCRIPT_NPC_75_D93E8A88'), 7, 1)
    me:dialog(npc, text('SCRIPT_NPC_75_6617BEDE'), { prev = false, next = false })
end

local function run_jellyfish_complete(me, npc)
    if not me:has_items(ITEM_JELLYFISH_STRATEGY, 1) then
        me:dialog(npc, text('SCRIPT_NPC_75_09E76626', id2mob(1008):name(), id2mob(1007):name()), { prev = false, next = false })
        return
    end
    local btn
    btn = me:dialog(npc, text('SCRIPT_NPC_75_EF97C77B'), { prev = false, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return
    end
    ::NPC_75_0061::
    local sel, list_btn = me:list(npc, text('SCRIPT_NPC_75_F54A42BC'), { text('SCRIPT_NPC_75_391177D8') }, { prev = false })
    if list_btn == DIALOG_RESULT.QUIT or sel ~= 1 then
        return
    end
    btn = me:dialog(npc, text('SCRIPT_NPC_75_12A40A71', id2mob(1095):name()), { prev = false, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return
    end
    sel, list_btn = me:list(npc, text('SCRIPT_NPC_75_042683EC'), { text('SCRIPT_NPC_75_8DB54D58') },
        { prev = false })
    if list_btn == DIALOG_RESULT.QUIT or sel ~= 1 then
        return
    end
    ::NPC_75_0064::
    btn = me:dialog(npc, text('SCRIPT_NPC_75_A6DBB5A1'), { prev = false, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return
    end
    ::NPC_75_0065::
    btn = me:dialog(npc, text('SCRIPT_NPC_75_B2C97151', id2item(1675):name()), { prev = true, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return
    end
    if btn == DIALOG_RESULT.PREV then
        goto NPC_75_0064
    end
    local q = me:quest(quest.QUEST_DRAGON_KING)
    if q == nil then
        return
    end
    local code = me:exchange({ ['item'] = { [ITEM_JELLYFISH_STRATEGY] = 1 } },
        { ['item'] = { [ITEM_DRAGON_KING_RING] = 1 } }
    )
    if code == enum.exchange_result.LACK_COST then
        me:dialog(npc, text('SCRIPT_NPC_463_11DE086F'), { prev = false, next = false })
        return
    elseif code == enum.exchange_result.LACK_CAPACITY then
        me:dialog(npc, text('SCRIPT_NPC_75_C829F920', id2item(1675):name()), { prev = false, next = false })
        return
    end
    q:step(17)
    q:progress(0)
    q:param("")
    me:push_achievement(ACHIEVEMENT_DRAGON_KING, text('SCRIPT_NPC_75_1547B486', id2mob(1093):name()), 7, 1)
end

local ITEM_ORB = "여의주"
local ITEM_DRAGON_KING_HELM = "용왕의투구"

local function run_crown_prince_accept(me, npc)
    local min_promotion = 2
    if me:promotion() < min_promotion then
        me:dialog(npc, text('SCRIPT_NPC_75_4A9E2BA6'), { prev = false, next = false })
        return
    end
    local sel, list_btn = me:list(npc, text('SCRIPT_NPC_75_E2FCA2F4'), { text('SCRIPT_NPC_75_21D8900D') }, { prev = false })
    if list_btn == DIALOG_RESULT.QUIT or sel ~= 1 then
        return
    end
    local btn
    ::NPC_75_0067::
    btn = me:dialog(npc, text('SCRIPT_NPC_75_A2EF8C68'), { prev = false, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return
    end
    ::NPC_75_0068::
    btn = me:dialog(npc, text('SCRIPT_NPC_75_E3A2D69D', id2mob(1095):name()), { prev = true, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return
    end
    if btn == DIALOG_RESULT.PREV then
        goto NPC_75_0067
    end
    ::NPC_75_0069::
    btn = me:dialog(npc, text('SCRIPT_NPC_75_D7C1B88A'), { prev = true, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return
    end
    if btn == DIALOG_RESULT.PREV then
        goto NPC_75_0068
    end
    ::NPC_75_0070::
    btn = me:dialog(npc, text('SCRIPT_NPC_75_4D7F4AEC', id2mob(1095):name()), { prev = true, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return
    end
    if btn == DIALOG_RESULT.PREV then
        goto NPC_75_0069
    end
    ::NPC_75_0071::
    btn = me:dialog(npc, text('SCRIPT_NPC_75_83510C3B', id2mob(1089):name(), id2item(20169):name(), id2mob(1095):name()), { prev = true, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return
    end
    if btn == DIALOG_RESULT.PREV then
        goto NPC_75_0070
    end
    ::NPC_75_0072::
    btn = me:dialog(npc, text('SCRIPT_NPC_75_A56CE334'), { prev = true, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return
    end
    if btn == DIALOG_RESULT.PREV then
        goto NPC_75_0071
    end
    sel, list_btn = me:list(npc, text('SCRIPT_NPC_75_68868121'), { text('SCRIPT_NPC_75_8E9EB994'), text('SCRIPT_NPC_75_F183E58E') },
        { prev = false })
    if list_btn == DIALOG_RESULT.QUIT or sel ~= 1 then
        return
    end
    local q = me:quest(quest.QUEST_DRAGON_KING)
    if q == nil then
        return
    end
    q:step(18)
    q:progress(0)
    me:push_achievement(ACHIEVEMENT_DRAGON_KING, text('SCRIPT_NPC_75_DCC21A6A', id2mob(1095):name()), 7, 1)
    ::NPC_75_0074::
    btn = me:dialog(npc, text('SCRIPT_NPC_75_D689A701'), { prev = false, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return
    end
    btn = me:dialog(npc, text('SCRIPT_NPC_75_B335C912', id2mob(1095):name(), id2item(20169):name()), { prev = true, next = false })
    if btn == DIALOG_RESULT.PREV then
        goto NPC_75_0074
    end
end

local function run_crown_prince_turnin_orb(me, npc)
    local q = me:quest(quest.QUEST_DRAGON_KING)
    local blue_robed_prince_name = id2mob(1095):name()
    if q == nil or q:progress() < 1 or not me:has_items(ITEM_ORB, 1) then
        me:dialog(npc, text('SCRIPT_NPC_75_6B176369', blue_robed_prince_name, id2item(20169):name()), { prev = false, next = false })
        return
    end
    local sel, list_btn = me:list(npc, text('SCRIPT_NPC_75_490F510A', blue_robed_prince_name), { text('SCRIPT_NPC_75_3B25C9EA', blue_robed_prince_name, id2item(20169):name()) },
        { prev = false })
    if list_btn == DIALOG_RESULT.QUIT or sel ~= 1 then
        return
    end
    sel, list_btn = me:list(npc, " ", { text('SCRIPT_NPC_75_759FEC39') }, { prev = false })
    if list_btn == DIALOG_RESULT.QUIT or sel ~= 1 then
        return
    end
    sel, list_btn = me:list(npc, text('SCRIPT_NPC_75_7EEED452', id2item(20169):name()), { text('SCRIPT_NPC_75_FF359805'), text('SCRIPT_NPC_75_0201A8EC') }, { prev = false })
    if list_btn == DIALOG_RESULT.QUIT or sel ~= 1 then
        return
    end
    sel, list_btn = me:list(npc, text('SCRIPT_NPC_75_6780A480'), { text('SCRIPT_NPC_75_C24C0550') }, { prev = false })
    if list_btn == DIALOG_RESULT.QUIT or sel ~= 1 then
        return
    end
    sel, list_btn = me:list(npc, text('SCRIPT_NPC_75_D2D3D6E2', blue_robed_prince_name), { text('SCRIPT_NPC_75_CFABE323') }, { prev = false })
    if list_btn == DIALOG_RESULT.QUIT or sel ~= 1 then
        return
    end
    sel, list_btn = me:list(npc, text('SCRIPT_NPC_75_FEDA5B47', blue_robed_prince_name, id2item(20169):name(), text('MAP_NAME_27974')), { text('SCRIPT_NPC_75_578C62FC') },
        { prev = false })
    if list_btn == DIALOG_RESULT.QUIT or sel ~= 1 then
        return
    end
    sel, list_btn = me:list(npc, text('SCRIPT_NPC_75_D299B632'), { text('SCRIPT_NPC_2_8695F51E') }, { prev = false })
    if list_btn == DIALOG_RESULT.QUIT or sel ~= 1 then
        return
    end
    if not me:rmitem(ITEM_ORB, 1, ITEM_DELETE_TYPE.GIVE) then
        return
    end
    q:step(19)
    q:progress(0)
    me:push_achievement(ACHIEVEMENT_DRAGON_KING, text('SCRIPT_NPC_75_5B474FAD', blue_robed_prince_name), 7, 1)
end

local function run_crown_prince_complete(me, npc)
    local q = me:quest(quest.QUEST_DRAGON_KING)
    if q == nil then
        return
    end
    if q:progress() < 2 then
        me:dialog(npc, text('SCRIPT_NPC_75_75DF7220', id2mob(1095):name()), { prev = false, next = false })
        return
    end
    local btn
    local sel, list_btn = me:list(npc, text('SCRIPT_NPC_75_B3B5EC52', id2mob(1095):name()), { "......" }, { prev = false })
    if list_btn == DIALOG_RESULT.QUIT or sel ~= 1 then
        return
    end
    local wish_pearl_name = id2item(20169):name()
    sel, list_btn = me:list(npc, " ", { text('SCRIPT_NPC_75_6D80B3A7', id2mob(1095):name(), wish_pearl_name) }, { prev = false })
    if list_btn == DIALOG_RESULT.QUIT or sel ~= 1 then
        return
    end
    sel, list_btn = me:list(npc, " ", { text('SCRIPT_NPC_75_DBDDC7C5') }, { prev = false })
    if list_btn == DIALOG_RESULT.QUIT or sel ~= 1 then
        return
    end
    btn = me:dialog(npc, text('SCRIPT_NPC_75_18EA8F61', wish_pearl_name), { prev = false, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return
    end
    sel, list_btn = me:list(npc, text('SCRIPT_NPC_75_5A6C46F1', wish_pearl_name), { text('SCRIPT_NPC_75_CF0A3676', wish_pearl_name) },
        { prev = false })
    if list_btn == DIALOG_RESULT.QUIT or sel ~= 1 then
        return
    end
    ::NPC_75_0088::
    btn = me:dialog(npc, text('SCRIPT_NPC_75_04A0FC64', wish_pearl_name), { prev = false, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return
    end
    ::NPC_75_0089::
    btn = me:dialog(npc, text('SCRIPT_NPC_75_AD6F8375'), { prev = true, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return
    end
    if btn == DIALOG_RESULT.PREV then
        goto NPC_75_0088
    end
    ::NPC_75_0099::
    btn = me:dialog(npc, text('SCRIPT_NPC_75_11764071'), { prev = true, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return
    end
    if btn == DIALOG_RESULT.PREV then
        goto NPC_75_0089
    end
    btn = me:dialog(npc, text('SCRIPT_NPC_75_50BB632C', id2item(1338):name()), { prev = true, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return
    end
    if btn == DIALOG_RESULT.PREV then
        goto NPC_75_0099
    end
    if me:mkitem(ITEM_DRAGON_KING_HELM, 1) == nil then
        me:dialog(npc, text('SCRIPT_NPC_75_511DD5A5'), { prev = false, next = false })
        return
    end
    q:step(20)
    q:progress(0)
    q:complete()
    me:push_achievement(ACHIEVEMENT_DRAGON_KING, text('SCRIPT_NPC_75_E33D2F49'), 6, 1)
    me:dialog(npc, text('SCRIPT_NPC_75_AAC8387A'), { prev = false, next = false })
end

local function run_cidequest_yongwang(me, npc)
    local q = me:quest(quest.QUEST_CIDEQUEST)
    if q == nil then
        local sel, btn = me:list(npc,
            text('SCRIPT_NPC_75_0FF47551'),
            { text('SCRIPT_NPC_75_5168190E'), text('SCRIPT_NPC_75_BB20621D') }, { prev = false })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        if sel == 1 then
            local btn = me:dialog(npc, text('SCRIPT_NPC_75_201AE07E'),
                { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            local btn = me:dialog(npc, text('SCRIPT_NPC_75_0FADCA47', id2npc(159):name()), { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            q = me:start_quest(quest.QUEST_CIDEQUEST)
            if q == nil then
                return
            end
            if q then
                q:step(1)
                q:progress(0)
            end
        else
            me:dialog(npc, text('SCRIPT_NPC_75_05C8FC65'), { prev = false, next = false })
        end
        return
    end

    local step = q:step()
    if step == 1 then
        me:dialog(npc, text('SCRIPT_NPC_75_77C7C28A'), { prev = false, next = false })
        return
    end
    local crystal_name = id2item(20052):name()
    if step == 2 then
        if not me:has_items("용궁의보물", 1) then
            me:dialog(npc, text('SCRIPT_NPC_75_77C7C28A'), { prev = false, next = false })
            return
        end
        local btn = me:dialog(npc, text('SCRIPT_NPC_75_CC34AF9B'), { prev = false, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        local btn = me:dialog(npc, text('SCRIPT_NPC_75_9DFDEFBD', crystal_name),
            { prev = false, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        local btn = me:dialog(npc, text('SCRIPT_NPC_75_B8A94AF1', crystal_name),
            { prev = false, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        local btn = me:dialog(npc, text('SCRIPT_NPC_75_A9EEA04F', crystal_name, crystal_name),
            { prev = false, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        if not me:rmitem("용궁의보물", 1, ITEM_DELETE_TYPE.GIVE) then
            return
        end
        q:step(3)
        return
    end
    if step == 3 then
        if not me:has_items("수정", 3) or not me:has_items("크리스탈", 3) then
            me:dialog(npc, text('SCRIPT_NPC_75_85898C1A', crystal_name), { prev = false, next = false })
            return
        end
        local btn = me:dialog(npc, text('SCRIPT_NPC_75_AA42A1D0'), { prev = false, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        local reward_item = (math.random(1, 100) <= 7) and "심판의낫" or "똥"
        local code = me:exchange({ ['item'] = { ["수정"] = 3, ["크리스탈"] = 3 } },
            { ['item'] = { [reward_item] = 1 } }
        )
        if code == enum.exchange_result.LACK_COST then
            me:dialog(npc, text('SCRIPT_NPC_75_85898C1A', crystal_name), { prev = false, next = false })
            return
        elseif code == enum.exchange_result.LACK_CAPACITY then
            me:dialog(npc, text('SCRIPT_NPC_75_2DD55F0B'), { prev = false, next = false })
            return
        end
        if reward_item == "심판의낫" then
            q:step(4)
        end
        local btn = me:dialog(npc, text('SCRIPT_NPC_75_FCE84983'), { prev = false, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        if reward_item == "심판의낫" then
            local btn = me:dialog(npc, text('SCRIPT_NPC_75_2921D78F'), { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            local btn = me:dialog(npc, text('SCRIPT_NPC_75_35741C51'), { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            me:dialog(npc, text('SCRIPT_NPC_75_41647644'), { prev = false, next = false })
        else
            local btn = me:dialog(npc, text('SCRIPT_NPC_75_1682AD00'), { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            me:dialog(npc, text('SCRIPT_NPC_75_703FABC6'), { prev = false, next = false })
        end
        return
    end
    if step == 4 then
        me:dialog(npc, text('SCRIPT_NPC_75_18B0FFA3'), { prev = false, next = false })
        return
    end
    me:dialog(npc, text('SCRIPT_NPC_75_77C7C28A'), { prev = false, next = false })
end

return {
    on_click = function(me, npc)
        local q = me:quest(quest.QUEST_DRAGON_KING)
        if q == nil then
            run_puffer_general_accept(me, npc)
            return
        end

        if q:completed() then
            local sel, btn = me:list(npc, text('SCRIPT_NPC_75_263307B4', me:name()), { text('SCRIPT_NPC_75_939713A3'), text('SCRIPT_NPC_75_72847E34', id2item(58):name()) },
                { prev = false })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            if sel == 1 then
                me:dialog(npc, text('SCRIPT_NPC_75_46659E3E'), { prev = false, next = false })
                return
            end
            if sel == 2 then
                run_cidequest_yongwang(me, npc)
            end
            return
        end

        local step = q:step()
        if step == 1 then
            run_puffer_general_complete(me, npc)
            return
        end
        if step == 2 then
            run_crab_general_accept(me, npc)
            return
        end
        if step == 3 then
            run_crab_general_complete(me, npc)
            return
        end
        if step == 4 then
            run_octopus_general_accept(me, npc)
            return
        end
        if step == 5 then
            run_octopus_general_complete(me, npc)
            return
        end
        if step == 6 then
            run_seahorse_accept(me, npc)
            return
        end
        if step == 7 then
            run_seahorse_complete(me, npc)
            return
        end
        if step == 8 then
            run_mermaid_accept(me, npc)
            return
        end
        if step == 9 then
            run_mermaid_complete(me, npc)
            return
        end
        if step == 10 then
            run_mermaid_turnin(me, npc)
            return
        end
        if step == 11 then
            run_shark_accept(me, npc)
            return
        end
        if step == 12 then
            run_shark_report(me, npc)
            return
        end
        if step == 13 then
            run_shark_complete(me, npc)
            return
        end
        if step == 14 then
            run_jellyfish_accept(me, npc)
            return
        end
        if step == 15 then
            run_jellyfish_report(me, npc)
            return
        end
        if step == 16 then
            run_jellyfish_complete(me, npc)
            return
        end
        if step == 17 then
            run_crown_prince_accept(me, npc)
            return
        end
        if step == 18 then
            run_crown_prince_turnin_orb(me, npc)
            return
        end
        if step == 19 then
            run_crown_prince_complete(me, npc)
            return
        end

        me:dialog(npc, text('SCRIPT_NPC_75_A2078640'), { prev = false, next = false })
    end
}
