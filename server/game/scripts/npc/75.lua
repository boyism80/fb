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
    btn = me:dialog(npc, text('SCRIPT_NPC_75_A5E15B23'),
        { prev = true, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return
    end
    if btn == DIALOG_RESULT.PREV then
        goto NPC_75_0002
    end
    ::NPC_75_0004::
    btn = me:dialog(npc, text('SCRIPT_NPC_75_BED0F88C'), { prev = true, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return
    end
    if btn == DIALOG_RESULT.PREV then
        goto NPC_75_0003
    end
    ::NPC_75_0005::
    local sel2, list_btn2 = me:list(npc, text('SCRIPT_NPC_75_15C8334B'),
        { "좋습니다. 제가 해보지요.", "너무 위험한 일인 것 같아서 못하겠어요." }, { prev = false })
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
    me:push_achievement(ACHIEVEMENT_DRAGON_KING, text('SCRIPT_NPC_75_6EE18ED1'), 7, 1)
    me:dialog(npc, text('SCRIPT_NPC_75_0F5FB436'), { prev = false, next = false })
end

local function run_puffer_general_complete(me, npc)
    local item_document = "태자전음문서"
    if not me:has_items(item_document, 1) then
        me:dialog(npc, text('SCRIPT_NPC_75_AAF247F5'), { prev = false, next = false })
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
    me:push_achievement(ACHIEVEMENT_DRAGON_KING, text('SCRIPT_NPC_75_E42F7AED'), 7, 1)
    me:dialog(npc, text('SCRIPT_NPC_75_CE137C98'), { prev = false, next = false })
end

local function run_crab_general_accept(me, npc)
    local min_level = 50
    if me:level() < min_level then
        me:dialog(npc, text('SCRIPT_NPC_75_4A9E2BA6'), { prev = false, next = false })
        return
    end
    local btn = me:dialog(npc, text('SCRIPT_NPC_75_4327C54B'), { prev = false, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return
    end
    local sel, list_btn = me:list(npc, text('SCRIPT_NPC_75_F00A18F5'), { text('SCRIPT_NPC_159_EF989D90'), text('SCRIPT_NPC_75_B9A29057') },
        { prev = false })
    if list_btn == DIALOG_RESULT.QUIT or sel ~= 1 then
        return
    end
    local q = me:quest(quest.QUEST_DRAGON_KING)
    if q == nil then
        return
    end
    q:step(3)
    me:push_achievement(ACHIEVEMENT_DRAGON_KING, text('SCRIPT_NPC_75_86571E98'), 7, 1)
    ::NPC_75_0011::
    btn = me:dialog(npc, text('SCRIPT_NPC_75_B07C8A48'),
        { prev = false, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return
    end
    ::NPC_75_0012::
    btn = me:dialog(npc,
        text('SCRIPT_NPC_75_A1B61348'),
        { prev = true, next = false })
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
        me:dialog(npc, text('SCRIPT_NPC_75_3ABD37D3'), { prev = false, next = false })
        return
    end
    if me:mkitem("산해진미", 1) == nil then
        me:dialog(npc, text('SCRIPT_NPC_75_511DD5A5'), { prev = false, next = false })
        return
    end
    q:step(4)
    q:progress(0)
    me:push_achievement(ACHIEVEMENT_DRAGON_KING, text('SCRIPT_NPC_75_A630D43B'), 7, 1)
    local btn
    ::NPC_75_0013::
    btn = me:dialog(npc, text('SCRIPT_NPC_75_FE2F3AF8'), { prev = false, next = true })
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
        { prev = false, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return
    end
    local sel, list_btn = me:list(npc, text('SCRIPT_NPC_75_E060F0D6'), { text('SCRIPT_NPC_75_4BDEF26B'), text('SCRIPT_NPC_75_BBF0E1C0') },
        { prev = false })
    if list_btn == DIALOG_RESULT.QUIT or sel ~= 1 then
        return
    end
    local q = me:quest(quest.QUEST_DRAGON_KING)
    if q == nil then
        return
    end
    q:step(5)
    me:push_achievement(ACHIEVEMENT_DRAGON_KING, text('SCRIPT_NPC_75_8C0F3D31'), 7, 1)
    me:dialog(npc, text('SCRIPT_NPC_75_0256A8C1'), { prev = false, next = false })
end

local function run_octopus_general_complete(me, npc)
    if me:quest(quest.QUEST_DRAGON_KING) == nil or me:quest(quest.QUEST_DRAGON_KING):progress() < 1 then
        me:dialog(npc, text('SCRIPT_NPC_75_410C1DB1'), { prev = false, next = false })
        return
    end
    local q = me:quest(quest.QUEST_DRAGON_KING)
    local sel, list_btn = me:list(npc, text('SCRIPT_NPC_75_90BBBE27'), { text('SCRIPT_NPC_75_C5FDD9D6'), text('SCRIPT_NPC_75_14C3F767') },
        { prev = false })
    if list_btn == DIALOG_RESULT.QUIT or sel < 1 or sel > 2 then
        return
    end
    ::NPC_75_0090::
    sel, list_btn = me:list(npc, text('SCRIPT_NPC_75_56CABE24'),
        { "그렇습니다.", "용왕님에게 의심을 받을 바에야 죽어서", "결백을 증명해 보이는 길을 택하겠다고 하며", "자결을 하며 이 다문창을 전해주라 하였습니다" }, { prev = false })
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
    sel, list_btn = me:list(npc, text('SCRIPT_NPC_75_6D3383C9'), { text('SCRIPT_NPC_75_34ACE855') }, { prev = false })
    if list_btn == DIALOG_RESULT.QUIT or sel ~= 1 then
        return
    end
    if me:mkitem("다문창", 1) == nil then
        me:dialog(npc, text('SCRIPT_NPC_75_511DD5A5'), { prev = false, next = false })
        return
    end
    q:step(6)
    q:progress(0)
    me:push_achievement(ACHIEVEMENT_DRAGON_KING, text('SCRIPT_NPC_75_E37D2249'), 7, 1)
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
    me:push_achievement(ACHIEVEMENT_DRAGON_KING, text('SCRIPT_NPC_75_17BA79F7'), 7, 1)
    ::NPC_75_0092::
    local btn = me:dialog(npc, text('SCRIPT_NPC_75_FDDDCD9E'), { prev = false, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return
    end
    ::NPC_75_0093::
    btn = me:dialog(npc, text('SCRIPT_NPC_75_46BB019F'),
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
    btn = me:dialog(npc, text('SCRIPT_NPC_75_99B1FF3A'), { prev = true, next = false })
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
        me:dialog(npc, text('SCRIPT_NPC_75_A1055F5E'), { prev = false, next = false })
        return
    end
    if not is_taoist and soldier_count < SEAHORSE_SOLDIER_MAX then
        me:dialog(npc, text('SCRIPT_NPC_75_2B6BF3B9'), { prev = false, next = false })
        return
    end
    if me:mkitem("진주반지", 1) == nil then
        me:dialog(npc, text('SCRIPT_NPC_75_511DD5A5'), { prev = false, next = false })
        return
    end
    q:step(8)
    q:progress(0)
    q:param("")
    me:push_achievement(ACHIEVEMENT_DRAGON_KING, text('SCRIPT_NPC_75_C85149F0'), 7, 1)
    local btn
    ::NPC_75_0030::
    btn = me:dialog(npc, text('SCRIPT_NPC_75_E5412125'), { prev = false, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return
    end
    ::NPC_75_0031::
    btn = me:dialog(npc, text('SCRIPT_NPC_75_F83CC67E'),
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
    btn = me:dialog(npc,
        text('SCRIPT_NPC_75_69EF32C5'),
        { prev = true, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return
    end
    if btn == DIALOG_RESULT.PREV then
        goto NPC_75_0033
    end
    ::NPC_75_0035::
    btn = me:dialog(npc, text('SCRIPT_NPC_75_ED179146'),
        { prev = true, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return
    end
    if btn == DIALOG_RESULT.PREV then
        goto NPC_75_0034
    end
    local sel, list_btn = me:list(npc, text('SCRIPT_NPC_75_748BC101'), { text('SCRIPT_NPC_75_FB3444D4'), text('SCRIPT_NPC_75_2F6CFB43') },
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
    me:push_achievement(ACHIEVEMENT_DRAGON_KING, text('SCRIPT_NPC_75_FF34ED68'), 7, 1)
    me:dialog(npc, text('SCRIPT_NPC_75_1A55AF9A'), { prev = false, next = false })
end

local function run_mermaid_complete(me, npc)
    local q = me:quest(quest.QUEST_DRAGON_KING)
    if q == nil or q:progress() < 1 then
        me:dialog(npc, text('SCRIPT_NPC_75_BDA6EC3B'), { prev = false, next = false })
        return
    end
    local sel, list_btn = me:list(npc, text('SCRIPT_NPC_75_0CA6324D'), { text('SCRIPT_NPC_75_0A174CBA'), text('SCRIPT_NPC_75_B8CCAD30') }, { prev = false })
    if list_btn == DIALOG_RESULT.QUIT or sel < 1 or sel > 2 then
        return
    end
    sel, list_btn = me:list(npc, text('SCRIPT_NPC_75_C16ED53D'),
        { "그게, 인어장군 어미가 많이 아프셔서", "임종을 지켜보기를 간곡히 부탁하길래", "여기 이 내통문서를 받고 풀어주었습니다.", "어미일이 끝나는대로 용왕님을 찾아와서",
            "죄를 달게 받는다고 했습니다." }, { prev = false })
    if list_btn == DIALOG_RESULT.QUIT or sel < 1 or sel > 5 then
        return
    end
    sel, list_btn = me:list(npc, text('SCRIPT_NPC_75_41B83582'), { "..." }, { prev = false })
    if list_btn == DIALOG_RESULT.QUIT or sel ~= 1 then
        return
    end
    if not me:has_items(ITEM_MERMAID_DOC, 1) then
        me:dialog(npc, text('SCRIPT_NPC_75_E20F7F02'), { prev = false, next = false })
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
    sel, list_btn = me:list(npc, text('SCRIPT_NPC_75_4891864A'), { "..." },
        { prev = false })
    if list_btn == DIALOG_RESULT.QUIT or sel ~= 1 then
        return
    end
    sel, list_btn = me:list(npc, text('SCRIPT_NPC_75_C9850103'), { text('SCRIPT_NPC_75_A7FDB656') },
        { prev = false })
    if list_btn == DIALOG_RESULT.QUIT or sel ~= 1 then
        return
    end
    sel, list_btn = me:list(npc, " ",
        { "This is the secret document....", "으허..이게 도대체 무슨 말인지..", "제 실수로 인어장군을 그냥 놓아 주었군요.", "아마도 인어장군은 지금쯤",
            "어디론가 모습을 감추었겠네요." }, { prev = false })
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
        me:dialog(npc, text('SCRIPT_NPC_75_5D0FF3EA'), { prev = false, next = false })
        return
    end
    local sel, list_btn = me:list(npc, text('SCRIPT_NPC_75_8DFB6070'), { text('SCRIPT_NPC_75_1F985540') }, { prev = false })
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
    me:push_achievement(ACHIEVEMENT_DRAGON_KING, text('SCRIPT_NPC_75_C19F8465'), 7, 1)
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
    btn = me:dialog(npc, text('SCRIPT_NPC_75_AD7FEBA8'), { prev = false, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return
    end
    ::NPC_75_0041::
    btn = me:dialog(npc, text('SCRIPT_NPC_75_99E26CE2'),
        { prev = true, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return
    end
    if btn == DIALOG_RESULT.PREV then
        goto NPC_75_0040
    end
    ::NPC_75_0042::
    btn = me:dialog(npc, text('SCRIPT_NPC_75_5309149E'), { prev = true, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return
    end
    if btn == DIALOG_RESULT.PREV then
        goto NPC_75_0041
    end
    ::NPC_75_0043::
    btn = me:dialog(npc,
        text('SCRIPT_NPC_75_CD0C7E51'),
        { prev = true, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return
    end
    if btn == DIALOG_RESULT.PREV then
        goto NPC_75_0042
    end
    sel, list_btn = me:list(npc, text('SCRIPT_NPC_75_FBD234F9'), { text('SCRIPT_NPC_75_1FC77CF5'), text('SCRIPT_NPC_75_F62C5389') },
        { prev = false })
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
    me:push_achievement(ACHIEVEMENT_DRAGON_KING, text('SCRIPT_NPC_75_2796618F'), 7, 1)
    ::NPC_75_0045::
    btn = me:dialog(npc, text('SCRIPT_NPC_75_416599CF'),
        { prev = false, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return
    end
    btn = me:dialog(npc, text('SCRIPT_NPC_75_CD80CD53'), { prev = true, next = false })
    if btn == DIALOG_RESULT.QUIT then
        return
    end
    if btn == DIALOG_RESULT.PREV then
        goto NPC_75_0045
    end
end

local function run_shark_report(me, npc)
    local q = me:quest(quest.QUEST_DRAGON_KING)
    if q == nil or q:progress() < 1 then
        me:dialog(npc, text('SCRIPT_NPC_75_0D50BB74'), { prev = false, next = false })
        return
    end
    ::NPC_75_0097::
    local sel, list_btn = me:list(npc, text('SCRIPT_NPC_75_015C920A'), { text('SCRIPT_NPC_75_FF359805') }, { prev = false })
    if list_btn == DIALOG_RESULT.QUIT or sel ~= 1 then
        return
    end
    ::NPC_75_0098::
    sel, list_btn = me:list(npc, text('SCRIPT_NPC_75_701F683E'), { text('SCRIPT_NPC_75_6DC6AB28'), text('SCRIPT_NPC_75_6FF79B92') }, { prev = true })
    if list_btn == DIALOG_RESULT.QUIT then
        return
    end
    if list_btn == DIALOG_RESULT.PREV then
        goto NPC_75_0097
    end
    if sel < 1 or sel > 2 then
        return
    end
    local btn = me:dialog(npc, text('SCRIPT_NPC_75_074CCFAF'), { prev = false, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return
    end
    sel, list_btn = me:list(npc, " ", { text('SCRIPT_NPC_75_D2A40235') }, { prev = false })
    if list_btn == DIALOG_RESULT.QUIT or sel ~= 1 then
        return
    end
    q:step(13)
    q:progress(0)
    me:push_achievement(ACHIEVEMENT_DRAGON_KING, text('SCRIPT_NPC_75_27218FCF'), 7, 1)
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
    if progress < 1 then
        me:dialog(npc, text('SCRIPT_NPC_75_160161B1'), { prev = false, next = false })
        return
    end
    local btn
    ::NPC_75_0049::
    btn = me:dialog(npc, text('SCRIPT_NPC_75_8B728FB5'), { prev = false, next = true })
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
    me:push_achievement(ACHIEVEMENT_DRAGON_KING, text('SCRIPT_NPC_75_8E3DE9DB'), 7, 1)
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
    me:push_achievement(ACHIEVEMENT_DRAGON_KING, text('SCRIPT_NPC_75_CBB0FA54'), 7, 1)
    me:dialog(npc, text('SCRIPT_NPC_75_DEC29DCE'), { prev = false, next = false })
end

local function run_jellyfish_report(me, npc)
    local q = me:quest(quest.QUEST_DRAGON_KING)
    if q == nil or q:progress() < 1 then
        me:dialog(npc, text('SCRIPT_NPC_75_6AA8F241'), { prev = false, next = false })
        return
    end
    local sel, list_btn = me:list(npc, text('SCRIPT_NPC_75_7B0EFE8D'), { text('MESSAGE_YES') }, { prev = false })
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
    sel, list_btn = me:list(npc, text('SCRIPT_NPC_75_E3195684'),
        { "그렇다면 제가 가서", "그 전략문서를 찾아오도록 하겠습니다." }, { prev = false })
    if list_btn == DIALOG_RESULT.QUIT or sel < 1 or sel > 2 then
        return
    end
    q:step(16)
    me:push_achievement(ACHIEVEMENT_DRAGON_KING, text('SCRIPT_NPC_75_D93E8A88'), 7, 1)
    me:dialog(npc, text('SCRIPT_NPC_75_6617BEDE'), { prev = false, next = false })
end

local function run_jellyfish_complete(me, npc)
    if not me:has_items(ITEM_JELLYFISH_STRATEGY, 1) then
        me:dialog(npc, text('SCRIPT_NPC_75_A211FDB9'), { prev = false, next = false })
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
    btn = me:dialog(npc, text('SCRIPT_NPC_75_A637708A'), { prev = false, next = true })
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
    btn = me:dialog(npc, text('SCRIPT_NPC_75_2E8816BE'), { prev = true, next = false })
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
        me:dialog(npc, text('SCRIPT_NPC_75_09519CE8'), { prev = false, next = false })
        return
    end
    q:step(17)
    q:progress(0)
    q:param("")
    me:push_achievement(ACHIEVEMENT_DRAGON_KING, text('SCRIPT_NPC_75_F100A8C4'), 7, 1)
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
    btn = me:dialog(npc, text('SCRIPT_NPC_75_945226F6'), { prev = true, next = true })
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
    btn = me:dialog(npc, text('SCRIPT_NPC_75_7F0FEB4B'), { prev = true, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return
    end
    if btn == DIALOG_RESULT.PREV then
        goto NPC_75_0069
    end
    ::NPC_75_0071::
    btn = me:dialog(npc, text('SCRIPT_NPC_75_3DE07B4D'), { prev = true, next = true })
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
    me:push_achievement(ACHIEVEMENT_DRAGON_KING, text('SCRIPT_NPC_75_C2EF28E7'), 7, 1)
    ::NPC_75_0074::
    btn = me:dialog(npc, text('SCRIPT_NPC_75_D689A701'), { prev = false, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return
    end
    btn = me:dialog(npc, text('SCRIPT_NPC_75_C6048C7F'), { prev = true, next = false })
    if btn == DIALOG_RESULT.PREV then
        goto NPC_75_0074
    end
end

local function run_crown_prince_turnin_orb(me, npc)
    local q = me:quest(quest.QUEST_DRAGON_KING)
    if q == nil or q:progress() < 1 or not me:has_items(ITEM_ORB, 1) then
        me:dialog(npc, text('SCRIPT_NPC_75_80AFFB81'), { prev = false, next = false })
        return
    end
    local sel, list_btn = me:list(npc, text('SCRIPT_NPC_75_41DA2B9C'), { text('SCRIPT_NPC_75_A9F773A2') }, { prev = false })
    if list_btn == DIALOG_RESULT.QUIT or sel ~= 1 then
        return
    end
    sel, list_btn = me:list(npc, " ", { text('SCRIPT_NPC_75_759FEC39') }, { prev = false })
    if list_btn == DIALOG_RESULT.QUIT or sel ~= 1 then
        return
    end
    sel, list_btn = me:list(npc, text('SCRIPT_NPC_75_7F1A1E8C'), { text('SCRIPT_NPC_75_FF359805'), text('SCRIPT_NPC_75_0201A8EC') }, { prev = false })
    if list_btn == DIALOG_RESULT.QUIT or sel ~= 1 then
        return
    end
    sel, list_btn = me:list(npc, text('SCRIPT_NPC_75_6780A480'), { text('SCRIPT_NPC_75_C24C0550') }, { prev = false })
    if list_btn == DIALOG_RESULT.QUIT or sel ~= 1 then
        return
    end
    sel, list_btn = me:list(npc, text('SCRIPT_NPC_75_9FFBB12E'), { text('SCRIPT_NPC_75_CFABE323') }, { prev = false })
    if list_btn == DIALOG_RESULT.QUIT or sel ~= 1 then
        return
    end
    sel, list_btn = me:list(npc, text('SCRIPT_NPC_75_87E9CD62'), { text('SCRIPT_NPC_75_578C62FC') }, { prev = false })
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
    me:push_achievement(ACHIEVEMENT_DRAGON_KING, text('SCRIPT_NPC_75_C6DCFC13'), 7, 1)
end

local function run_crown_prince_complete(me, npc)
    local q = me:quest(quest.QUEST_DRAGON_KING)
    if q == nil then
        return
    end
    if q:progress() < 2 then
        me:dialog(npc, text('SCRIPT_NPC_75_559D80F6'), { prev = false, next = false })
        return
    end
    local btn
    local sel, list_btn = me:list(npc, text('SCRIPT_NPC_75_3F70CAAB'), { "......" }, { prev = false })
    if list_btn == DIALOG_RESULT.QUIT or sel ~= 1 then
        return
    end
    sel, list_btn = me:list(npc, " ", { text('SCRIPT_NPC_75_D070341F') }, { prev = false })
    if list_btn == DIALOG_RESULT.QUIT or sel ~= 1 then
        return
    end
    sel, list_btn = me:list(npc, " ", { text('SCRIPT_NPC_75_DBDDC7C5') }, { prev = false })
    if list_btn == DIALOG_RESULT.QUIT or sel ~= 1 then
        return
    end
    btn = me:dialog(npc, text('SCRIPT_NPC_75_67AFCA56'), { prev = false, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return
    end
    sel, list_btn = me:list(npc, text('SCRIPT_NPC_75_4C401CAB'), { text('SCRIPT_NPC_75_E56FCD2A') },
        { prev = false })
    if list_btn == DIALOG_RESULT.QUIT or sel ~= 1 then
        return
    end
    ::NPC_75_0088::
    btn = me:dialog(npc, text('SCRIPT_NPC_75_EC53D12F'), { prev = false, next = true })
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
    btn = me:dialog(npc, text('SCRIPT_NPC_75_4EE2F439'), { prev = true, next = true })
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
            { "물론 해드려야죠.", "별로 하고싶지 않은데요." }, { prev = false })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        if sel == 1 then
            local btn = me:dialog(npc, text('SCRIPT_NPC_75_201AE07E'),
                { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            local btn = me:dialog(npc, text('SCRIPT_NPC_75_A7E65BBB'), { prev = false, next = true })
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
    if step == 2 then
        if not me:has_items("용궁의보물", 1) then
            me:dialog(npc, text('SCRIPT_NPC_75_77C7C28A'), { prev = false, next = false })
            return
        end
        local btn = me:dialog(npc, text('SCRIPT_NPC_75_CC34AF9B'), { prev = false, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        local btn = me:dialog(npc, text('SCRIPT_NPC_75_A0479D73'),
            { prev = false, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        local btn = me:dialog(npc, text('SCRIPT_NPC_75_3FA6F8A4'),
            { prev = false, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        local btn = me:dialog(npc, text('SCRIPT_NPC_75_81B398AA'),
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
            me:dialog(npc, text('SCRIPT_NPC_75_C905F29F'), { prev = false, next = false })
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
            me:dialog(npc, text('SCRIPT_NPC_75_C905F29F'), { prev = false, next = false })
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
            local sel, btn = me:list(npc, me:name() .. "이군. 반란을 막아준걸 정말 고맙게 생각하고 있네.", { "잘 지내셨습니까?", "심판의낫 만들기" },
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
