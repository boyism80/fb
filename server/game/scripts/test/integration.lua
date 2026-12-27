-- Integration test helpers invoked from bots via:
--   /스크립트 test/integration <func> <step> [args...]
--
-- Design: every verify_* function is atomic — snapshot, act, and assert happen
-- inside a single call so no cross-invocation state (no _G) is required.
-- Results are reported as chat for scripts/integration/lib/script_step.lua:
--   CL:PASS:<step> [detail]
--   CL:FAIL:<step> [detail]
local spell = require('lib.spell')
local server = require('lib.server')
local whale = require('lib.whale')

local HIT = 500
local ACTOR_FROM_MAP = 2389
local ACTOR_TO_MAP = 2391
local ACTOR_INSTANCE_MAP = 2390
local ACTOR_BUFF_SEC = 20
local BLIND_SEC = 60

local function report(me, ok, step, detail)
    local prefix = ok and 'CL:PASS:' or 'CL:FAIL:'
    local message = prefix .. tostring(step)
    if detail ~= nil and detail ~= '' then
        message = message .. ' ' .. detail
    end
    me:chat(message)
end

local function find_mob(me, oid)
    oid = tonumber(oid)
    if oid == nil then
        return nil
    end

    local map = me:map()
    if map == nil then
        return nil
    end

    for _, obj in pairs(map:objects(OBJECT_TYPE.MOB)) do
        if obj:oid() == oid then
            return obj
        end
    end
    return nil
end

local function free_tile(me, map, x, y)
    for distance = 4, 2, -1 do
        for dx = -distance, distance do
            for _, dy in ipairs({ distance - math.abs(dx), math.abs(dx) - distance }) do
                local tx, ty = x + dx, y + dy
                if tx >= 0 and ty >= 0 and map:movable(me, tx, ty) then
                    return tx, ty
                end
            end
        end
    end
    return nil
end

local function buff_left(obj, name)
    for _, buff in pairs(obj:buffs()) do
        if buff:model():named(name) then
            return buff:time()
        end
    end
    return 0
end

local function alive_count(map, type, name)
    local count = 0
    for _, obj in pairs(map:objects(type)) do
        if (name == nil or obj:name() == name) and (type ~= OBJECT_TYPE.MOB or (obj:hp() or 0) > 0) then
            count = count + 1
        end
    end
    return count
end

local function harden(mob, extra_hp)
    mob:buff_hp(extra_hp or 10000)
    mob:hp(mob:maxhp())
end

local function spawn_blind(me, mob_name, x, y)
    local mob = me:map():spawn_mob(mob_name, x, y)
    if mob == nil then
        return nil
    end
    mob:buff('절망', BLIND_SEC, me)
    harden(mob)
    return mob
end

local function spawn_bait(me, mob, x, y)
    local bait = me:spawn_mob('다람쥐', x, y)
    if bait == nil then
        return nil
    end
    bait:buff('마비', BLIND_SEC, me)
    harden(bait, 100000)
    bait:damage_to(mob, 1, { critical = false, rate = 1.0, physical = true, fixed = true })
    return bait
end

local function wait_struck(victim, before, wait_ms)
    for _ = 1, wait_ms // 100 do
        if victim:hp() < before then
            return true
        end
        sleep(100)
    end
    return false
end

local function explorer_snapshot(me, quest_ids)
    local quests = {}
    for id in tostring(quest_ids or ''):gmatch('%d+') do
        local q = me:quest(tonumber(id))
        local state = 'none'
        if q ~= nil then
            state = tostring(q:step()) .. (q:completed() and '!' or '')
        end
        table.insert(quests, id .. ':' .. state)
    end

    local counts = {}
    for _, item in pairs(me:items()) do
        local name = item:model():name()
        counts[name] = (counts[name] or 0) + item:count()
    end
    local items = {}
    for name, count in pairs(counts) do
        table.insert(items, name .. '=' .. count)
    end
    table.sort(items)

    local map = me:map()
    local map_id = map ~= nil and map:id() or 0
    return string.format('q=%s;m=%d;map=%d;i=%s',
        table.concat(quests, ','), me:money(), map_id, table.concat(items, ','))
end

-- spec: ';'-separated parts, applied in this order:
--   'clear'                   empty the inventory and remove every quest in lib.quest
--   'i=<name>=<count>,...'    create items
--   'q=<id>:<state>,...'      quest state as in snapshot ('none', '<step>', '<step>!')
--   'm=<money>'               set the money
--   'fill'                    fill every empty inventory slot with 목도
-- Returns an error message, or nil on success.
local function apply_state(me, spec)
    local parts = {}
    for part in tostring(spec or ''):gmatch('[^;]+') do
        parts[part:match('^(%a+)') or part] = part
    end

    if parts.clear ~= nil then
        for slot, item in pairs(me:items()) do
            me:rmitem(slot, item:count())
        end
        -- NPC scripts also touch quests the seed does not name, and those must not leak
        -- into the next path.
        for name, id in pairs(require('lib.quest')) do
            if name:match('^QUEST_') and type(id) == 'number' then
                me:remove_quest(id)
            end
        end
        -- Bots are created with a random gender, and some rewards depend on it.
        me:gender(GENDER.MALE)
        me:rmspell()
    end
    if parts.i ~= nil then
        for name, count in parts.i:sub(3):gmatch('([^,=]+)=(%d+)') do
            if me:mkitem(name, tonumber(count)) == nil then
                return 'cannot create ' .. name
            end
        end
    end
    if parts.q ~= nil then
        for id, state in parts.q:sub(3):gmatch('(%d+):([^,]+)') do
            id = tonumber(id)
            me:remove_quest(id)
            if state ~= 'none' then
                local q = me:start_quest(id)
                if q == nil then
                    return 'cannot start quest ' .. id
                end
                q:step(tonumber(state:match('%d+')))
                if state:sub(-1) == '!' then
                    q:complete()
                end
            end
        end
    end
    if parts.m ~= nil then
        me:money(tonumber(parts.m:sub(3)))
    end
    if parts.fill ~= nil then
        for _ = 1, 52 do
            if me:mkitem('목도', 1) == nil then
                break
            end
        end
    end
    return nil
end

-- Links two parts to a body and sets its parts mode.
-- mode: 'PARTS' (default) or 'BODY'.

-- PARTS: hitting a part damages the part and forwards to the body.
-- BODY:  hitting a part damages only the body; part HP is unchanged.

-- Body with parts ignores direct hits.

-- PARTS death: kill p1 only → body survives; kill p2 → body dies.
-- BODY death: damage through part until body dies; part never dies alone first.

-- PHYSICAL / MAGIC damage resist (C++ calculate_damage path, fixed=false).
-- value '1.0' → HP unchanged; '0.0' → HP decreased.

-- SPELL gate: with SPELL=1.0 magic skill damage must not apply.
-- Mimics spell.damage's resisted(SPELL) check before damage_to.

-- Cross-type: PHYSICAL resist must not affect magic damage and vice versa.

return {
    link_parts = function(me, step, body_oid, p1_oid, p2_oid, mode)
        local body = find_mob(me, body_oid)
        local p1   = find_mob(me, p1_oid)
        local p2   = find_mob(me, p2_oid)
        if body == nil or p1 == nil or p2 == nil then
            return report(me, false, step, 'mob not found')
        end

        local parts_mode = (mode == 'BODY') and MOB_PARTS_MODE.BODY or MOB_PARTS_MODE.PARTS
        body:parts_mode(parts_mode)

        if body:parts(p1) == false then
            return report(me, false, step, 'link p1 failed')
        end
        if body:parts(p2) == false then
            return report(me, false, step, 'link p2 failed')
        end

        harden(p1, 10000)
        harden(p2, 10000)
        if parts_mode == MOB_PARTS_MODE.BODY then
            harden(body, 10000)
        end

        report(me, true, step, string.format('body=%d p1=%d p2=%d', body:oid(), p1:oid(), p2:oid()))
    end,

    verify_parts_hit = function(me, step, body_oid, part_oid, mode)
        local body = find_mob(me, body_oid)
        local part = find_mob(me, part_oid)
        if body == nil or part == nil then
            return report(me, false, step, 'mob not found')
        end

        local before_part = part:hp()
        local before_body = body:hp()

        me:damage_to(part, HIT, { critical = false, rate = 1.0, physical = true, fixed = true })

        local after_part = part:hp()
        local after_body = body:hp()

        if mode == 'BODY' then
            if after_body >= before_body then
                return report(me, false, step, 'body HP not decreased')
            end
            if after_part ~= before_part then
                return report(me, false, step, 'part HP changed in BODY mode')
            end
        else
            if after_part >= before_part then
                return report(me, false, step, 'part HP not decreased')
            end
            if after_body >= before_body then
                return report(me, false, step, 'body HP not forwarded')
            end
        end

        report(me, true, step)
    end,

    verify_body_hp_from_parts = function(me, step, body_oid)
        local body = find_mob(me, body_oid)
        if body == nil then
            return report(me, false, step, 'mob not found')
        end

        local parts = body:parts()
        if parts == nil or #parts == 0 then
            return report(me, false, step, 'body has no parts')
        end

        body:heal(body:maxhp())

        local hp = 0
        local maxhp = 0
        for _, part in ipairs(parts) do
            hp = hp + part:hp()
            maxhp = maxhp + part:maxhp()
        end
        if body:hp() ~= hp or body:maxhp() ~= maxhp then
            return report(me, false, step, string.format('body=%d/%d parts=%d/%d', body:hp(), body:maxhp(), hp, maxhp))
        end
        report(me, true, step)
    end,

    verify_body_direct_ignored = function(me, step, body_oid)
        local body = find_mob(me, body_oid)
        if body == nil then
            return report(me, false, step, 'mob not found')
        end

        local parts = body:parts()
        if parts == nil or #parts == 0 then
            return report(me, false, step, 'body has no parts')
        end

        local before = body:hp()
        me:damage_to(body, HIT, { critical = false, rate = 1.0, physical = true, fixed = true })
        if body:hp() ~= before then
            return report(me, false, step, 'body took direct damage')
        end
        report(me, true, step)
    end,

    verify_body_direct_hit = function(me, step, body_oid)
        local body = find_mob(me, body_oid)
        if body == nil then
            return report(me, false, step, 'mob not found')
        end

        local before = body:hp()
        me:damage_to(body, HIT, { critical = false, rate = 1.0, physical = true, fixed = true })
        if body:hp() >= before then
            return report(me, false, step, 'body took no direct damage')
        end
        report(me, true, step)
    end,

    verify_hitbox_search = function(me, step, body_oid, p1_oid, p2_oid)
        local body = find_mob(me, body_oid)
        local p1   = find_mob(me, p1_oid)
        local p2   = find_mob(me, p2_oid)
        if body == nil or p1 == nil or p2 == nil then
            return report(me, false, step, 'mob not found')
        end

        local x, y = p1:position()
        p2:position(x + 1, y)
        p2:direction(DIRECTION.LEFT)
        local front = p2:front(OBJECT_TYPE.MOB)
        if front == nil or front:oid() ~= body:oid() then
            return report(me, false, step, 'facing a part did not reach the body')
        end

        if me:map():movable(me, x, y) then
            return report(me, false, step, 'part does not block its tile')
        end

        local found = 0
        for _, obj in pairs(me:nears(OBJECT_TYPE.MOB)) do
            if obj:oid() == p1:oid() or obj:oid() == p2:oid() then
                return report(me, false, step, 'area search returned a part')
            end
            if obj:oid() == body:oid() then
                found = found + 1
            end
        end
        if found ~= 1 then
            return report(me, false, step, 'area search returned the body ' .. found .. ' times')
        end
        report(me, true, step)
    end,

    verify_parts_death = function(me, step, body_oid, p1_oid, p2_oid, mode)
        local body = find_mob(me, body_oid)
        local p1   = find_mob(me, p1_oid)
        local p2   = find_mob(me, p2_oid)
        if body == nil or p1 == nil or p2 == nil then
            return report(me, false, step, 'mob not found')
        end

        if mode == 'BODY' then
            while body:hp() > 0 do
                me:damage_to(p1, HIT, { critical = false, rate = 1.0, physical = true, fixed = true })
                if find_mob(me, p1_oid) == nil and find_mob(me, body_oid) ~= nil then
                    return report(me, false, step, 'part died independently in BODY mode')
                end
                body = find_mob(me, body_oid)
                p1   = find_mob(me, p1_oid)
                if body == nil then
                    break
                end
            end
            if find_mob(me, body_oid) ~= nil then
                return report(me, false, step, 'body still alive')
            end
            return report(me, true, step)
        end

        -- PARTS: drain p1 completely.
        while p1 ~= nil and p1:hp() > 0 do
            me:damage_to(p1, HIT, { critical = false, rate = 1.0, physical = true, fixed = true })
            p1 = find_mob(me, p1_oid)
        end
        if find_mob(me, p1_oid) ~= nil then
            return report(me, false, step, 'part1 still alive')
        end
        if find_mob(me, body_oid) == nil then
            return report(me, false, step, 'body died before all parts')
        end

        p2 = find_mob(me, p2_oid)
        while p2 ~= nil and p2:hp() > 0 do
            me:damage_to(p2, HIT, { critical = false, rate = 1.0, physical = true, fixed = true })
            p2 = find_mob(me, p2_oid)
        end
        if find_mob(me, body_oid) ~= nil then
            return report(me, false, step, 'body still alive after all parts')
        end

        report(me, true, step)
    end,

    verify_damage_resist = function(me, step, oid, resist_type, value)
        local mob = find_mob(me, oid)
        if mob == nil then
            return report(me, false, step, 'mob not found')
        end

        local rtype = RESIST[resist_type]
        if rtype == nil then
            return report(me, false, step, 'unknown resist type')
        end

        local physical = (resist_type == 'PHYSICAL')
        mob:buff_resist(rtype, tonumber(value) or 0.0)
        harden(mob, 100000)

        local before = mob:hp()
        me:damage_to(mob, 2000, { critical = false, rate = 1.0, physical = physical, fixed = false })
        local after = mob:hp()

        local expect_block = (tonumber(value) or 0) >= 1.0
        if expect_block then
            if after ~= before then
                return report(me, false, step, string.format('expected block before=%s after=%s', before, after))
            end
        else
            if after >= before then
                return report(me, false, step, string.format('expected damage before=%s after=%s', before, after))
            end
        end

        report(me, true, step)
    end,

    verify_spell_gate = function(me, step, oid, value)
        local mob = find_mob(me, oid)
        if mob == nil then
            return report(me, false, step, 'mob not found')
        end

        mob:buff_resist(RESIST.SPELL, tonumber(value) or 0.0)
        harden(mob, 100000)

        local before = mob:hp()
        if not spell.resisted(mob, RESIST.SPELL) then
            me:damage_to(mob, 2000, { critical = false, rate = 1.0, physical = false, fixed = false })
        end
        local after = mob:hp()

        local expect_block = (tonumber(value) or 0) >= 1.0
        if expect_block then
            if after ~= before then
                return report(me, false, step, 'SPELL did not block')
            end
        else
            if after >= before then
                return report(me, false, step, 'SPELL blocked unexpectedly')
            end
        end

        report(me, true, step)
    end,

    verify_cross_type = function(me, step, oid)
        local mob = find_mob(me, oid)
        if mob == nil then
            return report(me, false, step, 'mob not found')
        end

        harden(mob, 100000)

        mob:buff_resist(RESIST.PHYSICAL, 1.0)
        mob:buff_resist(RESIST.MAGIC, 0.0)
        local before = mob:hp()
        me:damage_to(mob, 2000, { critical = false, rate = 1.0, physical = false, fixed = false })
        if mob:hp() >= before then
            return report(me, false, step, 'PHYSICAL resist blocked magic')
        end

        mob:buff_resist(RESIST.PHYSICAL, 0.0)
        mob:buff_resist(RESIST.MAGIC, 1.0)
        harden(mob, 100000)
        before = mob:hp()
        me:damage_to(mob, 2000, { critical = false, rate = 1.0, physical = true, fixed = false })
        if mob:hp() >= before then
            return report(me, false, step, 'MAGIC resist blocked physical')
        end

        -- SPELL=1.0 must not block physical damage_to (gate is Lua-only).
        mob:buff_resist(RESIST.SPELL, 1.0)
        mob:buff_resist(RESIST.PHYSICAL, 0.0)
        harden(mob, 100000)
        before = mob:hp()
        me:damage_to(mob, 2000, { critical = false, rate = 1.0, physical = true, fixed = false })
        if mob:hp() >= before then
            return report(me, false, step, 'SPELL resist blocked physical')
        end

        report(me, true, step)
    end,

    verify_gate = function(me, step, resist_type, value)
        local rtype = RESIST[resist_type]
        if rtype == nil then
            return report(me, false, step, 'unknown resist type: ' .. tostring(resist_type))
        end

        local x, y   = me:position()
        local target = me:spawn_mob('다람쥐', x, y, { owned = false })
        if target == nil then
            return report(me, false, step, 'spawn failed')
        end

        target:buff_resist(rtype, tonumber(value) or 0.0)

        local final = target:resist(rtype)
        local expected
        if final >= 1.0 then
            expected = true
        elseif final <= 0.0 then
            expected = false
        else
            target:destroy()
            return report(me, true, step, 'non-deterministic range skipped')
        end

        local ok = true
        for _ = 1, 50 do
            if spell.resisted(target, rtype) ~= expected then
                ok = false
                break
            end
        end

        target:destroy()
        report(me, ok, step)
    end,

    verify_debuff_resist = function(me, step, oid, value)
        local mob = find_mob(me, oid)
        local sp  = id2spell(3052)
        if mob == nil or sp == nil then
            return report(me, false, step, 'mob or spell not found')
        end

        mob:buff_resist(RESIST.SPELL, tonumber(value) or 0.0)
        me:mp(me:maxmp())
        local target = spell.debuff_cast(me, mob, sp, { mp = 1, sound = 70, effect = 1 })
        local resisted = (tonumber(value) or 0) >= 1.0
        if (target == nil) ~= resisted then
            return report(me, false, step, resisted and 'not resisted' or 'resisted unexpectedly')
        end

        report(me, true, step)
    end,

    count_spell_landed = function(me, step, mob_name, spell_name, count)
        local sp = name2spell(spell_name)
        if sp == nil or me:mkspell(spell_name) == nil and me:spell(spell_name) == nil then
            return report(me, false, step, 'cannot learn ' .. tostring(spell_name))
        end

        local x, y   = me:position()
        local resist = 0
        local landed = 0
        for _ = 1, tonumber(count) do
            local mob = me:spawn_mob(mob_name, x, y + 1, { owned = false })
            if mob == nil then
                return report(me, false, step, 'cannot spawn ' .. tostring(mob_name))
            end

            resist = mob:spell_resist(sp)
            me:mp(me:maxmp())
            me:spell(spell_name):delay(0)
            me:cast(mob, spell_name)
            if mob:isbuff(spell_name) then
                landed = landed + 1
            end
            mob:destroy()
        end
        me:spell(spell_name):delay(0)
        report(me, true, step, string.format('%d %.2f', landed, resist))
    end,

    verify_buff_refused = function(me, step)
        local x, y   = me:position()
        local target = me:spawn_mob('다람쥐', x, y, { owned = false })
        if target == nil then
            return report(me, false, step, 'spawn failed')
        end

        local first  = target:buff('마비', 20, me)
        local second = target:buff('마비', 5, me)
        local left   = 0
        for _, buff in pairs(target:buffs()) do
            if buff:model():named('마비') then
                left = buff:time()
            end
        end
        target:destroy()

        if first ~= nil and second == nil and left > 5 then
            report(me, true, step)
        else
            report(me, false, step, string.format('first=%s second=%s left=%s', tostring(first ~= nil), tostring(second ~= nil), tostring(left)))
        end
    end,

    verify_clamp = function(me, step)
        local x, y   = me:position()
        local target = me:spawn_mob('다람쥐', x, y, { owned = false })
        if target == nil then
            return report(me, false, step, 'spawn failed')
        end

        target:buff_resist(RESIST.PHYSICAL, 2.0)
        local hi = target:resist(RESIST.PHYSICAL)
        target:buff_resist(RESIST.PHYSICAL, -1.0)
        local lo = target:resist(RESIST.PHYSICAL)

        target:destroy()

        if hi == 1.0 and lo == 0.0 then
            report(me, true, step)
        else
            report(me, false, step, string.format('hi=%.2f lo=%.2f', hi, lo))
        end
    end,

    verify_link_reject = function(me, step, case)
        local x, y = me:position()
        local ok   = false

        if case == 'self' then
            local b = me:spawn_mob('다람쥐', x, y, { owned = false })
            ok = (b:parts(b) == false)
            b:destroy()
        elseif case == 'already_linked' then
            local a = me:spawn_mob('다람쥐', x, y, { owned = false })
            local b = me:spawn_mob('다람쥐', x, y, { owned = false })
            local p = me:spawn_mob('토끼', x, y, { owned = false })
            a:parts(p)
            ok = (b:parts(p) == false)
            a:destroy()
            b:destroy()
        elseif case == 'nested' then
            local a = me:spawn_mob('다람쥐', x, y, { owned = false })
            local b = me:spawn_mob('다람쥐', x, y, { owned = false })
            local p = me:spawn_mob('토끼', x, y, { owned = false })
            a:parts(p)
            ok = (b:parts(a) == false)
            a:destroy()
            b:destroy()
        elseif case == 'part_as_body' then
            local a = me:spawn_mob('다람쥐', x, y, { owned = false })
            local p = me:spawn_mob('토끼', x, y, { owned = false })
            local q = me:spawn_mob('토끼', x, y, { owned = false })
            a:parts(p)
            ok = (p:parts(q) == false)
            a:destroy()
            q:destroy()
        else
            return report(me, false, step, 'unknown case: ' .. tostring(case))
        end

        report(me, ok, step)
    end,

    explode = function(me, step)
        error('integration boom')
    end,

    verify_super_hide = function(me, step, expect)
        local want   = expect == '1'
        local hidden = me:super_hide() == true
        local cloack = me:state() == STATE.CLOACK
        if want then
            if hidden == false or cloack == false then
                return report(me, false, step, string.format('hide=%s cloack=%s', tostring(hidden), tostring(cloack)))
            end
        else
            if hidden or cloack then
                return report(me, false, step, 'still hidden')
            end
        end
        report(me, true, step)
    end,

    clear_super_hide = function(me, step)
        me:super_hide(false)
        me:state(STATE.NORMAL)
        if me:super_hide() == true or me:state() == STATE.CLOACK then
            return report(me, false, step, 'still hidden')
        end
        report(me, true, step)
    end,

    verify_position = function(me, step, map_id, x, y)
        local map = me:map()
        local now_x, now_y = me:position()
        local now_map = map ~= nil and map:model():id() or 0
        if now_map ~= tonumber(map_id) or now_x ~= tonumber(x) or now_y ~= tonumber(y) then
            return report(me, false, step, string.format('map=%d x=%d y=%d', now_map, now_x, now_y))
        end
        report(me, true, step)
    end,

    set_weapon_damage = function(me, step, value)
        me:weapon_damage(tonumber(value))
        report(me, me:weapon_damage() == tonumber(value), step)
    end,

    verify_weapon_damage = function(me, step, expected)
        local want = tonumber(expected)
        local now  = me:weapon_damage()
        if now ~= want then
            return report(me, false, step, string.format('weapon_damage=%s expected=%s', tostring(now), tostring(want)))
        end
        report(me, true, step)
    end,

    verify_map_instance = function(me, step, expected)
        local map = me:map()
        if map == nil then
            return report(me, false, step, 'no map')
        end
        local now = map:instance()
        if now ~= (expected == '1') then
            return report(me, false, step, string.format('instance=%s slot=%s', tostring(now), tostring(map:slot())))
        end
        report(me, true, step)
    end,

    verify_map_active = function(me, step, name)
        local map = name2map(name)
        if map == nil or map:active() ~= true then
            return report(me, false, step, 'not hosted here: ' .. tostring(name))
        end
        report(me, true, step)
    end,

    verify_cardinal_active = function(me, step, direction)
        local map = me:map()
        if map == nil or map:model() == nil then
            return report(me, false, step, 'no map')
        end
        local cardinal = map:model():root():cardinal(CARDINAL_DIRECTION[direction])
        if cardinal == nil or cardinal[1] == nil then
            return report(me, false, step, 'no cardinal ' .. tostring(direction))
        end
        local dest = id2map(cardinal[1]:id())
        if dest == nil or dest:active() ~= true then
            return report(me, false, step, 'not hosted here: ' .. cardinal[1]:name())
        end
        report(me, true, step)
    end,

    verify_return_map_active = function(me, step)
        local data = server.return_map_data[me:nation()]
        if data == nil then
            return report(me, false, step, 'no return map for nation ' .. tostring(me:nation()))
        end
        for _, id in ipairs(data.maps) do
            local map = id2map(id)
            if map == nil or map:active() ~= true then
                return report(me, false, step, 'not hosted here: ' .. tostring(id))
            end
        end
        report(me, true, step)
    end,

    set_role = function(me, step, name, role)
        local you = name2ch(name)
        if you == nil then
            return report(me, false, step, 'missing')
        end
        local value = tonumber(role)
        if value == nil or value < 0 then
            return report(me, false, step, 'invalid role')
        end
        if you:role() > me:role() or value > me:role() then
            return report(me, false, step, 'role above caller')
        end
        you:role(value, me)
        if you:role() ~= value then
            return report(me, false, step, 'role mismatch')
        end
        report(me, true, step)
    end,

    verify_hidden_rule = function(me, step, viewer_name, target_name)
        local viewer = name2ch(viewer_name)
        local target = name2ch(target_name)
        if viewer == nil or target == nil then
            return report(me, false, step, 'missing')
        end
        local map = viewer:map()
        if map == nil then
            return report(me, false, step, 'no map')
        end

        local x, y = target:position()
        local visible_front = viewer:front(OBJECT_TYPE.CHARACTER, 14)
        local visible_movable = map:movable(viewer, x, y)
        target:super_hide(true)
        local hidden_front = viewer:front(OBJECT_TYPE.CHARACTER, 14)
        local hidden_movable = map:movable(viewer, x, y)
        target:super_hide(false)

        local visible_name = visible_front ~= nil and visible_front:name() or 'nil'
        local hidden_name = hidden_front ~= nil and hidden_front:name() or 'nil'
        local ok = visible_name == target_name and visible_movable == false
            and hidden_name ~= target_name and hidden_movable == true
        report(me, ok, step, string.format('visible=%s,%s hidden=%s,%s', visible_name, tostring(visible_movable),
            hidden_name, tostring(hidden_movable)))
    end,

    verify_base_stat_range = function(me, step)
        local str, dex, int = me:base_str(), me:base_dex(), me:base_int()
        local rejected = me:base_str(256) == false and me:base_dex(-1) == false and me:base_int(1000) == false
        local kept = me:base_str() == str and me:base_dex() == dex and me:base_int() == int
        local accepted = me:base_str(255) == true and me:base_str() == 255
        me:base_str(str)
        report(me, rejected and kept and accepted, step,
            string.format('rejected=%s kept=%s accepted=%s', tostring(rejected), tostring(kept), tostring(accepted)))
    end,

    verify_demoted = function(me, step, name)
        local you = name2ch(name)
        if you == nil then
            return report(me, false, step, 'missing')
        end
        if you:super_hide() == true or you:state() == STATE.CLOACK then
            return report(me, false, step, 'still hidden')
        end
        report(me, true, step)
    end,

    grant_spell = function(me, step, name, spell_name)
        local you = name2ch(name)
        if you == nil then
            return report(me, false, step, 'missing')
        end
        if you:mkspell(spell_name) == nil then
            return report(me, false, step, 'mkspell failed')
        end
        report(me, true, step)
    end,

    verify_no_buff = function(me, step, name, spell_name)
        local you = name2ch(name)
        if you == nil then
            return report(me, false, step, 'missing')
        end
        local names = {}
        for _, buff in pairs(you:buffs()) do
            table.insert(names, buff:model():name())
        end
        local listed = table.concat(names, ',')
        if you:isbuff(spell_name) then
            return report(me, false, step, listed)
        end
        report(me, true, step, listed)
    end,

    -- kind: defense | derate | rates. Applies the buff and checks the stat comes back on unbuff.
    verify_buff_roundtrip = function(me, step, spell_name, kind)
        local function read_stat()
            if kind == 'defense' then
                return me:buff_defense()
            elseif kind == 'derate' then
                return me:damage_derate()
            elseif kind == 'rates' then
                return me:damage_rate() + me:skill_damage_rate()
            end
            return nil
        end

        if name2spell(spell_name) == nil then
            return report(me, false, step, 'no spell')
        end

        local before = read_stat()
        if before == nil then
            return report(me, false, step, 'unknown kind')
        end

        me:buff(spell_name, 30)
        local mid = read_stat()
        me:unbuff(spell_name)
        local after = read_stat()

        if mid == before then
            return report(me, false, step, 'stat unchanged while buffed')
        end
        if after ~= before then
            return report(me, false, step, string.format('before=%s mid=%s after=%s', before, mid, after))
        end
        report(me, true, step)
    end,

    -- Recasts right after the buff expires and before the buff timer removes it.
    verify_buff_recast = function(me, step, spell_name, kind)
        local function read_stat()
            if kind == 'defense' then
                return me:buff_defense()
            elseif kind == 'derate' then
                return me:damage_derate()
            elseif kind == 'rates' then
                return me:damage_rate() + me:skill_damage_rate()
            end
            return nil
        end

        if name2spell(spell_name) == nil then
            return report(me, false, step, 'no spell')
        end

        local before = read_stat()
        if before == nil then
            return report(me, false, step, 'unknown kind')
        end

        local buff = me:buff(spell_name, 30)
        if buff == nil then
            return report(me, false, step, 'buff failed')
        end
        local once = read_stat()
        buff:time(0)
        me:buff(spell_name, 30)
        local recast = read_stat()
        me:unbuff(spell_name)
        local after = read_stat()

        if recast ~= once then
            return report(me, false, step, string.format('once=%s recast=%s', once, recast))
        end
        if after ~= before then
            return report(me, false, step, string.format('before=%s after=%s', before, after))
        end
        report(me, true, step)
    end,

    verify_derate = function(me, step, expected)
        local now  = me:damage_derate()
        local want = tonumber(expected)
        if now ~= want then
            return report(me, false, step, string.format('derate=%s expected=%s', tostring(now), tostring(want)))
        end
        report(me, true, step)
    end,

    snapshot_derate = function(me, step)
        report(me, true, step, tostring(me:damage_derate()))
    end,

    snapshot_buff_defense = function(me, step)
        report(me, true, step, tostring(me:buff_defense()))
    end,

    verify_buff_defense = function(me, step, expected)
        local now  = me:buff_defense()
        local want = tonumber(expected)
        if now ~= want then
            return report(me, false, step, string.format('defense=%s expected=%s', tostring(now), tostring(want)))
        end
        report(me, true, step)
    end,

    verify_concast_heal = function(me, step, spell_name)
        if name2spell(spell_name) == nil then
            return report(me, false, step, 'no spell')
        end
        if me:isbuff(spell_name) ~= true then
            me:buff(spell_name, 30)
        end

        local maxhp = me:maxhp()
        me:hp(math.max(1, maxhp // 2))
        local before = me:hp()
        sleep(2200)
        local after = me:hp()
        me:unbuff(spell_name)

        if after <= before then
            return report(me, false, step, string.format('before=%s after=%s', before, after))
        end
        report(me, true, step)
    end,

    verify_mimic = function(me, step)
        if me:isbuff('의태') ~= true then
            return report(me, false, step, 'no buff')
        end
        report(me, true, step)
    end,

    set_mimic_shield = function(me, step, look)
        me:mimic({ hair = me:hair(), shield = tonumber(look) })
        report(me, true, step)
    end,

    verify_mimic_shield = function(me, step, look)
        local copied = me:mimic()
        local shield = copied and copied.shield
        report(me, shield == tonumber(look), step, 'shield=' .. tostring(shield))
    end,

    clear_mimic = function(me, step)
        me:mimic(nil)
        report(me, true, step)
    end,

    -- mode 'warp': the caller stands on 오작교, so the blessing ends with the look change and the warp.
    -- mode 'off_bridge': the caller is elsewhere, so the blessing ends without the reward.
    verify_reunion = function(me, step, mode)
        local origin = me:map()
        if origin == nil or origin:model() == nil then
            return report(me, false, step, 'no map')
        end
        local origin_name = origin:model():name()
        if mode == 'warp' and origin_name ~= '오작교' then
            return report(me, false, step, 'warp mode must start on 오작교, map=' .. origin_name)
        end

        local hair = me:hair()
        me:buff('견우직녀축복', 30)
        me:unbuff('견우직녀축복')

        -- The warp in on_unbuff runs on the map thread, so the new position shows up after a short delay.
        local now_name = ''
        local x, y = 0, 0
        for _ = 1, 10 do
            local now = me:map()
            if now ~= nil and now:model() ~= nil then
                now_name = now:model():name()
            end
            x, y = me:position()
            if mode == 'warp' and x >= 7 and x <= 12 and y >= 6 and y <= 15 then
                break
            end
            sleep(100)
        end

        local expect_hair = 89
        if me:gender() == GENDER.MALE then
            expect_hair = 19
        end
        local hair_now = me:hair()
        me:hair(hair)

        local ok = false
        if mode == 'warp' then
            ok = hair_now == expect_hair and now_name == '견우직녀의집' and x >= 7 and x <= 12 and y >= 6 and y <= 15
        else
            ok = hair_now == hair and now_name == origin_name
        end

        if ok then
            report(me, true, step)
        else
            report(me, false, step, string.format('mode=%s map=%s pos=(%d,%d) hair=%s',
                tostring(mode), now_name, x, y, tostring(hair_now)))
        end
    end,

    -- state: 'none' removes the quest, '<n>' starts it at step n, '<n>:done' also completes it.
    set_quest = function(me, step, id, state)
        id = tonumber(id)
        if id == nil or state == nil then
            return report(me, false, step, 'usage: set_quest <step> <id> <none|n|n:done>')
        end

        me:remove_quest(id)
        if state == 'none' then
            return report(me, true, step)
        end

        local qstep, done = state:match('^(%d+)(.*)$')
        if qstep == nil or (done ~= '' and done ~= ':done') then
            return report(me, false, step, 'bad quest state ' .. state)
        end
        local q = me:start_quest(id)
        if q == nil then
            return report(me, false, step, 'cannot start quest ' .. tostring(id))
        end
        q:step(tonumber(qstep))
        if done == ':done' then
            q:complete()
        end
        report(me, true, step)
    end,

    set_quest_param = function(me, step, id, param)
        local q = me:quest(tonumber(id))
        if q == nil then
            return report(me, false, step, 'no quest ' .. tostring(id))
        end
        q:param(param)
        report(me, true, step)
    end,

    set_quest_progress = function(me, step, id, value)
        local q = me:quest(tonumber(id))
        if q == nil then
            return report(me, false, step, 'no quest ' .. tostring(id))
        end
        q:progress(tonumber(value))
        report(me, true, step)
    end,

    verify_quest_progress = function(me, step, id, expected)
        local q = me:quest(tonumber(id))
        if q == nil then
            return report(me, false, step, 'no quest ' .. tostring(id))
        end
        local actual = q:progress()
        report(me, actual == tonumber(expected), step,
            string.format('progress=%d expected=%s', actual, tostring(expected)))
    end,

    set_promotion = function(me, step, value)
        me:promotion(tonumber(value))
        report(me, me:promotion() == tonumber(value), step)
    end,

    verify_promotion = function(me, step, value)
        report(me, me:promotion() == tonumber(value), step,
            string.format('promotion=%d expected=%s', me:promotion(), tostring(value)))
    end,

    set_money = function(me, step, value)
        me:money(tonumber(value))
        report(me, true, step)
    end,

    -- expected: 'none', '<n>' (in progress at step n) or '<n>:done' (completed at step n).
    verify_quest = function(me, step, id, expected)
        local q = me:quest(tonumber(id))
        local actual = 'none'
        if q ~= nil then
            actual = tostring(q:step())
            if q:completed() then
                actual = actual .. ':done'
            end
        end

        if actual == expected then
            report(me, true, step)
        else
            report(me, false, step,
                string.format('quest %s is %s, expected %s', tostring(id), actual, tostring(expected)))
        end
    end,

    -- spec: comma-separated 'name=count' pairs, e.g. '홍옥=0,정화비서=1'. 'money=n' checks the money.
    verify_items = function(me, step, spec)
        local mismatches = {}
        for name, expected in tostring(spec):gmatch('([^,=]+)=(%d+)') do
            local actual = 0
            if name == 'money' then
                actual = me:money()
            else
                for _, item in pairs(me:items(name) or {}) do
                    actual = actual + item:count()
                end
            end
            if actual ~= tonumber(expected) then
                table.insert(mismatches, string.format('%s=%d(expected %s)', name, actual, expected))
            end
        end

        if #mismatches == 0 then
            report(me, true, step)
        else
            report(me, false, step, table.concat(mismatches, ','))
        end
    end,

    -- Each map:doors() entry must be its own door: toggling one entry flips exactly one entry.
    -- Checks the first few doors that can toggle and restores each one.
    verify_doors_unique = function(me, step, min_doors)
        local map = me:map()
        if map == nil then
            return report(me, false, step, 'no map')
        end

        local doors = map:doors()
        if #doors < (tonumber(min_doors) or 1) then
            return report(me, false, step, string.format('only %d doors listed', #doors))
        end
        local checked = 0
        for i, door in ipairs(doors) do
            if checked >= 5 then
                break
            end

            local before = {}
            for j, other in ipairs(doors) do
                before[j] = other:opened()
            end

            if door:toggle() ~= nil then
                local flipped = 0
                for j, other in ipairs(doors) do
                    if other:opened() ~= before[j] then
                        flipped = flipped + 1
                    end
                end
                door:toggle()
                checked = checked + 1

                if flipped ~= 1 then
                    return report(me, false, step, string.format('door %d flipped %d entries', i, flipped))
                end
            end
        end

        if checked == 0 then
            return report(me, false, step, 'no door toggled')
        end
        report(me, true, step, string.format('doors=%d checked=%d', #doors, checked))
    end,

    -- key: an OPTION name, e.g. 'WHISPER'. expected: 'true' or 'false'.
    verify_option = function(me, step, key, expected)
        local actual = tostring(me:option(OPTION[key]))
        if actual == expected then
            report(me, true, step)
        else
            report(me, false, step, string.format('%s is %s, expected %s', tostring(key), actual, tostring(expected)))
        end
    end,

    -- Removes a mob the way a despawn or a script does, without killing it.
    destroy_mob = function(me, step, oid)
        local mob = find_mob(me, oid)
        if mob == nil then
            return report(me, false, step, 'mob not found')
        end
        mob:destroy()
        report(me, true, step)
    end,

    mob_skill_spawn = function(me, step, mob_name)
        local x, y = me:position()
        local mob = me:map():spawn_mob(mob_name, x + 2, y)
        if mob == nil then
            return report(me, false, step, 'cannot spawn ' .. tostring(mob_name))
        end
        mob:target(me)
        report(me, true, step, tostring(mob:oid()))
    end,

    mob_skill_state = function(me, step, oid, spell_name)
        local mob = find_mob(me, oid)
        if mob == nil then
            return report(me, true, step, 'gone')
        end
        if mob:hp() == 0 then
            return report(me, true, step, 'dead')
        end
        local learned = mob:spell(spell_name)
        report(me, true, step, learned == nil and 'unlearned' or tostring(learned:delay()))
    end,

    mob_skill_worn = function(me, step, oid, buff)
        local body = oid == 'me' and me or find_mob(me, oid)
        if body == nil then
            return report(me, false, step, 'mob not found')
        end
        report(me, true, step, body:isbuff(buff) and 'on' or 'off')
    end,

    mob_skill_lay = function(me, step, oid, buff, seconds)
        local mob = find_mob(me, oid)
        if mob == nil then
            return report(me, false, step, 'mob not found')
        end
        mob:buff(buff, tonumber(seconds), me)
        report(me, mob:isbuff(buff), step)
    end,

    verify_blind_character = function(me, step, mob_name)
        local x, y = me:position()
        local mob = spawn_blind(me, mob_name, x + 1, y)
        if mob == nil then
            return report(me, false, step, 'cannot spawn ' .. tostring(mob_name))
        end
        mob:target(me)
        local struck = wait_struck(me, me:hp(), 4000)
        local blind = mob:isbuff('절망')
        local mx, my = mob:position()
        mob:destroy()
        report(me, struck and blind and mx == x + 1 and my == y, step,
            string.format('struck=%s blind=%s at=%d,%d', tostring(struck), tostring(blind), mx - x, my - y))
    end,

    verify_blind_summon = function(me, step, mob_name)
        local x, y = me:position()
        local mob = spawn_blind(me, mob_name, x + 3, y)
        local bait = mob and spawn_bait(me, mob, x + 2, y)
        if bait == nil then
            return report(me, false, step, 'cannot spawn')
        end
        mob:target(me)
        local hp = me:hp()
        local struck = wait_struck(bait, bait:hp(), 4000)
        local unhurt = me:hp() >= hp
        local kept = mob:target() == me
        local mx, my = mob:position()
        bait:destroy()
        mob:destroy()
        report(me, struck and unhurt and kept and mx == x + 3 and my == y, step,
            string.format('struck=%s unhurt=%s kept=%s at=%d,%d', tostring(struck), tostring(unhurt), tostring(kept),
                mx - x, my - y))
    end,

    verify_blind_bystander = function(me, step, mob_name)
        local x, y = me:position()
        local mob = spawn_blind(me, mob_name, x + 1, y)
        local bait = mob and spawn_bait(me, mob, x + 3, y)
        if bait == nil then
            return report(me, false, step, 'cannot spawn')
        end
        local struck = wait_struck(me, me:hp(), 4000)
        local kept = mob:target() == bait
        local mx, my = mob:position()
        bait:destroy()
        mob:destroy()
        report(me, struck and kept and mx == x + 1 and my == y, step,
            string.format('struck=%s kept=%s at=%d,%d', tostring(struck), tostring(kept), mx - x, my - y))
    end,

    verify_sighted_bystander = function(me, step, mob_name)
        local x, y = me:position()
        me:cover(true)
        local mob = me:map():spawn_mob(mob_name, x + 1, y)
        local bait = mob and spawn_bait(me, mob, x + 3, y)
        if bait == nil then
            me:cover(false)
            return report(me, false, step, 'cannot spawn')
        end
        harden(mob)
        local struck = wait_struck(me, me:hp(), 4000)
        local kept = mob:target() == bait
        local mx, my = mob:position()
        me:cover(false)
        bait:destroy()
        mob:destroy()
        report(me, struck == false and kept and mx == x + 1 and my == y, step,
            string.format('struck=%s kept=%s at=%d,%d', tostring(struck), tostring(kept), mx - x, my - y))
    end,

    verify_blind_alone = function(me, step, mob_name)
        local x, y = me:position()
        local mob = spawn_blind(me, mob_name, x + 3, y)
        if mob == nil then
            return report(me, false, step, 'cannot spawn ' .. tostring(mob_name))
        end
        mob:target(me)
        local hp = me:hp()
        local early = wait_struck(me, hp, 3000)
        local mx, my = mob:position()
        mob:unbuff('절망')
        local struck = wait_struck(me, hp, 5000)
        mob:destroy()
        report(me, early == false and mx == x + 3 and my == y and struck, step,
            string.format('early=%s at=%d,%d struck=%s', tostring(early), mx - x, my - y, tostring(struck)))
    end,

    mob_skill_kill = function(me, step, oid)
        local mob = find_mob(me, oid)
        if mob == nil then
            return report(me, false, step, 'mob not found')
        end
        me:damage_to(mob, 1000000000, { physical = false })
        report(me, true, step)
    end,

    whale_summon = function(me, step)
        local body = whale.summon(me:map())
        if body == nil then
            return report(me, false, step, 'cannot summon the whale')
        end
        report(me, whale.alive(me:map()), step, tostring(body:oid()))
    end,

    whale_dismiss = function(me, step)
        local map = me:map()
        whale.dismiss(map)
        local left = 0
        for _, mob in ipairs(map:objects(OBJECT_TYPE.MOB)) do
            if mob:name():find('고래', 1, true) ~= nil then
                left = left + 1
            end
        end
        report(me, left == 0 and not whale.alive(map), step, tostring(left))
    end,

    verify_cover_move = function(me, step, mob_name)
        local map = me:map()
        if map == nil then
            return report(me, false, step, 'no map')
        end

        local x, y = me:position()
        local cases = {
            { label = 'into barrier', cover = true, dx = 2, direction = DIRECTION.LEFT, expected = false },
            { label = 'away from adjacent', cover = true, dx = 1, direction = DIRECTION.RIGHT, expected = false },
            { label = 'outside barrier', cover = true, dx = 3, direction = DIRECTION.RIGHT, expected = true },
            { label = 'no cover', cover = false, dx = 2, direction = DIRECTION.LEFT, expected = true },
        }
        local mismatches = {}
        for _, case in ipairs(cases) do
            me:cover(case.cover)
            local mob = map:spawn_mob(mob_name, x + case.dx, y, { direction = case.direction })
            if mob == nil then
                me:cover(false)
                return report(me, false, step, 'cannot spawn ' .. tostring(mob_name))
            end
            local moved = mob:move(case.direction) == true
            mob:destroy()
            if moved ~= case.expected then
                table.insert(mismatches, string.format('%s moved=%s', case.label, tostring(moved)))
            end
        end
        me:cover(false)

        if #mismatches == 0 then
            report(me, true, step)
        else
            report(me, false, step, table.concat(mismatches, ','))
        end
    end,

    map_active = function(me, step, map_id)
        local map = id2map(tonumber(map_id))
        report(me, map ~= nil and map:active() == true, step)
    end,

    move_to_map = function(me, step, map_id, x, y)
        local map = id2map(tonumber(map_id))
        if map == nil then
            return report(me, false, step, 'no map ' .. tostring(map_id))
        end
        report(me, me:map(map, { tonumber(x), tonumber(y) }) == true, step)
    end,

    -- beast: 주작/현무/청룡/백호. active: 'true' or 'false'. owner: 'mine' or 'not_mine' against the caller's clan.
    verify_siege = function(me, step, beast, active, owner)
        local divine_beast = require('schedule.siege').NAME_TO_DIVINE_BEAST[beast]
        local entity = divine_beast and castle(divine_beast) or nil
        if entity == nil then
            return report(me, false, step, 'no castle ' .. tostring(beast))
        end

        local clan = me:clan()
        local owner_id = entity:owner_clan()
        local actual_active = tostring(entity:siege_active())
        local actual_owner = 'not_mine'
        if owner == 'none' and owner_id == nil then
            actual_owner = 'none'
        elseif clan ~= nil and owner_id == clan:id() then
            actual_owner = 'mine'
        end
        if actual_active == active and actual_owner == owner then
            report(me, true, step)
        else
            report(me, false, step,
                string.format('active=%s owner=%s, expected active=%s owner=%s', actual_active, actual_owner, active,
                    owner))
        end
    end,

    wait_siege_ended = function(me, step, beast, wait_ms)
        local divine_beast = require('schedule.siege').NAME_TO_DIVINE_BEAST[beast]
        local entity = divine_beast and castle(divine_beast) or nil
        if entity == nil then
            return report(me, false, step, 'no castle ' .. tostring(beast))
        end

        local deadline = now() + (tonumber(wait_ms) or 15000) // 1000
        while entity:siege_pending() and now() < deadline do
            sleep(200)
        end
        report(me, entity:siege_pending() == false, step)
    end,

    verify_siege_start_once = function(me, step, beast)
        local siege = require('schedule.siege')
        local divine_beast = siege.NAME_TO_DIVINE_BEAST[beast]
        local entity = divine_beast and castle(divine_beast) or nil
        if entity == nil then
            return report(me, false, step, 'no castle ' .. tostring(beast))
        end

        local key = now() * 1000 + 999
        local first = siege.start_siege(divine_beast, key)
        local repeated = siege.start_siege(divine_beast, key)
        local active = entity:siege_active()
        local ended = siege.end_siege(divine_beast)
        local after_end = siege.start_siege(divine_beast, key)
        local pending = entity:siege_pending()
        if first == true and repeated == false and active == true and ended == true and after_end == false and pending == false then
            report(me, true, step)
        else
            report(me, false, step, string.format('first=%s repeated=%s active=%s ended=%s after_end=%s pending=%s',
                tostring(first), tostring(repeated), tostring(active), tostring(ended), tostring(after_end),
                tostring(pending)))
        end
    end,

    verify_siege_finish_tick = function(me, step, beast, wait_ms)
        local siege = require('schedule.siege')
        local divine_beast = siege.NAME_TO_DIVINE_BEAST[beast]
        local entity = divine_beast and castle(divine_beast) or nil
        if entity == nil then
            return report(me, false, step, 'no castle ' .. tostring(beast))
        end

        local started = siege.start_siege(divine_beast)
        if started ~= true then
            return report(me, false, step, 'siege did not start')
        end
        local requested = entity:finish_siege()
        if requested ~= true then
            siege.end_siege(divine_beast)
            return report(me, false, step, 'finish_siege=' .. tostring(requested))
        end

        sleep(tonumber(wait_ms) or 3000)
        local pending = entity:siege_pending()
        if pending then
            siege.end_siege(divine_beast)
        end
        report(me, pending == false, step, 'pending=' .. tostring(pending))
    end,

    destroy_clan = function(me, step)
        local err = me:destroy_clan()
        report(me, err == nil, step, err and tostring(err) or '')
    end,

    verify_state_machine = function(me, step)
        if state_machine('magpie_bridge') == nil then
            report(me, false, step, 'magpie_bridge machine is missing')
            return
        end

        local sm = state_machine('integration_probe')
        if sm == nil then
            report(me, false, step, 'integration_probe machine is missing')
            return
        end

        sm:call('on_probe_start')
        sleep(1800)
        local ticks = sm:get('ticks') or 0
        sm:call('on_probe_stop')
        sleep(1200)
        local stopped = sm:get('stopped_ticks')
        local after = sm:get('ticks')

        if sm:get('called') ~= true then
            report(me, false, step, 'call did not run the hook')
        elseif ticks < 2 then
            report(me, false, step, string.format('every ran %d times in 1.8s', ticks))
        elseif stopped == nil or after ~= stopped then
            report(me, false, step,
                string.format('cancel left the timer running stopped=%s after=%s', tostring(stopped), tostring(after)))
        else
            sm:call('on_probe_hold', 1000)
            sleep(100)
            sm:call('on_probe_peek')
            sleep(1500)
            local peeked = sm:get('peeked')
            if peeked ~= 'after_hold' then
                report(me, false, step, 'a hook ran while another hook was suspended peeked=' .. tostring(peeked))
            else
                report(me, true, step)
            end
        end
    end,

    magpie_walk_without_support = function(me, step, enabled)
        if enabled == 'true' then
            property('magpie_bridge.walk_without_support', true)
        else
            property('magpie_bridge.walk_without_support', nil)
        end
        report(me, true, step)
    end,

    verify_magpie = function(me, step, spec)
        local sm = state_machine('magpie_bridge')
        if sm == nil then
            return report(me, false, step, 'magpie_bridge machine is missing')
        end

        local bridge = require('lib.magpie_bridge')
        local bridge_map = id2map(bridge.MAP_ID)
        local mismatches = {}
        for key, expected in tostring(spec):gmatch('([^,=]+)=([^,]+)') do
            local actual = nil
            local mob_id = tonumber(string.match(key, '^mob(%d+)$'))
            if mob_id ~= nil then
                local count = 0
                for _, mob in pairs(bridge_map ~= nil and bridge_map:objects(OBJECT_TYPE.MOB) or {}) do
                    if mob:model():id() == mob_id then
                        count = count + 1
                    end
                end
                actual = tostring(count)
            elseif key == 'remaining' then
                local remaining = bridge.bridge_build_remaining()
                if remaining == nil then
                    actual = 'none'
                elseif remaining > 0 then
                    actual = 'positive'
                else
                    actual = 'zero'
                end
            else
                actual = tostring(sm:get(key))
            end
            if actual ~= expected then
                table.insert(mismatches, string.format('%s=%s(expected %s)', key, actual, expected))
            end
        end

        if #mismatches == 0 then
            report(me, true, step)
        else
            report(me, false, step, table.concat(mismatches, ','))
        end
    end,

    verify_none_exp_cap = function(me, step)
        local cls = me:class()
        local level = me:level()
        local exp = me:exp()
        local above_cap = 100000

        me:class(CLASS.NONE)
        me:exp(above_cap)
        me:exchange({}, { exp = 10 })
        local after = me:exp()

        me:exp(exp)
        me:level(level)
        me:class(cls)

        if after == above_cap then
            report(me, true, step)
        else
            report(me, false, step,
                string.format('exp %d -> %s after a gain above the class NONE cap', above_cap, tostring(after)))
        end
    end,

    verify_potion_refund = function(me, step, name)
        local function count_of()
            local total = 0
            for _, item in pairs(me:items(name) or {}) do
                total = total + item:count()
            end
            return total
        end

        local mp = me:mp()
        me:mp(0)
        local item = me:mkitem(name, 1)
        if item == nil then
            me:mp(mp)
            return report(me, false, step, 'could not make ' .. name)
        end

        local before = count_of()
        me:active(item)
        sleep(500)
        local after = count_of()
        me:mp(mp)
        for _, held in pairs(me:items(name) or {}) do
            me:rmitem(held, held:count())
        end

        if after == before then
            report(me, true, step)
        else
            report(me, false, step, string.format('%s count %d -> %d after a failed use', name, before, after))
        end
    end,

    set_ghost = function(me, step, enabled)
        if enabled == 'true' then
            me:state(STATE.GHOST)
        else
            me:state(STATE.NORMAL)
        end
        report(me, true, step)
    end,

    verify_caster_state = function(me, step)
        local sp = id2spell(4021)
        if sp == nil then
            return report(me, false, step, 'no spell')
        end

        local mp = me:mp()
        local failures = {}
        for _, state in ipairs({ STATE.GHOST, STATE.RIDING }) do
            me:state(state)
            me:mp(me:maxmp())
            local before = me:mp()
            if spell.damage_near(me, sp, { mp = 1 }) ~= false then
                table.insert(failures, state .. ':damage_near')
            end
            if spell.damage_near_target(me, me, sp, { mp = 1 }) ~= false then
                table.insert(failures, state .. ':damage_near_target')
            end
            if #spell.area_debuff_cast(me, sp, { mp = 1 }) ~= 0 then
                table.insert(failures, state .. ':area_debuff_cast')
            end
            if me:mp() ~= before then
                table.insert(failures, string.format('%d:mp %d -> %d', state, before, me:mp()))
            end
        end
        me:state(STATE.NORMAL)
        me:mp(mp)

        if #failures == 0 then
            report(me, true, step)
        else
            report(me, false, step, table.concat(failures, ','))
        end
    end,

    verify_uncloak = function(me, step)
        local failures = {}
        local function expect(label, want)
            if me:state() ~= want then
                table.insert(failures, string.format('%s=%d', label, me:state()))
            end
        end

        me:state(STATE.RIDING)
        me:cast('자동투명')
        sleep(100)
        if me:isbuff('자동투명') then
            table.insert(failures, 'riding_auto_cloak_cast')
        end
        expect('riding_cast', STATE.RIDING)
        me:buff('자동투명', 30)
        sleep(100)
        expect('riding_auto_buff', STATE.RIDING)
        me:unbuff('자동투명')
        expect('riding_auto_unbuff', STATE.RIDING)
        me:buff('투명', 30)
        me:unbuff('투명')
        expect('riding_cloak_unbuff', STATE.RIDING)

        me:state(STATE.NORMAL)
        me:buff('자동투명', 30)
        sleep(100)
        expect('auto_buff', STATE.HALF_CLOACK)
        me:unbuff('자동투명')
        expect('auto_unbuff', STATE.NORMAL)

        me:state(STATE.CLOACK)
        me:buff('투명', 30)
        me:unbuff('투명')
        expect('cloak_unbuff', STATE.NORMAL)

        me:unbuff('자동투명')
        me:unbuff('투명')
        me:state(STATE.NORMAL)

        if #failures == 0 then
            report(me, true, step)
        else
            report(me, false, step, table.concat(failures, ','))
        end
    end,

    verify_heal_ghost = function(me, step, name)
        local you = name2ch(name)
        if you == nil then
            return report(me, false, step, 'missing')
        end
        local sp = id2spell(4038)
        if sp == nil then
            return report(me, false, step, 'no spell')
        end

        local failures = {}
        local maxhp = you:maxhp()
        you:state(STATE.GHOST)
        you:hp(1)
        if spell.heal(me, you, sp, { hp = 100 }) ~= false then
            table.insert(failures, 'heal')
        end
        if spell.heal_near(me, you, sp, { hp = 100 }) ~= false then
            table.insert(failures, 'heal_near')
        end
        if you:hp() ~= 1 then
            table.insert(failures, string.format('ghost hp 1 -> %d', you:hp()))
        end

        you:state(STATE.NORMAL)
        you:hp(math.max(1, maxhp // 2))
        local before = you:hp()
        if spell.heal(me, you, sp, { hp = 1 }) ~= true or you:hp() <= before then
            table.insert(failures, string.format('alive hp %d -> %d', before, you:hp()))
        end
        you:hp(maxhp)

        if #failures == 0 then
            report(me, true, step)
        else
            report(me, false, step, table.concat(failures, ','))
        end
    end,

    remove_npc = function(me, step, name)
        local removed = 0
        for _, obj in pairs(me:map():objects(OBJECT_TYPE.NPC)) do
            if obj:name() == name then
                obj:destroy()
                removed = removed + 1
            end
        end
        report(me, removed > 0, step, tostring(removed))
    end,

    revive_with_hp = function(me, step, hp)
        me:state(STATE.NORMAL)
        me:hp(tonumber(hp))
        report(me, true, step)
    end,

    verify_alive_hp = function(me, step, hp)
        local state = me:state()
        local now = me:hp()
        me:state(STATE.NORMAL)
        me:hp(me:maxhp())
        if state ~= STATE.NORMAL or now ~= tonumber(hp) then
            return report(me, false, step, string.format('state=%d hp=%d expected=%s', state, now, tostring(hp)))
        end
        report(me, true, step)
    end,

    verify_clock_hour = function(me, step, hour)
        local t = datetime()
        if t.hour == tonumber(hour) then
            report(me, true, step)
        else
            report(me, false, step, string.format('hour=%d expected=%s', t.hour, tostring(hour)))
        end
    end,

    explorer_day = function(me, step)
        report(me, true, step, tostring(datetime().day))
    end,

    verify_achievement_replaced = function(me, step, id)
        id = tonumber(id)
        me:push_achievement(id, 'old', 1, 1)
        local held = me:achievement(id)
        me:push_achievement(id, 'new', 1, 1)
        local text = held ~= nil and held:text() or nil
        me:erase_achievement(id)
        if text == nil then
            report(me, true, step)
        else
            report(me, false, step, 'a replaced achievement still answered ' .. tostring(text))
        end
    end,

    verify_lock_guard = function(me, step, kind, ms)
        local group = kind == 'group' and me:group() or nil
        local clan = kind == 'clan' and me:clan() or nil
        if (group == nil and clan == nil) or me:hold_lock(kind, tonumber(ms)) ~= true then
            return report(me, false, step, 'could not hold the ' .. kind .. ' lock')
        end

        local names = {}
        local money = nil
        if group ~= nil then
            for _, name in pairs(group:members()) do
                table.insert(names, name)
            end
        else
            money = clan:money()
            for _, member in pairs(clan:members()) do
                table.insert(names, member.name)
            end
        end

        for _, name in ipairs(names) do
            if name == '__lock__' then
                return report(me, false, step, 'read the ' .. kind .. ' members while the guard was held')
            end
        end
        if money == 777 then
            return report(me, false, step, 'read the clan money while the guard was held')
        end
        report(me, true, step)
    end,

    clan_money = function(me, step)
        local clan = me:clan()
        if clan == nil then
            return report(me, false, step, 'no clan')
        end
        report(me, true, step, tostring(clan:money()))
    end,

    -- test.reward.split pays 3 가시철단도, one per slot. test.reward.over pays 250 도토리, more than one stack holds.
    reward_split = function(me, step)
        local split = me:reward('test.reward.split')
        local over = me:reward('test.reward.over')
        local counts = {}
        for _, name in ipairs({ '가시철단도', '도토리' }) do
            counts[name] = 0
            for _, item in pairs(me:items(name) or {}) do
                counts[name] = counts[name] + item:count()
            end
        end
        local paid = split == true and counts['가시철단도'] == 3 and over ~= true and counts['도토리'] == 0
        report(me, paid, step,
            text('SCRIPT_TEST_INTEGRATION_997C6D8D', tostring(split), tostring(over), counts['가시철단도'], counts['도토리'], id2item(75):name(), id2item(3014):name()))
    end,

    -- order: 'kill_first' or 'heal_first' for the buff order. 노도성황 kills at 1 hp, 운기 restores mp each tick.
    concast_after_death = function(me, step, order)
        me:unbuff('노도성황')
        me:unbuff('운기')
        local base = me:base_hp()
        me:base_hp(1000)
        if order == 'kill_first' then
            me:buff('노도성황', 30)
            me:buff('운기', 11)
        else
            me:buff('운기', 11)
            me:buff('노도성황', 30)
        end
        me:mp(0)
        me:hp(1)
        sleep(2500)

        local ghost = me:state() == STATE.GHOST
        local mp = me:mp()
        me:unbuff('노도성황')
        me:unbuff('운기')
        me:state(STATE.NORMAL)
        me:base_hp(base)
        me:hp(me:maxhp())
        me:mp(me:maxmp())
        report(me, ghost, step, string.format('mp=%d', mp))
    end,

    drop_escrow_items = function(me, step)
        me:drop_escrow_items()
        report(me, true, step)
    end,

    -- The money free space counts held money, so it shows whether any escrow money is left.
    verify_money_released = function(me, step, expected)
        local money = me:money()
        local free = me:money_free_space()
        local ok = money == tonumber(expected) and free == math.maxinteger - money
        report(me, ok, step, string.format('money=%d free=%d', money, free))
    end,

    verify_money_held = function(me, step, usable, held)
        local money = me:money()
        local free = me:money_free_space()
        local ok = money == tonumber(usable) and free == math.maxinteger - money - tonumber(held)
        report(me, ok, step, string.format('money=%d free=%d', money, free))
    end,

    -- Below level 5 the 낙랑의두루마리2 reward includes 50 exp.
    nakrang2_prepare = function(me, step, level)
        local quest = require('lib.quest')
        me:level(tonumber(level))
        me:remove_quest(quest.QUEST_NAKRANG2)
        local q = me:start_quest(quest.QUEST_NAKRANG2)
        if q ~= nil then
            q:step(1)
            q:progress(2)
        end
        local scroll = me:mkitem('낙랑의두루마리2', 1)
        report(me, q ~= nil and scroll ~= nil, step, string.format('exp=%d', me:exp()))
    end,

    verify_nakrang2 = function(me, step, completed, exp)
        local q = me:quest(require('lib.quest').QUEST_NAKRANG2)
        local done = q ~= nil and q:completed()
        local rewarded = me:item('낙랑의두루마리3') ~= nil
        local ok = done == (completed == 'true') and rewarded == done and me:exp() == tonumber(exp)
        report(me, ok, step,
            string.format('completed=%s rewarded=%s exp=%d', tostring(done), tostring(rewarded), me:exp()))
    end,

    -- transfer_to throws a C++ exception when the destination table is missing.
    builtin_exception = function(me, step)
        local ok, err = pcall(function()
            return me:transfer_to('127.0.0.1', 1)
        end)
        local raised = ok == false and tostring(err):find('requires a destination table', 1, true) ~= nil
        report(me, raised, step, tostring(err))
    end,

    return_values = function(me, value, wait)
        if wait then
            sleep(50)
        end
        return value, true
    end,

    verify_script_return = function(me, step)
        local path = 'scripts/test/integration.lua'
        local sync_value, sync_flag = me:script(path, 'return_values', 'sync', false)
        local wait_value, wait_flag = me:script(path, 'return_values', 'wait', true)
        local ok = sync_value == 'sync' and sync_flag == true and wait_value == 'wait' and wait_flag == true
        report(me, ok, step, string.format('sync=%s,%s wait=%s,%s', tostring(sync_value), tostring(sync_flag),
            tostring(wait_value), tostring(wait_flag)))
    end,

    -- Takes count pieces by name the way an NPC sale or a quest does, even while trading.
    remove_items = function(me, step, name, count)
        local removed = me:rmitem(name, tonumber(count))
        report(me, removed ~= nil and removed ~= false, step, tostring(removed))
    end,

    -- slot: 1-based inventory slot. Drops the whole stack even while trading, unlike the client drop.
    drop_slot = function(me, step, slot)
        local dropped = me:dropitem(tonumber(slot), true)
        report(me, dropped ~= nil, step)
    end,

    -- cost, reward: comma-separated 'name=count' pairs, 'money=n' for money, '-' for nothing.
    -- expected: an exchange_result name, e.g. 'OK' or 'LACK_CAPACITY'.
    exchange_items = function(me, step, cost, reward, expected)
        local specs = {}
        for i, spec in ipairs({ cost, reward }) do
            specs[i] = { ['item'] = {} }
            for name, count in tostring(spec):gmatch('([^,=]+)=(%d+)') do
                if name == 'money' then
                    specs[i]['money'] = tonumber(count)
                else
                    specs[i]['item'][name] = tonumber(count)
                end
            end
        end

        local code = me:exchange(specs[1], specs[2])
        local actual = 'UNKNOWN'
        for name, value in pairs(require('lib.enum').exchange_result) do
            if value == code then
                actual = name
            end
        end

        if actual == expected then
            report(me, true, step)
        else
            report(me, false, step, string.format('exchange is %s, expected %s', actual, tostring(expected)))
        end
    end,

    exchange_last_held = function(me, step, name)
        local first = nil
        local last = nil
        for slot, _ in pairs(me:items(name) or {}) do
            if first == nil or slot < first then
                first = slot
            end
            if last == nil or slot > last then
                last = slot
            end
        end
        if first == nil or first == last then
            return report(me, false, step, 'need two held ' .. tostring(name))
        end

        local code = me:exchange({ item = { [me:items(name)[last]] = 1 } }, { money = 1 })
        local left = me:items(name) or {}
        local ok = code == require('lib.enum').exchange_result.OK and left[first] ~= nil and left[last] == nil
        report(me, ok, step, string.format('code=%s first=%s last=%s', tostring(code), tostring(left[first] ~= nil),
            tostring(left[last] ~= nil)))
    end,

    store_item = function(me, step, name, count)
        local _, item = next(me:items(name) or {})
        if item == nil then
            return report(me, false, step, 'no held ' .. tostring(name))
        end
        if me:store_item(item, tonumber(count)) ~= 'done' then
            return report(me, false, step, string.format('cannot store %s=%s', name, tostring(count)))
        end
        report(me, true, step)
    end,

    -- expected: 'ok' when the retrieve must succeed, 'fail' when it must be rejected.
    retrieve_item = function(me, step, name, count, expected)
        local stored = me:stored_item(name)
        if stored == nil then
            return report(me, false, step, 'no stored ' .. tostring(name))
        end
        local actual = me:retrieve_item(stored, tonumber(count)) ~= nil and 'ok' or 'fail'
        if actual == expected then
            report(me, true, step)
        else
            report(me, false, step,
                string.format('retrieve %s=%s is %s, expected %s', name, tostring(count), actual, tostring(expected)))
        end
    end,

    drain_stored = function(me, step, name, piece)
        piece = tonumber(piece)
        local stored = me:stored_item(name)
        while stored ~= nil do
            local count = math.min(stored:count(), piece)
            if me:retrieve_item(stored, count) == nil or me:rmitem({ [name] = count }) ~= true then
                return report(me, false, step, 'cannot drain stored ' .. tostring(name))
            end
            stored = me:stored_item(name)
        end
        report(me, true, step)
    end,

    verify_stored = function(me, step, name, expected)
        local actual = 0
        for _, item in pairs(me:stored_item() or {}) do
            if item:model():named(name) then
                actual = actual + item:count()
            end
        end
        if actual == tonumber(expected) then
            report(me, true, step)
        else
            report(me, false, step, string.format('stored %s=%d(expected %s)', name, actual, tostring(expected)))
        end
    end,

    -- Wears, holds and stores the clan sword of a castle the character does not own, fills the
    -- inventory, then strips it. Every copy must be gone even though the inventory has no room.
    verify_castle_strip = function(me, step)
        local castle_lib = require('lib.castle')
        local clan = me:clan()
        local divine_beast = nil
        for beast, _ in pairs(castle_lib.WEAPON_ID_BY_DIVINE_BEAST) do
            local entity = castle(beast)
            if entity ~= nil and (clan == nil or entity:owner_clan() ~= clan:id()) then
                divine_beast = beast
                break
            end
        end
        if divine_beast == nil then
            return report(me, false, step, 'no loaded castle the clan does not own')
        end
        local name = id2item(castle_lib.WEAPON_ID_BY_DIVINE_BEAST[divine_beast]):name()

        local level = me:level()
        if level < 30 then
            me:level(30)
        end

        local worn = me:mkitem(name, 1)
        if worn ~= nil then
            me:active(worn)
        end
        local weapon = me:weapon()
        if weapon == nil or not weapon:model():named(name) then
            me:level(level)
            return report(me, false, step, 'cannot wear ' .. name)
        end

        local stored = me:mkitem(name, 1)
        if stored ~= nil then
            me:exchange({}, { money = stored:model():storage_fee() })
        end
        if stored == nil or me:store_item(stored, 1) ~= 'done' then
            me:level(level)
            return report(me, false, step, 'cannot store ' .. name)
        end
        if me:mkitem(name, 1) == nil then
            me:level(level)
            return report(me, false, step, 'cannot hold ' .. name)
        end

        local filled = 0
        for _ = 1, 52 do
            if me:mkitem('목도', 1) == nil then
                break
            end
            filled = filled + 1
        end

        castle_lib.strip(me, divine_beast)

        local left = {}
        for _, item in pairs(me:equipments()) do
            if item:model():named(name) then
                table.insert(left, 'worn')
            end
        end
        if #me:items(name) > 0 then
            table.insert(left, 'held')
        end
        for _, item in pairs(me:stored_item()) do
            if item:model():named(name) then
                table.insert(left, 'stored')
            end
        end

        if filled > 0 then
            me:rmitem({ ['목도'] = filled })
        end
        me:level(level)

        if #left == 0 then
            report(me, true, step)
        else
            report(me, false, step, 'left ' .. table.concat(left, ','))
        end
    end,

    -- Reports 'q=<id>:<state>,...;m=<money>;map=<id>;i=<name>=<count>,...' for the NPC explorer.
    -- Quest state is 'none', '<step>' or '<step>!' when completed. Items are summed by name and sorted.
    snapshot = function(me, step, quest_ids)
        report(me, true, step, explorer_snapshot(me, quest_ids))
    end,

    -- Applies a set_state spec; see apply_state for the format.
    set_state = function(me, step, spec)
        local error = apply_state(me, spec)
        if error ~= nil then
            return report(me, false, step, error)
        end
        report(me, true, step)
    end,

    -- Reports the snapshot, then applies the set_state spec so the explorer saves one request
    -- per dialog path.
    snapshot_reset = function(me, step, quest_ids, spec)
        local text = explorer_snapshot(me, quest_ids)
        local error = apply_state(me, spec)
        if error ~= nil then
            return report(me, false, step, error)
        end
        report(me, true, step, text)
    end,

    verify_shark_bribe_once = function(me, step)
        local quests = require('lib.quest')
        local function bribes()
            local total = 0
            for _, item in pairs(me:items('금은보화') or {}) do
                total = total + item:count()
            end
            return total
        end

        me:remove_quest(quests.QUEST_DRAGON_KING)
        local q = me:start_quest(quests.QUEST_DRAGON_KING)
        if q == nil then
            return report(me, false, step, 'cannot start the dragon king quest')
        end

        quests.set_shark_bribe_state(q, 7, false)
        local anger_end, bribed = quests.shark_bribe_state(q)
        if anger_end ~= 7 or bribed ~= false then
            me:remove_quest(quests.QUEST_DRAGON_KING)
            return report(me, false, step, 'state roundtrip without bribe: ' .. tostring(q:param()))
        end

        q:step(13)
        q:progress(0)
        quests.set_shark_bribe_state(q, 0, true)
        anger_end, bribed = quests.shark_bribe_state(q)
        if anger_end ~= 0 or bribed ~= true then
            me:remove_quest(quests.QUEST_DRAGON_KING)
            return report(me, false, step, 'state roundtrip with bribe: ' .. tostring(q:param()))
        end

        local before = bribes()
        me:script('scripts/mob/1092.lua', 'on_mob_kill', { me })
        local progress = q:progress()
        local after = bribes()
        me:remove_quest(quests.QUEST_DRAGON_KING)

        if progress ~= 1 or after ~= before then
            return report(me, false, step, string.format('progress=%d bribes %d->%d', progress, before, after))
        end
        report(me, true, step)
    end,

    make_items = function(me, step, name, count, seconds)
        local item = me:mkitem(name, tonumber(count), { expire = tonumber(seconds) })
        report(me, item ~= nil, step)
    end,

    verify_unknown_item_name = function(me, step, name)
        local function count_of()
            local total = 0
            for _, item in pairs(me:items(name) or {}) do
                total = total + item:count()
            end
            return total
        end

        local unknown = 'integration_unknown_item'
        local before = count_of()
        local made = me:mkitem({ [name] = 1, [unknown] = 1 })
        local removed = me:rmitem({ [name] = 1, [unknown] = 1 })
        local after = count_of()

        if made ~= nil then
            report(me, false, step, 'mkitem made part of a table with an unknown name')
        elseif removed ~= false then
            report(me, false, step, 'rmitem took part of a table with an unknown name')
        elseif after ~= before then
            report(me, false, step, string.format('%s count changed %d -> %d', name, before, after))
        else
            report(me, true, step)
        end
    end,

    verify_state_machine_objects = function(me, step)
        local sm = state_machine('integration_probe')
        if sm == nil then
            return report(me, false, step, 'integration_probe machine is missing')
        end

        local direct = pcall(function()
            sm:call('on_probe_peek', me)
        end)
        local nested = pcall(function()
            sm:call('on_probe_peek', { owner = me })
        end)
        if direct or nested then
            report(me, false, step,
                string.format('object accepted direct=%s nested=%s', tostring(direct), tostring(nested)))
        else
            report(me, true, step)
        end
    end,

    verify_no_global_args = function(me, step)
        report(me, args == nil, step, tostring(args))
    end,

    set_restraint = function(me, step, kind, enabled)
        local value = enabled == 'true'
        if kind == 'paralysis' then
            me:paralysis(value)
            report(me, me:paralysis() == value, step)
        elseif kind == 'cover' then
            me:cover(value)
            report(me, me:cover() == value, step)
        else
            report(me, false, step, 'unknown kind: ' .. tostring(kind))
        end
    end,

    count_mobs = function(me, step, mob_id)
        local map = me:map()
        if map == nil then
            return report(me, false, step, 'no map')
        end

        local id = tonumber(mob_id)
        local count = 0
        for _, obj in pairs(map:objects(OBJECT_TYPE.MOB)) do
            if obj:model():id() == id and obj:hp() > 0 then
                count = count + 1
            end
        end
        report(me, true, step, 'count=' .. count)
    end,

    kill_mob = function(me, step, mob_id)
        local map = me:map()
        if map == nil then
            return report(me, false, step, 'no map')
        end

        local id = tonumber(mob_id)
        local oid = nil
        for _, obj in pairs(map:objects(OBJECT_TYPE.MOB)) do
            if obj:model():id() == id and obj:hp() > 0 then
                oid = obj:oid()
                break
            end
        end
        if oid == nil then
            return report(me, false, step, 'mob not found')
        end

        for _ = 1, 10 do
            local mob = find_mob(me, oid)
            if mob == nil or mob:hp() <= 0 then
                return report(me, true, step)
            end
            me:damage_to(mob, mob:hp(), { critical = false, rate = 1.0, physical = true, fixed = true })
        end
        report(me, false, step, 'mob still alive')
    end,

    kill_spawned = function(me, step, mob_name, count)
        local x, y = me:position()
        for _ = 1, tonumber(count) do
            local spawned = me:spawn_mob(mob_name, x, y, { owned = false })
            if spawned == nil then
                return report(me, false, step, 'spawn failed')
            end
            local oid = spawned:oid()
            local killed = false
            for _ = 1, 10 do
                local mob = find_mob(me, oid)
                if mob == nil or (mob:hp() or 0) <= 0 then
                    killed = true
                    break
                end
                me:damage_to(mob, mob:hp(), { critical = false, rate = 1.0, physical = true, fixed = true })
            end
            if killed == false then
                return report(me, false, step, 'mob still alive')
            end
        end
        report(me, true, step)
    end,

    verify_dropped_cash = function(me, step, expected_name, forbidden_name)
        local map = me:map()
        if map == nil then
            return report(me, false, step, 'no map')
        end

        local x, y = me:position()
        local expected = 0
        local forbidden = 0
        for _, obj in pairs(map:objects(OBJECT_TYPE.ITEM)) do
            local ox, oy = obj:position()
            if ox == x and oy == y then
                local name = obj:model():name()
                if name == expected_name then
                    expected = expected + 1
                elseif name == forbidden_name then
                    forbidden = forbidden + 1
                end
            end
        end
        if expected == 0 or forbidden > 0 then
            return report(me, false, step,
                string.format('%s=%d %s=%d', expected_name, expected, forbidden_name, forbidden))
        end
        report(me, true, step)
    end,

    verify_storage_grant_limit = function(me, step, bundle_name, single_name)
        local bundle = name2item(bundle_name)
        local single = name2item(single_name)
        if bundle == nil or single == nil then
            return report(me, false, step, 'unknown item')
        end
        if bundle:attr(ITEM_ATTRIBUTE.BUNDLE) ~= true or single:attr(ITEM_ATTRIBUTE.BUNDLE) == true then
            return report(me, false, step, 'wrong item kind')
        end

        local capacity = bundle:capacity()
        local cases = {
            { label = 'bundle over capacity', item = { [bundle_name] = capacity + 1 }, expected = false },
            { label = 'single over slots', item = { [single_name] = 53 }, expected = false },
            { label = 'single over uint16', item = { [single_name] = 65536 }, expected = false },
            { label = 'mixed over slots', item = { [single_name] = 52, [bundle_name] = 1 }, expected = false },
            { label = 'bundle at capacity', item = { [bundle_name] = capacity }, expected = true },
        }
        for _, case in ipairs(cases) do
            local ok = me:send_storage_box(me:name(), 'integration', 'storage grant limit', { item = case.item })
            if (ok == true) ~= case.expected then
                return report(me, false, step, string.format('%s returned %s', case.label, tostring(ok)))
            end
        end
        report(me, true, step)
    end,

    make_butterfly_jar = function(me, step, count)
        local item = me:mkitem(require('lib.butterfly_jar').JAR_NAMES[tonumber(count)], 1)
        report(me, item ~= nil, step)
    end,

    verify_butterfly_jar = function(me, step, count, expected)
        local actual = 0
        for _, item in pairs(me:items(require('lib.butterfly_jar').JAR_NAMES[tonumber(count)]) or {}) do
            actual = actual + item:count()
        end
        if actual == tonumber(expected) then
            report(me, true, step)
        else
            report(me, false, step, string.format('jar %s count=%d expected=%s', count, actual, expected))
        end
    end,

    spawn_ground_items = function(me, step, kept_name, expiring_name)
        local map = me:map()
        if map == nil then
            return report(me, false, step, 'no map')
        end
        local x, y = me:position()
        local kept = map:mkitem(kept_name, x + 1, y, { lifetime = false })
        local expiring = map:mkitem(expiring_name, x + 2, y)
        if kept == nil or expiring == nil then
            return report(me, false, step, 'cannot place the ground items')
        end
        report(me, true, step)
    end,

    verify_ground_items = function(me, step, kept_name, expiring_name)
        local map = me:map()
        if map == nil then
            return report(me, false, step, 'no map')
        end
        local x, y = me:position()
        local kept = false
        local expiring = false
        for _, item in pairs(map:objects(OBJECT_TYPE.ITEM)) do
            local ix, iy = item:position()
            if iy == y and ix == x + 1 and item:model():named(kept_name) then
                kept = true
            elseif iy == y and ix == x + 2 and item:model():named(expiring_name) then
                expiring = true
            end
        end
        if kept and not expiring then
            report(me, true, step)
        else
            report(me, false, step, string.format('kept=%s expiring=%s', tostring(kept), tostring(expiring)))
        end
    end,

    clear_ground_items = function(me, step)
        local map = me:map()
        if map ~= nil then
            for _, item in pairs(map:objects(OBJECT_TYPE.ITEM)) do
                item:destroy()
            end
        end
        report(me, true, step)
    end,

    cleanup = function(me, step)
        local map = me:map()
        if map ~= nil then
            for _, obj in pairs(map:objects(OBJECT_TYPE.MOB)) do
                obj:destroy()
            end
        end
        report(me, true, step or 'cleanup')
    end,

    verify_title_rules = function(me, step)
        local before = me:title() or ''
        local blocked = me:title('씨발타이틀')
        local after_blocked = me:title() or ''
        local cleared = me:title('')
        local after_clear = me:title() or ''
        local restored = me:title(before)
        if blocked ~= false or after_blocked ~= before then
            me:title(before)
            return report(me, false, step, 'blocked title was accepted')
        end
        if cleared ~= true or after_clear ~= '' then
            me:title(before)
            return report(me, false, step, 'empty title was rejected')
        end
        report(me, restored == true and (me:title() or '') == before, step)
    end,

    verify_timer_cancel_other_map = function(me, step)
        local map_a = me:map()
        if map_a == nil then
            return report(me, false, step, 'no map')
        end

        local map_a_id = map_a:model():id()
        local map_b = nil
        for _, id in ipairs({ 0, 1, 2, 3, 4, 5, 6, 7, 8, 9 }) do
            if id ~= map_a_id then
                local candidate = id2map(id)
                if candidate ~= nil then
                    map_b = candidate
                    break
                end
            end
        end
        if map_b == nil then
            return report(me, false, step, 'no other map')
        end

        local name = 'it_timer_map_guard'
        local path = 'scripts/lib/script_timer_smoke.lua'
        map_a:cancel_timer(name)
        local id = map_a:set_timer(60000, path, 'on_once', { name = name, once = true })
        if id == nil then
            return report(me, false, step, 'set_timer failed')
        end

        local wrong = map_b:cancel_timer(id)
        local right = map_a:cancel_timer(id)
        if right ~= true then
            map_a:cancel_timer(name)
        end
        report(me, wrong == false and right == true, step,
            string.format('wrong=%s right=%s', tostring(wrong), tostring(right)))
    end,

    verify_festival_payload = function(me, step)
        local festival = require('lib.festival')
        local quest = require('lib.quest')
        local id = quest.QUEST_SEOTDAL_GIFTS
        me:remove_quest(id)
        local q = me:start_quest(id)
        if q == nil then
            return report(me, false, step, 'start_quest failed')
        end

        festival.save_payload(q, '1:0:0')
        local w, d, b = festival.seotdal_flags(q)
        local payload = festival.payload(q)
        festival.set_seotdal_flags(q, 0, 1, 0)
        local w2, d2, b2 = festival.seotdal_flags(q)

        q:param('1:0:1')
        local lw, ld, lb = festival.seotdal_flags(q)

        festival.save_payload(q, string.format('%d:%d', 20261115, 3))
        local chrys = festival.payload(q)
        local year = festival.lunar_year()
        festival.reset(q)
        local kept = festival.payload(q)

        me:remove_quest(id)
        if w ~= 1 or d ~= 0 or b ~= 0 or payload ~= '1:0:0' then
            return report(me, false, step, 'save_payload roundtrip failed')
        end
        if w2 ~= 0 or d2 ~= 1 or b2 ~= 0 then
            return report(me, false, step, 'set_seotdal_flags failed')
        end
        if lw ~= 1 or ld ~= 0 or lb ~= 1 then
            return report(me, false, step, 'legacy seotdal flags failed')
        end
        if chrys ~= '20261115:3' then
            return report(me, false, step, 'chrysanthemum payload failed')
        end
        report(me, kept == '20261115:3' and year > 0, step,
            string.format('kept=%s year=%s', tostring(kept), tostring(year)))
    end
    ,

    actor_mob_move = function(me, step)
        local from, to = id2map(ACTOR_FROM_MAP), id2map(ACTOR_TO_MAP)
        if from == nil or to == nil then
            return report(me, false, step, 'map missing')
        end
        if me:map(from) ~= true then
            return report(me, false, step, 'cannot enter the first map')
        end
        local x, y = me:position()
        local walker = me:spawn_mob('다람쥐', x, y, { owned = false })
        local frozen = me:spawn_mob('다람쥐', x, y, { owned = false })
        if walker == nil or frozen == nil then
            return report(me, false, step, 'spawn failed')
        end
        harden(walker, 100000)
        harden(frozen, 100000)
        frozen:buff('마비', ACTOR_BUFF_SEC, me)
        if me:map(to) ~= true then
            return report(me, false, step, 'cannot enter the second map')
        end
        x, y = me:position()
        local tx, ty = free_tile(me, to, x, y)
        if tx == nil then
            return report(me, false, step, string.format('no free tile near %d,%d', x, y))
        end
        if walker:map(to, { tx, ty }) ~= true or frozen:map(to, { x, y }) ~= true then
            return report(me, false, step, 'mob did not move')
        end
        walker:target(me)
        report(me, true, step, string.format('%d %d %d %d', walker:oid(), frozen:oid(), tx, ty))
    end,

    actor_mob_check = function(me, step, walker_oid, frozen_oid, start_x, start_y)
        local walker, frozen = find_mob(me, walker_oid), find_mob(me, frozen_oid)
        if walker == nil or frozen == nil then
            return report(me, false, step, 'mob lost after the move')
        end
        local x, y = me:position()
        local wx, wy = walker:position()
        local distance = math.abs(wx - x) + math.abs(wy - y)
        local start = math.abs(tonumber(start_x) - x) + math.abs(tonumber(start_y) - y)
        local left = buff_left(frozen, '마비')
        local target = walker:target()
        walker:destroy()
        frozen:destroy()
        report(me, distance < start and left > 0 and left < ACTOR_BUFF_SEC, step,
            string.format('distance=%d>%d paralysis=%d target=%s', start, distance, left, tostring(target ~= nil)))
    end,

    actor_last_hit = function(me, step)
        local x, y = me:position()
        local target = me:spawn_mob('다람쥐', x, y, { owned = false })
        if target == nil then
            return report(me, false, step, 'spawn failed')
        end
        local before = target:hp()
        me:damage_to(target, before * 100, { critical = false, rate = 1.0, physical = true, fixed = true })
        local after = target:hp() or 0
        report(me, after == 0, step, string.format('hp %d>%d', before, after))
    end,

    actor_count_named = function(me, step, name, expect)
        local map = me:map()
        if map == nil then
            return report(me, false, step, 'no map')
        end
        local mobs = alive_count(map, OBJECT_TYPE.MOB, name)
        local npcs = alive_count(map, OBJECT_TYPE.NPC, name)
        for _, obj in pairs(map:objects(OBJECT_TYPE.MOB)) do
            if obj:name() == name then
                obj:destroy()
            end
        end
        report(me, mobs >= tonumber(expect) and npcs == 0, step, string.format('mobs=%d npcs=%d', mobs, npcs))
    end,

    actor_summon_kill = function(me, step)
        local from, to = id2map(ACTOR_FROM_MAP), id2map(ACTOR_TO_MAP)
        if from == nil or to == nil then
            return report(me, false, step, 'map missing')
        end
        if me:map(from) ~= true then
            return report(me, false, step, 'cannot enter the first map')
        end
        local x, y = me:position()
        local victim = me:spawn_mob('다람쥐', x, y, { owned = false })
        local summon = me:spawn_mob('다람쥐', x, y)
        if victim == nil or summon == nil then
            return report(me, false, step, 'spawn failed')
        end
        local before = me:exp()
        summon:damage_to(victim, victim:hp() * 100, { critical = false, rate = 1.0, physical = true, fixed = true })
        local moved = me:map(to)
        report(me, moved == true, step, tostring(before))
    end,

    actor_summon_check = function(me, step, before)
        local exp = me:exp()
        local map = me:map()
        report(me, exp > tonumber(before) and map ~= nil and map:id() == ACTOR_TO_MAP, step,
            string.format('exp %s>%d', before, exp))
    end,

    actor_instance_open = function(me, step)
        local source = id2map(ACTOR_INSTANCE_MAP)
        if source == nil then
            return report(me, false, step, 'map missing')
        end
        local instance = source:clone()
        if instance == nil then
            return report(me, false, step, 'clone failed')
        end
        if me:map(instance) ~= true then
            instance:destroy()
            return report(me, false, step, 'cannot enter the instance')
        end
        report(me, true, step, tostring(instance:id()))
    end,

    actor_instance_close = function(me, step)
        local map = me:map()
        if map == nil or map:instance() ~= true then
            return report(me, false, step, 'not in an instance')
        end
        local mobs = alive_count(map, OBJECT_TYPE.MOB)
        local npcs = alive_count(map, OBJECT_TYPE.NPC)
        local left = me:map(id2map(ACTOR_FROM_MAP))
        local destroyed = map:destroy()
        report(me, mobs > 0 and npcs > 0 and left == true and destroyed == true, step,
            string.format('mobs=%d npcs=%d', mobs, npcs))
    end,

    actor_bench_enter = function(me, step)
        local map = id2map(ACTOR_FROM_MAP)
        report(me, map ~= nil and me:map(map) == true, step)
    end,

    actor_bench_spawn = function(me, step, count)
        local x, y = me:position()
        local spawned = 0
        for _ = 1, tonumber(count) do
            if me:spawn_mob('다람쥐', x, y, { owned = false, notify = false }) ~= nil then
                spawned = spawned + 1
            end
        end
        report(me, spawned == tonumber(count), step, tostring(spawned))
    end
}
