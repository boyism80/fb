local enum = require('lib.enum')

local M = {}

M.QUEST_NAKRANG_HUNT = 1
M.QUEST_KING_JANGAN = 100
M.QUEST_KING_BUYEO = 101
M.QUEST_KING_GOGURYEO = 102
M.QUEST_CROCODILE_BLOOD = 155
M.QUEST_NAMGUN = 180
M.QUEST_BONG_BOOK = 181
M.QUEST_RED_CLAY = 182
M.QUEST_TANGTANG = 183
M.QUEST_JUNJUN = 184
M.QUEST_JINJIN = 185
M.QUEST_TUNGTUNG = 186
M.QUEST_TONGTONG = 187
M.QUEST_SAILOR = 188
M.QUEST_MEOKYEOM = 189
M.QUEST_LIGHTHOUSE = 190
M.QUEST_TOTEM_CLOTHES = 191
M.QUEST_ALCOHOLIC_DRINK = 192
M.QUEST_MARTIAL = 193
M.QUEST_SICK_CHILD = 194
M.QUEST_HWANGBIYEON = 195
M.QUEST_DOJAEYOUNG_HERB = 196
M.QUEST_SAMJEONSIN = 197
M.QUEST_GREATWALL = 199
M.QUEST_HOO_KILL = 200
M.QUEST_SELL_DOLL = 201
M.QUEST_FIND_TOYS = 202
M.QUEST_JOWANG = 203
M.QUEST_DONUHAP = 204
M.QUEST_PRINCESS_RING = 205
M.QUEST_GHOST = 206
M.QUEST_OXYGEN = 207
M.QUEST_WATER_RING = 208
M.QUEST_CLEAR_SHIELD = 209
M.QUEST_DRAGON_KING = 210
M.QUEST_WATER_BOTTLE = 211
M.QUEST_PYOSIN = 212
M.QUEST_HOLYTREE = 213
M.QUEST_RABBIT_LIVER = 214
M.QUEST_STRONGBOX = 216
M.QUEST_GOOSE_EGG = 217
M.QUEST_MOUNTAIN_GOD = 218
M.QUEST_DOTAEYEON = 219
M.QUEST_WOOGAPUNG = 220
M.QUEST_HATAEHYUN = 221
M.QUEST_NAKRANG_INTRO = 224
M.QUEST_NAKRANG2 = 225
M.QUEST_NAKRANG3 = 226
M.QUEST_NAKRANG4 = 227
M.QUEST_NAKRANG5 = 228
M.QUEST_NAKRANG7 = 229
M.QUEST_PROMOTION_3RD = 230
M.QUEST_MUTA = 231
M.QUEST_SHARK_WEAPON = 232
M.QUEST_BAEK_MONGYEON = 233
M.QUEST_ANCIENT_RELIC = 234
M.QUEST_JINHWANG = 235
M.QUEST_DOJAECHUN = 236
M.QUEST_PAMASPIRI = 237
M.QUEST_BEGINNER_PATH = 238
M.QUEST_BAEKRIHYANG = 239
M.QUEST_JANGAJI = 240
M.QUEST_CHOOMO = 241
M.QUEST_MADONG_APPLY = 242
M.QUEST_CIDEQUEST = 243
M.QUEST_GMD_SAVED = 244
M.QUEST_BLUEEAR = 245
M.QUEST_SILENCE = 246
M.QUEST_JURY = 247
M.QUEST_WOLF_CURSE = 248
M.QUEST_MAGIC_BALL = 249
M.QUEST_TOLUI_DAY = 250
M.QUEST_DETECTIVE = 251
M.QUEST_WANDO = 252
M.QUEST_JAPAN_LEGEND_WEAPON = 253
M.QUEST_SKULL_NECKLACE = 254
M.QUEST_SKULL_NECKLACE_1 = 255
M.QUEST_SKULL_NECKLACE_2 = 256
M.QUEST_SKULL_NECKLACE_3 = 257
M.QUEST_SKULL_NECKLACE_4 = 258
M.QUEST_SKULL_NECKLACE_5 = 259
M.QUEST_SKULL_NECKLACE_6 = 260
M.QUEST_SKULL_NECKLACE_7 = 261
M.QUEST_SKULL_NECKLACE_8 = 262
M.QUEST_SKULL_NECKLACE_9 = 263
M.QUEST_HWAHWA = 264
M.QUEST_JINGOGYUN = 265
M.QUEST_HWAHWA_SMILE = 266
M.QUEST_JUNGYANG_GUKHWA = 267
M.QUEST_SEOTDAL_GIFTS = 268
M.QUEST_KIMJANG = 269
M.QUEST_BUDDHA_LANTERN = 270
M.QUEST_YUDU_GOSA = 271
M.QUEST_MAGPIE_BRIDGE = 272
M.QUEST_SAMJIT_HWAMYEON = 273
M.QUEST_JUNGYANG_SPRING = 274
M.QUEST_CHUSEOK_OLGESIMNI = 275

-- Festival quests that replay each lunar year.
function M.get_annual(me, id)
    local festival = require('lib.festival')
    local q = me:quest(id)
    festival.reset(q)
    return q
end

local interaction
local function string_split(self, delimiter)
    if interaction == nil then
        interaction = require('lib.interaction')
    end
    return interaction.string_split(self, delimiter)
end

function M.moved_two_steps(me, key)
    local x, y = me:position()
    local stored_x, stored_y, check = string.match(me:var(key) or '', '^(%d+),(%d+),(%d)$')
    if check ~= '1' then
        me:var(key, string.format('%d,%d,1', x, y))
        return false
    else
        me:var(key, string.format('%d,%d,0', x, y))
        return x ~= tonumber(stored_x) or y ~= tonumber(stored_y)
    end
end

function M.red_clay_on_move(me)
    local RED_CLAY_ACHIEVEMENT_ID = 22
    local RED_CLAY_MAX_PROGRESS = 10
    local SOUND_RED_CLAY = 313
    local ACTION_GATHER = 10
    local DURATION_GATHER = 30
    local quest = me:quest(M.QUEST_RED_CLAY)
    if quest == nil or quest:completed() then
        return
    end

    if not M.moved_two_steps(me, 'red_clay_move') then
        return
    end

    local r1 = math.random(1, 1000)
    local s1 = math.random(1, 500)
    local lucky = r1 <= 50 and s1 <= 50
    if lucky then
        if quest:progress() + 1 > RED_CLAY_MAX_PROGRESS then
            me:chat(text('SCRIPT_LIB_QUEST_E11B5DEF'))
            return
        end

        me:action(ACTION_GATHER, DURATION_GATHER, 0)
        me:sound(SOUND_RED_CLAY)
        quest:inc_progress(1)
        me:push_achievement(RED_CLAY_ACHIEVEMENT_ID, text('SCRIPT_LIB_QUEST_CC382176', quest:progress(), id2spell(6009):name()), 6, 1)
        me:chat(text('SCRIPT_LIB_QUEST_07319E6E'))

        local mega_lucky = r1 <= 10 and s1 <= 10
        if mega_lucky then
            sleep(1000)
            me:chat(text('SCRIPT_LIB_QUEST_5936C570'))
            sleep(1000)
            me:chat(text('SCRIPT_LIB_QUEST_C1D4E66C'))
            sleep(1000)
            me:chat(text('SCRIPT_LIB_QUEST_AF6BF2FC'))
            if me:mkitem('여신의방패', 1) ~= nil then
                me:message(text('SCRIPT_LIB_QUEST_ADAEEA69'))
                me:hp(me:maxhp())
                me:mp(me:maxmp())
                broadcast(text('SCRIPT_LIB_QUEST_6A4C749B', me:name()), MESSAGE_TYPE.WORLD, BROADCAST_TYPE.WORLD)
            end
        end
    end
end

--- Chance to find 청심초 when moving on Namgyeong 1-10 (map id 957-966). Quest 192 step 1 or 2, or step 3 without 청심사주.
function M.cheongsimcho_on_move(me)
    local ITEM_CHEONGSIMCHO = '청심초'
    local ITEM_CHEONGSIMSAJU = '청심사주'
    local CHEONGSIMCHO_MAX = 5

    local quest = me:quest(M.QUEST_ALCOHOLIC_DRINK)
    if quest == nil or quest:completed() then
        return
    end
    local step = quest:step()
    if step < 1 or step > 3 then
        return
    end
    if step == 3 and me:has_items(ITEM_CHEONGSIMSAJU, 1) then
        return
    end

    if not M.moved_two_steps(me, 'cheongsimcho_move') then
        return
    end

    local item = me:item(ITEM_CHEONGSIMCHO)
    local count = (item ~= nil) and item:count() or 0
    if count >= CHEONGSIMCHO_MAX then
        return
    end

    if math.random(1, 100) > 10 then
        return
    end

    if me:mkitem(ITEM_CHEONGSIMCHO, 1) == nil then
        return
    end
    local obj = id2item(3109)
    if obj ~= nil then
        me:dialog(obj, text('SCRIPT_LIB_QUEST_EC9C8ECE'), { prev = false, next = false })
    else
        me:chat(text('SCRIPT_LIB_QUEST_EC9C8ECE'))
    end
end

--- Chance to repair Great Wall when moving on 만리장성1-4 (map id 856-859). Consumes 벽돌; 70% success adds progress. Quest 199 step 1.
function M.greatwall_repair_on_move(me)
    local GREATWALL_ACHIEVEMENT_ID = 21

    local quest = me:quest(M.QUEST_GREATWALL)
    if quest == nil or quest:completed() then
        return
    end

    if not M.moved_two_steps(me, 'greatwall_repair_move') then
        return
    end

    if math.random(1, 100) > 9 then
        return
    end

    local btn = me:dialog(nil, text('SCRIPT_LIB_QUEST_F07B866E'), { prev = false, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return
    end

    local brick = me:item('벽돌')
    if brick == nil or brick:count() < 1 then
        me:dialog(nil, text('SCRIPT_LIB_QUEST_7778465F'), { prev = false, next = true })
        return
    end

    if not me:rmitem('벽돌', 1, ITEM_DELETE_TYPE.GIVE) then
        return
    end
    if math.random(1, 100) <= 70 then
        quest:inc_progress(1)
        me:push_achievement(GREATWALL_ACHIEVEMENT_ID, text('SCRIPT_LIB_QUEST_4C982C85', quest:progress()), 7, 1)
        me:dialog(nil, text('SCRIPT_LIB_QUEST_877E011E'), { prev = false, next = true })
    else
        me:dialog(nil, text('SCRIPT_LIB_QUEST_F6E8F17D'), { prev = false, next = true })
    end
end

--- Chance to find 복건성태자 quest toys when moving. Quest 202 step 1. 복건성 -> 상아주사위, 상해1/2/3 -> 오색폭죽, 강서성 -> 청옥팽이.
function M.crown_prince_toys_on_move(me, item_name, msg)
    local quest = me:quest(M.QUEST_FIND_TOYS)
    if quest == nil or quest:step() ~= 1 then
        return
    end

    local item = me:item(item_name)
    if item ~= nil and item:count() >= 1 then
        return
    end

    if not M.moved_two_steps(me, 'crown_prince_toys_move:' .. item_name) then
        return
    end

    local r = math.random(1, 100)
    if r < 50 or r > 55 then
        return
    end

    if me:mkitem(item_name, 1) == nil then
        return
    end
    me:chat(msg)
end

--- Chance to find 인삼/동충하초 when moving. Quest 204 (돈유합의달인) step 1 or 2. 국경지대 -> 인삼, 대방성입구 -> 동충하초.
function M.dongchung_insam_on_move(me, item_name, msg)
    local quest = me:quest(M.QUEST_DONUHAP)
    if quest == nil then
        return
    end
    local step = quest:step()
    if step ~= 1 and step ~= 2 then
        return
    end

    local item = me:item(item_name)
    if item ~= nil and item:count() >= 1 then
        return
    end

    if not M.moved_two_steps(me, 'dongchung_insam_move:' .. item_name) then
        return
    end

    local r = math.random(1, 100)
    if r < 50 or r > 53 then
        return
    end

    if me:mkitem(item_name, 1) == nil then
        return
    end
    me:chat(msg)
end

--- Bury 귀신퇴치부적 in 귀기서린집 when moving. Quest 206 step 1 or 3. 10% chance on tile change: consume 1 부적, inc_progress(1).
function M.ghost_talisman_on_move(me)
    local quest = me:quest(M.QUEST_GHOST)
    if quest == nil then
        return
    end
    local step = quest:step()
    if step ~= 1 and step ~= 3 then
        return
    end

    local item = me:item('귀신퇴치부적')
    if item == nil or item:count() < 1 then
        return
    end

    if not M.moved_two_steps(me, 'ghost_talisman_move') then
        return
    end

    if math.random(1, 100) > 10 then
        return
    end

    if not me:rmitem('귀신퇴치부적', 1, ITEM_DELETE_TYPE.GIVE) then
        return
    end
    quest:inc_progress(1)
    me:dialog(nil, text('SCRIPT_LIB_QUEST_834D9D69'), { prev = false, next = true })
end

function M.goddess_dew_on_move(me)
    local ITEM_DEW = '여신의이슬'
    local DEW_ACHIEVEMENT_ID = 42
    local TOTEM_WATER_MAX = 50
    local TOTEM_WATER_MADE = TOTEM_WATER_MAX + 1

    local quest = me:quest(M.QUEST_TOTEM_CLOTHES)
    if quest == nil or quest:completed() then
        return
    end
    if quest:step() ~= 1 then
        return
    end

    local item = me:item(ITEM_DEW)
    if item ~= nil and item:count() > 0 then
        return
    end

    local legacy = string_split(quest:param() or '', ',')
    if #legacy == 4 then
        quest:progress(tonumber(legacy[4]) or 0)
        quest:param('')
    end

    local water = quest:progress()
    if water >= TOTEM_WATER_MADE then
        quest:progress(0)
        return
    end
    if water < TOTEM_WATER_MAX then
        if not M.moved_two_steps(me, 'goddess_dew_move') then
            return
        end

        if math.random(1, 100) > 10 then
            return
        end

        water = water + 1
        quest:progress(water)

        if water < TOTEM_WATER_MAX then
            if math.random(1, 10) <= 9 then
                me:push_achievement(DEW_ACHIEVEMENT_ID, text('SCRIPT_LIB_QUEST_972CF763', water), 7, 16)
                me:dialog(nil, text('SCRIPT_LIB_QUEST_4B9C07BC'), { prev = false, next = true })
            else
                water = water - 1
                quest:progress(water)
                me:dialog(nil, text('SCRIPT_LIB_QUEST_78459CC9'), { prev = false, next = true })
            end
            return
        end
    end

    if me:mkitem(ITEM_DEW, 1) == nil then
        me:message(text('SCRIPT_LIB_QUEST_C5169C3D'))
        return
    end
    quest:progress(TOTEM_WATER_MADE)
    me:push_achievement(DEW_ACHIEVEMENT_ID, text('SCRIPT_LIB_QUEST_04C01D2E'), 7, 16)
    me:dialog(nil, text('SCRIPT_LIB_QUEST_7B7B7895'), { prev = false, next = true })
end

function M.manrihyang_seed_on_move(me)
    local ITEM_SEED = '만리향씨앗'
    local SEED_ACHIEVEMENT_ID = 35

    local quest = me:quest(M.QUEST_DOJAEYOUNG_HERB)
    if quest == nil then
        return
    end
    if quest:step() ~= 6 then
        return
    end

    local seed_item = me:item(ITEM_SEED)
    if seed_item == nil or seed_item:count() < 1 then
        return
    end

    if not M.moved_two_steps(me, 'manrihyang_seed_move') then
        return
    end

    local r = math.random(1, 100)
    if r < 40 or r > 70 then
        return
    end

    if not me:rmitem(ITEM_SEED, 1, ITEM_DELETE_TYPE.GIVE) then
        return
    end

    if math.random(1, 10) <= 9 then
        quest:inc_progress(1)
        local count = quest:progress()
        me:push_achievement(SEED_ACHIEVEMENT_ID, text('SCRIPT_LIB_QUEST_6124836E', count), 7, 3)
        me:dialog(nil, text('SCRIPT_LIB_QUEST_FE4134A7'))
    else
        me:dialog(nil, text('SCRIPT_LIB_QUEST_909D2E1E'))
    end
end

local TREASURE_SPOTS = {
    { map = '도삭산801층', x = 32, y = 4 },
    { map = '도삭산801층', x = 4, y = 5 },
    { map = '도삭산804층', x = 30, y = 11 },
    { map = '도삭산804층', x = 4, y = 17 },
    { map = '도삭산805층', x = 27, y = 4 },
    { map = '도삭산805층', x = 4, y = 7 },
    { map = '도삭산810층', x = 3, y = 20 },
    { map = '도삭산810층', x = 20, y = 4 },
    { map = '도삭산812층', x = 6, y = 33 },
    { map = '도삭산812층', x = 16, y = 3 },
}

local function parse_treasure_spot(param)
    local map, x, y = string.match(param or '', '^([^,]+),(%d+),(%d+)$')
    if map == nil then
        return nil
    else
        return { map = map, x = tonumber(x), y = tonumber(y) }
    end
end

local function treasure_stage(quest)
    if quest == nil or quest:completed() then
        return nil
    elseif quest:step() == 1 then
        return 'map'
    elseif quest:step() == 2 and quest:param() == 'got' then
        return 'found'
    elseif quest:step() == 2 then
        return 'spot'
    else
        return nil
    end
end

function M.mountain_treasure_spot(me)
    local quest = me:quest(M.QUEST_MOUNTAIN_GOD)
    local stage = treasure_stage(quest)
    if stage == 'spot' then
        local spot = parse_treasure_spot(quest:param())
        if spot == nil then
            spot = TREASURE_SPOTS[math.random(1, #TREASURE_SPOTS)]
            quest:param(string.format('%s,%d,%d', spot.map, spot.x, spot.y))
        end
        return spot
    elseif stage == 'found' then
        return 'got'
    else
        return nil
    end
end

function M.mountain_treasure_map_on_move(me)
    local stage = treasure_stage(me:quest(M.QUEST_MOUNTAIN_GOD))
    if stage ~= 'map' and stage ~= 'spot' then
        return
    end

    if not M.moved_two_steps(me, 'mountain_treasure_move') then
        return
    end

    local r = math.random(1, 100)
    local rate = math.random(1, 100)
    if r > 3 or rate > 5 then
        return
    end

    if me:item('산신의보물지도') ~= nil then
        return
    end

    if me:mkitem('산신의보물지도', 1) == nil then
        return
    end

    me:dialog(id2item(10134), text('SCRIPT_LIB_QUEST_75E6951E'), { prev = false, next = false })
end

--- When at the treasure location (quest param "map,x,y"), give 산신의비단 and set param to "got". M.QUEST_MOUNTAIN_GOD step 2.
function M.mountain_treasure_fabric_on_move(me)
    local quest = me:quest(M.QUEST_MOUNTAIN_GOD)
    if treasure_stage(quest) ~= 'spot' then
        return
    end

    local spot = parse_treasure_spot(quest:param())
    local map = me:map()
    local x, y = me:position()
    if spot == nil or map == nil or not map:model():named(spot.map) or x ~= spot.x or y ~= spot.y then
        return
    end

    local code = me:exchange({ ['item'] = { ['산신의보물지도'] = 1 } }, { ['item'] = { ['산신의비단'] = 1 } })
    if code ~= enum.exchange_result.OK then
        return
    end

    quest:param('got')
    me:dialog(nil, text('SCRIPT_LIB_QUEST_741B7305', id2item(20157):name()), { prev = false, next = true })
end

M.KING_TARGETS = {
    [M.QUEST_KING_GOGURYEO] = {
        { max_level = 69, mobs = { 325, 326, 327, 334, 333, 1118, 1117, 1151 } },
        { max_level = 89, mobs = { 346, 347, 1153, 1154, 360, 362, 361 } },
        { mobs = { 383, 384, 385 } },
    },
    [M.QUEST_KING_BUYEO] = {
        { max_level = 69, mobs = { 325, 326, 327, 337, 339, 340, 338, 341 } },
        { max_level = 89, mobs = { 352, 1152, 353, 354, 366, 368, 367 } },
        { mobs = { 386, 387, 388 } },
    },
    [M.QUEST_KING_JANGAN] = {
        { max_level = 70, mobs = { 136, 138, 141, 142, 144, 145, 146, 538, 148, 539 } },
        { max_level = 85, mobs = { 1036, 1037, 538, 148, 539 } },
        { mobs = { 1036, 1037, 1143, 1145, 1144 } },
    },
}

function M.king_targets(quest_id, level)
    local brackets = M.KING_TARGETS[quest_id]
    if brackets == nil then
        return nil
    end
    for _, bracket in ipairs(brackets) do
        if bracket.max_level == nil or level <= bracket.max_level then
            return bracket.mobs
        end
    end
    return nil
end

function M.king_on_mob_kill(me, mobs)
    if me == nil or mobs == nil or #mobs == 0 then
        return
    end
    local killed = mobs[1]:model()
    local killed_id = killed:id()
    local killed_name = killed:name()
    for qid in pairs(M.KING_TARGETS) do
        local quest = me:quest(qid)
        if quest ~= nil and quest:step() == 1 then
            local param = quest:param() or ''
            local token = param:match('^([^,]+)') or param
            local target_id = tonumber(token)
            local matched = false
            if target_id ~= nil then
                matched = target_id == killed_id
            else
                matched = token == killed_name
            end
            if matched and quest:progress() < 1 then
                quest:inc_progress(1)
                break
            end
        end
    end
end

-- Legacy alias; prefer king_on_mob_kill(me, mobs)
function M.king_on_mob_die(mob, you)
    if you == nil then
        return
    end
    M.king_on_mob_kill(you, { mob })
end

function M.king_dialog(me, npc, opts)
    if me:level() < opts.min_level then
        me:dialog(npc, text('SCRIPT_LIB_QUEST_B100D645'), { prev = false, next = true })
        return
    end
    if opts.nation ~= nil and me:nation() ~= opts.nation then
        me:dialog(npc, opts.nation_reject_msg or text('SCRIPT_LIB_QUEST_AC62DC29'), { prev = false, next = true })
        return
    end

    local quest = me:quest(opts.quest_id)
    local btn

    if quest == nil or quest:step() == 0 then
        ::KING_START0::
        btn = me:dialog(npc, text('SCRIPT_LIB_QUEST_AD159590'), { prev = false, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        ::KING_START1::
        btn = me:dialog(npc, text('SCRIPT_LIB_QUEST_E2C8C462'),
            { prev = true, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        if btn == DIALOG_RESULT.PREV then
            goto KING_START0
        end
        local sel, lb = me:list(npc, text('SCRIPT_LIB_QUEST_99FF5EDA'), { text('SCRIPT_LIB_QUEST_D0AB6645'), text('SCRIPT_LIB_QUEST_3437609A') })
        if lb == DIALOG_RESULT.QUIT then
            return
        end
        if sel == nil or sel ~= 1 then
            return
        end

        local level = me:level()
        local pool = M.king_targets(opts.quest_id, level)
        if pool == nil or #pool == 0 then
            me:dialog(npc, text('SCRIPT_LIB_QUEST_B724D0BE'), { prev = false, next = true })
            return
        end
        local idx = math.random(1, #pool)
        local mob_id = pool[idx]
        local mob_model = id2mob(mob_id)
        if mob_model == nil then
            me:dialog(npc, text('SCRIPT_LIB_QUEST_B724D0BE'), { prev = false, next = true })
            return
        end
        local mob_name = mob_model:name()

        if quest == nil then
            quest = me:start_quest(opts.quest_id)
            if quest == nil then
                me:dialog(npc, text('SCRIPT_LIB_QUEST_C6060FF7'), { prev = false, next = true })
                return
            end
        end
        quest:step(1)
        quest:param(tostring(mob_id))
        quest:progress(0)
        me:push_achievement(opts.achievement_id, text('SCRIPT_LIB_QUEST_EA9B79AC', opts.king_name, mob_name),
            6, 17)
        me:dialog(npc,
            text('SCRIPT_LIB_QUEST_E45083DE', mob_name),
            { prev = false, next = true })
        return
    end

    if quest:step() == 1 then
        if quest:progress() == 0 then
            local token = quest:param() or ''
            local target_id = tonumber(token)
            local target_model = target_id and id2mob(target_id) or name2mob(token)
            local mob_name = target_model and target_model:name() or token
            btn = me:dialog(npc, text('SCRIPT_LIB_QUEST_88BCEFBB', mob_name, mob_name),
                { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end

            local sel, btn = me:list(npc, text('SCRIPT_LIB_QUEST_B098894F'), { text('SCRIPT_LIB_QUEST_67FD7E42'), text('SCRIPT_LIB_QUEST_C9694ACA') })
            if btn == DIALOG_RESULT.QUIT then
                return
            end

            if sel ~= 1 then
                return
            end

            btn = me:dialog(npc, text('SCRIPT_LIB_QUEST_30071CFD'), { prev = false, next = true })
            me:sound(69)
            me:effect(13)
            me:buff('왕의저주', opts.curse_sec)
            me:erase_achievement(opts.achievement_id)
            quest:step(0)
            quest:param('')
            quest:progress(0)
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            me:dialog(npc, text('SCRIPT_LIB_QUEST_32F06E69'), { prev = false, next = false })
            return
        end

        local token = quest:param() or ''
        local target_id = tonumber(token)
        local mob_model = target_id and id2mob(target_id) or name2mob(token)
        local base_exp = (mob_model ~= nil) and mob_model:exp() or 0
        local exp_amount = math.floor(base_exp * 10)
        btn = me:dialog(npc, text('SCRIPT_LIB_QUEST_220CBFD2', tostring(exp_amount)),
            { prev = false, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        quest:step(0)
        quest:param('')
        quest:progress(0)
        me:add_exp(exp_amount)
        me:dialog(npc, text('SCRIPT_LIB_QUEST_62361B36'), { prev = false, next = true })
    end
end

function M.shark_bribe_state(q)
    local anger_end, rest = string.match(q:param() or '', '^(%d+)(.*)$')
    return tonumber(anger_end), rest == ',bribed'
end

function M.set_shark_bribe_state(q, anger_end, bribed)
    q:param(tostring(anger_end) .. (bribed and ',bribed' or ''))
end

return M
