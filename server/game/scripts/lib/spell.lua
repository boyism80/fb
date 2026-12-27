local castle = require('lib.castle')

local M = {}

local function execute_mob_spell_hit(me, you, spell)
    if not you:is(OBJECT_TYPE.MOB) then
        return true
    end

    local model = you:model()
    local id = model:id()
    local path = string.format('scripts/mob/%d.lua', id)
    local func = 'on_mob_spell_hit'
    local result = you:script(path, func, me, spell)
    if result == nil then
        return true -- continue
    else
        return result
    end
end

function M.boolean_random(percent)
    return math.random() < percent
end

-- Returns true if the target resists the effect.
function M.resisted(you, resist_type)
    if you == nil or not you:is(OBJECT_TYPE.LIFE) then
        return false
    end
    local r = you:resist(resist_type) or 0
    return M.boolean_random(r)
end

function M.debuff_resisted(you, spell, resists)
    if M.resisted(you, RESIST.SPELL) or M.boolean_random(you:spell_resist(spell) or 0) then
        return true
    end
    if type(resists) ~= 'table' then
        resists = { resists }
    end
    for _, resist_type in ipairs(resists) do
        if M.resisted(you, resist_type) then
            return true
        end
    end
    return false
end

-- Forced position change; respects MOVE resist. Returns false if resisted.
function M.force_position(you, x, y)
    if M.resisted(you, RESIST.MOVE) then
        return false
    end
    you:position(x, y)
    return true
end

function M.divine_beast_spell(divine_beast, index)
    if divine_beast == DIVINE_BEAST.VERMILION_BIRD then
        if index == 1 then
            return '화염주'
        elseif index == 2 then
            return '화영열주'
        elseif index == 3 then
            return '화열참주'
        elseif index == 4 then
            return '진화열참주'
        elseif index == 5 then
            return '극진화열참주'
        else
            return nil
        end

    elseif divine_beast == DIVINE_BEAST.WHITE_TIGER then
        if index == 1 then
            return '백열주'
        elseif index == 2 then
            return '백령주'
        elseif index == 3 then
            return '백열참주'
        elseif index == 4 then
            return '진백열참주'
        elseif index == 5 then
            return '극진백열참주'
        else
            return nil
        end

    elseif divine_beast == DIVINE_BEAST.BLACK_TORTOISE then
        if index == 1 then
            return '자무주'
        elseif index == 2 then
            return '자영무주'
        elseif index == 3 then
            return '자천무주'
        elseif index == 4 then
            return '진자천무주'
        elseif index == 5 then
            return '극진자천무주'
        else
            return nil
        end
    elseif divine_beast == DIVINE_BEAST.AZURE_DRAGON then
        if index == 1 then
            return '뢰진주'
        elseif index == 2 then
            return '뢰격주'
        elseif index == 3 then
            return '뢰격참주'
        elseif index == 4 then
            return '진뢰격참주'
        elseif index == 5 then
            return '극진뢰격참주'
        else
            return nil
        end
    else
        return nil
    end
end

function M.divine_beast_area_spell(divine_beast, index)
    if divine_beast == DIVINE_BEAST.VERMILION_BIRD then
        if index == 1 then
            return "화염주'첨"
        elseif index == 2 then
            return "화영열주'첨"
        elseif index == 3 then
            return "화열참주'첨"
        elseif index == 4 then
            return "진화열참주'첨"
        elseif index == 5 then
            return "극진화열참주'첨"
        else
            return nil
        end

    elseif divine_beast == DIVINE_BEAST.WHITE_TIGER then
        if index == 1 then
            return "백열주'첨"
        elseif index == 2 then
            return "백령주'첨"
        elseif index == 3 then
            return "백열참주'첨"
        elseif index == 4 then
            return "진백열참주'첨"
        elseif index == 5 then
            return "극진백열참주'첨"
        else
            return nil
        end

    elseif divine_beast == DIVINE_BEAST.BLACK_TORTOISE then
        if index == 1 then
            return "자무주'첨"
        elseif index == 2 then
            return "자영무주'첨"
        elseif index == 3 then
            return "자천무주'첨"
        elseif index == 4 then
            return "진자천무주'첨"
        elseif index == 5 then
            return "극진자천무주'첨"
        else
            return nil
        end
    elseif divine_beast == DIVINE_BEAST.AZURE_DRAGON then
        if index == 1 then
            return "뢰진주'첨"
        elseif index == 2 then
            return "뢰격주'첨"
        elseif index == 3 then
            return "뢰격참주'첨"
        elseif index == 4 then
            return "진뢰격참주'첨"
        elseif index == 5 then
            return "극진뢰격참주'첨"
        else
            return nil
        end
    else
        return nil
    end
end

function M.reachable(me, name)
    local other = me:locate(name)
    if other == nil then
        me:message(text('SCRIPT_SPELL_3_6D1053FA', name))
        return false
    end
    if me:role() < ROLE.ADMIN then
        me:message(text('SCRIPT_LIB_SPELL_OTHER_REGION', name))
        return false
    end
    if other.role > me:role() or (other.role == me:role() and other.level > me:level()) then
        me:message(text('MESSAGE_SPELL_DISABLED_AREA'))
        return false
    end

    return true
end

function M.teleportable(caster, mover, map)
    if map == nil then
        return false
    end

    local here = mover:map()
    if caster:role() < ROLE.ADMIN and map:instance() and (here == nil or here:id() ~= map:id()) then
        return false
    end

    return castle.occupyable(mover, map)
end

function M.teleport_lookup(me, map, x, y, direction)
    math.randomseed(seed())
    local rand_x = nil
    local rand_y = nil
    local new_direction = nil
    for i = 0, 3 do
        local case = (direction + i) % 4
        if case == DIRECTION.LEFT then
            rand_x = -1
            rand_y = 0
            new_direction = DIRECTION.RIGHT
        elseif case == DIRECTION.TOP then
            rand_x = 0
            rand_y = -1
            new_direction = DIRECTION.BOTTOM
        elseif case == DIRECTION.RIGHT then
            rand_x = 1
            rand_y = 0
            new_direction = DIRECTION.LEFT
        else
            rand_x = 0
            rand_y = 1
            new_direction = DIRECTION.TOP
        end

        if map:movable(me, x + rand_x, y + rand_y) then
            return x + rand_x, y + rand_y, new_direction
        end
    end

    return x, y, new_direction
end

M.relative_buff_groups = {
    { '혼마술', '저주', '귀염추혼소' },
    { '마비', '만파지독' },
    { '무장', '자동무장', '시약무장' },
    { '보호', '자동보호', '시약보호' },
    { '투명', '자동투명' },
    { '금수', '경수', '맹수', '야수', '의태' },
    { '용의제일주', '용의제이주', '용의제삼주', '용의제사주', '용의제오주', '용의제육주', '용의제칠주', '용의제팔주', '용의제구주' },
    { '용의제일노', '용의제이노', '용의제삼노', '용의제사노', '용의제오노', '용의제육노', '용의제칠노', '용의제팔노', '용의제구노' }
}

M.poisons = { '중독', '거륵주독', '록란조', '멍석말이' }

M.curse_guard_names = {
    '혼마술',
    '귀염추혼소',
    '저주',
    '사성주박',
    '영후의저주',
    '이기어검술',
    '무형술',
    '마기지체저주',
    '용의제일주',
    '용의제이주',
    '용의제삼주',
    '용의제사주',
    '용의제오주',
    '용의제육주',
    '용의제칠주',
    '용의제팔주',
    '용의제구주',
    '용의제일노',
    '용의제이노',
    '용의제삼노',
    '용의제사노',
    '용의제오노',
    '용의제육노',
    '용의제칠노',
    '용의제팔노',
    '용의제구노',
}

function M.curse_guarded(you, spell)
    if you == nil or not you:isbuff('호체주술') then
        return false
    end
    for _, name in ipairs(M.curse_guard_names) do
        if spell:named(name) then
            return true
        end
    end
    return false
end

function M.relative_buff_name(buff)
    local model = type(buff) == 'string' and name2spell(buff) or buff
    for _, names in pairs(M.relative_buff_groups) do
        for _, name in pairs(names) do
            if model:named(name) then
                return names
            end
        end
    end

    return { buff }
end

function M.uncloak(me)
    local state = me:state()
    if state == STATE.CLOACK or state == STATE.HALF_CLOACK or state == STATE.ADV_CLOACK then
        me:state(STATE.NORMAL)
    end
end

function M.near(me, type)
    local x, y = me:position()
    return me:nears(type, { { x + 1, y }, { x - 1, y }, { x, y + 1 }, { x, y - 1 } })
end

function M.class_at(me, dx, dy)
    local map = me:map()
    if map == nil then
        return nil
    end

    local x, y = me:position()
    for _, obj in pairs(map:objects()) do
        if obj:is(OBJECT_TYPE.CHARACTER) then
            local obj_x, obj_y = obj:position()
            if obj_x == x + dx and obj_y == y + dy then
                return obj:class()
            end
        end
    end
    return nil
end

function M.shinsoo_magic_jin_formation(me)
    local cls = me:class()
    if cls == CLASS.MAGE then
        return M.class_at(me, -1, 0) == CLASS.ROGUE
            and M.class_at(me, 1, 0) == CLASS.ROGUE
            and M.class_at(me, 0, -1) == CLASS.POET
            and M.class_at(me, 0, 1) == CLASS.WARRIOR
    end
    if cls == CLASS.POET then
        return M.class_at(me, -1, 0) == CLASS.ROGUE
            and M.class_at(me, 1, 0) == CLASS.ROGUE
            and M.class_at(me, 0, -1) == CLASS.MAGE
            and M.class_at(me, 0, 1) == CLASS.WARRIOR
    end
    return false
end

function M.shinsoo_diamond_jin_formation(me)
    if me:class() ~= CLASS.WARRIOR then
        return false
    end
    return M.class_at(me, -2, 0) == CLASS.POET
        and M.class_at(me, 2, 0) == CLASS.POET
end

function M.cast_shinsoo_magic_jin(me, you, sp, opts)
    opts = opts or {}
    local effect = opts.effect
    local persist = opts.persist or 120
    local delay = opts.delay or 255
    local mp = opts.mp or 0

    if me:class() ~= CLASS.MAGE and me:class() ~= CLASS.POET then
        me:message(text('SCRIPT_SPELL_CLAN_B564938D'))
        return false
    end

    local success = math.floor((persist * 100) / delay / 2)
    if success < math.random(1, 100) then
        me:message(text('SCRIPT_SPELL_CLAN_96BBF965'))
        if me:is(OBJECT_TYPE.CHARACTER) then
            local learned = me:spell(sp)
            if learned ~= nil then
                learned:delay(delay)
            end
        end
        return false
    end

    if not M.shinsoo_magic_jin_formation(me) then
        me:message(text('SCRIPT_SPELL_CLAN_B7D18562'))
        return false
    end

    local target = M.debuff_cast(me, you, sp, { mp = mp, effect = effect })
    if target then
        target:buff(sp, persist, me)
        if me:is(OBJECT_TYPE.CHARACTER) then
            local learned = me:spell(sp)
            if learned ~= nil then
                learned:delay(delay)
            end
        end
        return target
    end
    return false
end

function M.buff_shinsoo_magic_jin(me, sp, curse_ac)
    me:buff_defense(me:buff_defense() + curse_ac)
end

function M.unbuff_shinsoo_magic_jin(me, sp, curse_ac)
    me:buff_defense(me:buff_defense() - curse_ac)
end

function M.cast_shinsoo_diamond_jin(me, sp, opts)
    opts = opts or {}
    local effect = opts.effect
    local persist = opts.persist or 120
    local delay = opts.delay or 255
    local mp = opts.mp or 0

    if me:class() ~= CLASS.WARRIOR then
        me:message(text('SCRIPT_SPELL_CLAN_B564938D'))
        return false
    end

    local success = math.floor((persist * 100) / delay / 2)
    if success < math.random(1, 100) then
        me:message(text('SCRIPT_SPELL_CLAN_96BBF965'))
        if me:is(OBJECT_TYPE.CHARACTER) then
            local learned = me:spell(sp)
            if learned ~= nil then
                learned:delay(delay)
            end
        end
        return false
    end

    if not M.shinsoo_diamond_jin_formation(me) then
        me:message(text('SCRIPT_SPELL_CLAN_B7D18562'))
        return false
    end

    if not M.buff_cast(me, me, sp, { mp = mp, effect = effect }) then
        return false
    end
    me:buff(sp, persist, me)
    if me:is(OBJECT_TYPE.CHARACTER) then
        local learned = me:spell(sp)
        if learned ~= nil then
            learned:delay(delay)
        end
    end
    return true
end

function M.attacker_blocks_pvp(me)
    return me ~= nil and me:is(OBJECT_TYPE.CHARACTER) and me:option(OPTION.PK_PROTECT)
end

function M.harmable_character(me, you)
    if you == nil or not you:is(OBJECT_TYPE.CHARACTER) then
        return false
    end

    if me == nil then
        return true
    end

    return me:harmable(you)
end

function M.damageable_life(me, you)
    if you == nil or not you:is(OBJECT_TYPE.LIFE) then
        return false
    end

    return me:harmable(you)
end

function M.assert_map_debuff(me, you)
    local map = me:map()
    if map == nil then
        return false
    end

    if not you:is(OBJECT_TYPE.LIFE) then
        me:message(text('MESSAGE_EXCEPTION_INVALID_TARGET'))
        return false
    end

    if you:is(OBJECT_TYPE.CHARACTER) then
        if not M.harmable_character(me, you) then
            if castle.map_pk_enabled(me) and M.attacker_blocks_pvp(me) then
                me:message(text('SCRIPT_LIB_SPELL_824D3705'))
            else
                M.message_no_effect(me)
            end
            return false
        end

        if you:assert(STATE.GHOST) then
            me:message(text('MESSAGE_EXCEPTION_INVALID_TARGET'))
            return false
        end
    end

    return true
end

function M.assert_map_damage(me, you)
    local map = me:map()
    if map == nil then
        return false
    end

    if not you:is(OBJECT_TYPE.LIFE) then
        me:message(text('MESSAGE_EXCEPTION_INVALID_TARGET'))
        return false
    end

    if you:is(OBJECT_TYPE.CHARACTER) then
        if not M.harmable_character(me, you) then
            if castle.map_pk_enabled(me) and M.attacker_blocks_pvp(me) then
                me:message(text('SCRIPT_LIB_SPELL_824D3705'))
            else
                me:message(text('MESSAGE_EXCEPTION_INVALID_TARGET'))
            end
            return false
        end

        if you:assert(STATE.GHOST) then
            me:message(text('MESSAGE_EXCEPTION_INVALID_TARGET'))
            return false
        end
    end

    return true
end

function M.spell_name(spell)
    if type(spell) == 'string' then
        return spell
    end
    return spell:name()
end

function M.message_mp_lack(me)
    return me:message(text('SCRIPT_LIB_SPELL_211AA494'))
end

function M.message_no_effect(me)
    return me:message(text('SCRIPT_LIB_SPELL_E0AA2446'))
end

function M.message_already_buffed(me)
    return me:message(text('MESSAGE_SPELL_ALREADY_APPLIED'))
end

function M.message_curse_guarded(me)
    return me:message(text('SCRIPT_LIB_SPELL_07A384B8'))
end

function M.message_reflected(me)
    return me:message(text('SCRIPT_LIB_SPELL_8727C0B0'))
end

function M.message_learned(me, spell)
    return me:message(text('MESSAGE_SPELL_CAST', M.spell_name(spell)))
end

function M.message_learned_other(you, caster, spell)
    return you:message(text('SCRIPT_LIB_SPELL_BB308D14', caster:name(), M.spell_name(spell)))
end

function M.message_applied(you, caster, spell)
    return you:message(text('SCRIPT_LIB_SPELL_8F447596', caster:name(), M.spell_name(spell)))
end

function M.message_curse_applied(you, caster, spell)
    if caster:is(OBJECT_TYPE.CHARACTER) then
        return you:message(text('SCRIPT_LIB_SPELL_999D450A', caster:name(), M.spell_name(spell)))
    end
    return you:message(text('SCRIPT_LIB_SPELL_05F85B88', caster:name(), M.spell_name(spell)))
end

function M.cast(me, you, spell, opts)
    opts = opts or {}

    local mp             = opts.mp or 0
    local sound          = opts.sound
    local effect         = opts.effect
    local no_assert      = opts.no_assert or false
    local default_action = (opts.default_action == nil) and true or opts.default_action

    if not no_assert and me:is(OBJECT_TYPE.CHARACTER) then
        local err = me:assert(STATE.GHOST, STATE.RIDING)
        if err then
            me:message(err)
            return false
        end
    end

    if me:mp() < mp then
        M.message_mp_lack(me)
        return false
    end
    me:mp_down(mp)

    if you and effect then
        you:effect(effect)
    end
    if you and sound then
        you:sound(sound)
    end

    if spell then
        M.message_learned(me, spell)
        if me ~= you and you:is(OBJECT_TYPE.CHARACTER) then
            M.message_learned_other(you, me, spell)
        end
    end

    if default_action then
        me:action(ACTION.CAST_SPELL, DURATION.SPELL, 1)
    end

    return true
end

function M.buff_cast(me, you, spell, opts)
    opts = opts or {}

    local mp             = opts.mp or 0
    local sound          = opts.sound  -- 기본 nil
    local effect         = opts.effect -- 기본 nil
    local no_assert      = opts.no_assert or false
    local default_action = (opts.default_action == nil) and true or opts.default_action

    if me:is(OBJECT_TYPE.CHARACTER) then
        local error = me:assert(STATE.GHOST, STATE.RIDING)
        if error ~= nil then
            me:message(error)
            return false
        end
    end

    if not you:is(OBJECT_TYPE.LIFE) then
        M.message_no_effect(me)
        return false
    end

    if me:mp() < mp then
        M.message_mp_lack(me)
        return false
    end
    me:mp_down(mp)

    if you:isbuff(table.unpack(M.relative_buff_name(spell))) then
        M.message_already_buffed(me)
        return false
    end

    if effect ~= nil then
        you:effect(effect)
    end
    you:sound(sound)
    M.message_learned(me, spell)
    if me ~= you and you:is(OBJECT_TYPE.CHARACTER) then
        M.message_learned_other(you, me, spell)
    end

    if default_action then
        me:action(ACTION.CAST_SPELL, DURATION.SPELL, 1)
    end

    return execute_mob_spell_hit(me, you, spell)
end

function M.try_spell_reflect(me, you)
    if you:is(OBJECT_TYPE.CHARACTER) and you:isbuff('반탄공') and math.random(1, 10) <= 5 then
        M.message_reflected(me)
        return true
    end
    return false
end

function M.debuff_cast(me, you, spell, opts)
    opts = opts or {}

    local mp             = opts.mp or 0
    local sound          = opts.sound
    local effect         = opts.effect
    local default_action = (opts.default_action == nil) and true or opts.default_action

    if me:is(OBJECT_TYPE.CHARACTER) then
        local error = me:assert(STATE.GHOST, STATE.RIDING)
        if error ~= nil then
            me:message(error)
            return nil
        end
    end

    if not M.assert_map_debuff(me, you) then
        return nil
    end

    if not you:is(OBJECT_TYPE.LIFE) then
        M.message_no_effect(me)
        return nil
    end

    if me:is(OBJECT_TYPE.CHARACTER) and me:mp() < mp then
        M.message_mp_lack(me)
        return nil
    end
    me:mp_down(mp)

    local reflected = M.try_spell_reflect(me, you)
    local target = reflected and me or you
    local relative = M.relative_buff_name(spell)
    if target:isbuff(table.unpack(relative)) then
        M.message_already_buffed(me)
        return nil
    end

    if M.curse_guarded(target, spell) then
        M.message_curse_guarded(me)
        return nil
    end

    M.message_learned(me, spell)
    if default_action then
        me:action(ACTION.CAST_SPELL, DURATION.SPELL, 1)
    end

    if not reflected and me ~= target and target:is(OBJECT_TYPE.CHARACTER) then
        if me:is(OBJECT_TYPE.CHARACTER) then
            M.message_curse_applied(target, me, spell)
        else
            M.message_curse_applied(target, me, spell)
        end
    end

    if M.debuff_resisted(target, spell, opts.resist) then
        return nil
    end

    if not execute_mob_spell_hit(me, target, spell) then
        return nil
    end
    if effect ~= nil then
        target:effect(effect)
    end
    if sound ~= nil then
        target:sound(sound)
    end
    return target
end

function M.area_debuff_cast(me, spell, opts)
    opts = opts or {}

    local mp = opts.mp or 0
    if me:is(OBJECT_TYPE.CHARACTER) then
        local error = me:assert(STATE.GHOST, STATE.RIDING)
        if error ~= nil then
            me:message(error)
            return {}
        end
        if me:mp() < mp then
            M.message_mp_lack(me)
            return {}
        end
    end

    local relative = M.relative_buff_name(spell)
    local width = opts.width
    local height = opts.height
    local near_lives
    if width ~= nil and height ~= nil then
        near_lives = me:nears(OBJECT_TYPE.LIFE, width, height)
    else
        near_lives = me:nears(OBJECT_TYPE.LIFE)
    end
    local targets = {}
    for _, you in pairs(near_lives) do
        if you ~= me and M.damageable_life(me, you)
            and not (you:is(OBJECT_TYPE.CHARACTER) and you:assert(STATE.GHOST))
            and not you:isbuff(table.unpack(relative)) then
            table.insert(targets, you)
        end
    end
    if #targets == 0 then
        M.message_no_effect(me)
        return {}
    end

    me:mp_down(mp)
    M.message_learned(me, spell)
    if opts.sound ~= nil then
        me:sound(opts.sound)
    end
    me:action(ACTION.CAST_SPELL, DURATION.SPELL, 1)

    local hits = {}
    local reflected_me = false
    for _, you in ipairs(targets) do
        if M.try_spell_reflect(me, you) then
            if not reflected_me
                and not me:isbuff(table.unpack(relative))
                and not M.curse_guarded(me, spell)
                and not M.debuff_resisted(me, spell, opts.resist)
                and execute_mob_spell_hit(me, me, spell) then
                if opts.effect ~= nil then
                    me:effect(opts.effect)
                end
                table.insert(hits, me)
                reflected_me = true
            end
        elseif M.curse_guarded(you, spell) then
            M.message_curse_guarded(me)
        else
            if you:is(OBJECT_TYPE.CHARACTER) and me:is(OBJECT_TYPE.CHARACTER) then
                M.message_curse_applied(you, me, spell)
            end
            if not M.debuff_resisted(you, spell, opts.resist)
                and execute_mob_spell_hit(me, you, spell) then
                if opts.effect ~= nil then
                    you:effect(opts.effect)
                end
                table.insert(hits, you)
            end
        end
    end
    return hits
end


function M.attack_cast(me, you, spell, opts)
    opts = opts or {}

    local hp         = opts.hp or 0
    local mp         = opts.mp or 0
    local delay      = opts.delay or 0
    local damage     = opts.damage or 0
    local message    = opts.message or ""
    local sound      = opts.sound
    local effect     = opts.effect
    local preprocess = opts.preprocess

    local map = me:map()
    if not map then
        return false
    end

    if me:is(OBJECT_TYPE.CHARACTER) then
        local err = me:assert(STATE.GHOST, STATE.RIDING)
        if err then
            me:message(err)
            return false
        end
    end

    local option = map:model():option()
    if (option & MAP_OPTION.DISABLE_SPELL) == MAP_OPTION.DISABLE_SPELL then
        me:message(text('MESSAGE_SPELL_DISABLED_AREA'))
        return false
    end

    if me:mp() < mp then
        M.message_mp_lack(me)
        return false
    end
    me:mp_down(mp, false)

    if not you then
        me:update()
        return false
    end
    if type(you) == "userdata" then
        you = { you }
    end
    if #you == 0 then
        me:update()
        return false
    end

    if preprocess then
        for _, obj in pairs(you) do
            preprocess(me, obj)
        end
    end

    M.message_learned(me, spell)
    me:action(ACTION.ATTACK, DURATION.ATTACK, 1)

    local damaged = false
    local skill_rate = me:skill_damage_rate() / 1000.0
    local targets = {}

    for _, obj in pairs(you) do
        if M.damageable_life(me, obj) then
            if effect then
                obj:effect(effect)
            end
            if sound then
                obj:sound(sound)
            end
            table.insert(targets, { obj, damage })
            damaged = true
        end
    end

    if #targets > 0 then
        me:damage_to(targets, { critical = false, rate = skill_rate })
    end

    if damaged then
        me:hp(math.max(10, (me:hp() or 0) - hp), false)
    end
    me:update()

    me:chat(message, CHAT_TYPE.BLUE, false)
    if me:is(OBJECT_TYPE.CHARACTER) then
        if delay > 0 then
            me:spell(spell):delay(delay)
        end
        me:echo(spell)
    end
    return true
end

M.magic_hit_result = {
    NONE = 0,
    HIT = 1,
    REFLECTED = 2,
}

function M.magic_hit(me, you, damage, opts)
    opts = opts or {}
    local rate = opts.rate or (me:skill_damage_rate() / 1000.0)
    local damage_opts = { critical = opts.critical == true, rate = rate, physical = false, fixed = opts.fixed == true }
    local effect = opts.effect
    local sound = opts.sound

    if M.try_spell_reflect(me, you) then
        if effect then
            me:effect(effect)
        end
        if sound then
            me:sound(sound)
        end
        you:damage_to(me, damage, damage_opts)
        return M.magic_hit_result.REFLECTED
    end

    if M.resisted(you, RESIST.SPELL) then
        return M.magic_hit_result.NONE
    end

    if effect then
        you:effect(effect)
    end
    if sound then
        you:sound(sound)
    end
    me:damage_to(you, damage, damage_opts)
    return M.magic_hit_result.HIT
end

function M.mob_acts(me)
    return assert_alive(me) and me:hp() > 0
end

local function mob_cast(me, spell, opts)
    if opts.action ~= nil then
        me:action(opts.action)
    end

    if opts.shout ~= nil then
        me:chat(opts.shout, CHAT_TYPE.NORMAL, true)
    end

    local learned = me:spell(spell)
    if learned ~= nil then
        learned:delay(opts.delay)
    end
end

local function mob_strike(me, you, spell, opts)
    if you:is(OBJECT_TYPE.CHARACTER) then
        you:message(text('MESSAGE_SPELL_INFLICT', me:name(), spell:name()))
    end

    you:effect(opts.effect)
    you:sound(opts.sound)
    if M.resisted(you, RESIST.SPELL) then
        return
    end

    me:damage_to(you, opts.damage, { physical = false })
end

function M.mob_attack(me, you, spell, opts)
    mob_cast(me, spell, opts)
    mob_strike(me, you, spell, opts)
end

local function mob_strikable(me, you)
    return you ~= nil and not you:assert(STATE.GHOST) and M.damageable_life(me, you)
end

local function mob_targets(me, range)
    local targets = {}
    for _, you in pairs(me:nears(OBJECT_TYPE.CHARACTER, range, range)) do
        if mob_strikable(me, you) then
            table.insert(targets, you)
        end
    end
    return targets
end

function M.mob_attack_front(me, spell, opts)
    local you = me:front(OBJECT_TYPE.CHARACTER)
    if not mob_strikable(me, you) then
        return
    end

    M.mob_attack(me, you, spell, opts)
end

function M.mob_attack_around(me, spell, opts)
    local targets = mob_targets(me, opts.range)
    if #targets == 0 then
        return
    end

    mob_cast(me, spell, opts)
    for _, you in ipairs(targets) do
        mob_strike(me, you, spell, opts)
    end
end

local function mob_weaken(me, you, spell, opts)
    local target = M.debuff_cast(me, you, spell, {
        effect         = opts.effect,
        sound          = opts.sound,
        resist         = opts.resist,
        default_action = false,
    })
    if target ~= nil then
        target:buff(spell, opts.time, me)
    end
end

function M.endured(me, damage)
    local steps = math.modf((100 - me:defense()) / 10)
    local percent = -125 + (steps * (2 * 14.75 - (steps - 1) / 2)) / 2
    local left = (damage - damage * percent / 100) * (1 - me:resist(RESIST.MAGIC)) * 1000 / me:damage_derate()
    return math.max(0, math.floor(left))
end

function M.mob_debuff(me, you, spell, opts)
    mob_cast(me, spell, opts)
    mob_weaken(me, you, spell, opts)
end

function M.mob_debuff_around(me, spell, opts)
    local targets = mob_targets(me, opts.range)
    if #targets == 0 then
        return
    end

    mob_cast(me, spell, opts)
    for _, you in ipairs(targets) do
        mob_weaken(me, you, opts.debuff, opts)
    end
end

function M.mob_cleanse(you, cures)
    for _, cure in ipairs(cures) do
        if you:isbuff(cure.debuff) then
            you:unbuff(cure.debuff)
            you:effect(cure.effect)
            you:sound(cure.sound)
        end
    end
end

function M.damage(me, you, spell, opts)
    opts = opts or {}

    local damage = opts.damage or 0
    local mp     = opts.mp or 0
    local sound  = opts.sound
    local effect = opts.effect

    if me:is(OBJECT_TYPE.CHARACTER) then
        local err = me:assert(STATE.GHOST, STATE.RIDING)
        if err then
            me:message(err)
            return false
        end
    end

    if not you:is(OBJECT_TYPE.LIFE) then
        me:message(text('MESSAGE_EXCEPTION_INVALID_TARGET'))
        return false
    end

    if not M.assert_map_damage(me, you) then
        return false
    end

    if me:mp() < mp then
        M.message_mp_lack(me)
        return false
    end
    me:mp_down(mp)
    M.message_learned(me, spell)
    me:action(ACTION.CAST_SPELL, DURATION.SPELL, 1)

    local hit = false
    if execute_mob_spell_hit(me, you, spell) then
        local result = M.magic_hit(me, you, damage, {
            rate = me:skill_damage_rate() / 1000.0,
            effect = effect,
            sound = sound
        })
        hit = result ~= nil
        if result == M.magic_hit_result.HIT and you:is(OBJECT_TYPE.CHARACTER) then
            M.message_applied(you, me, spell)
        end
    end

    return true, hit
end

function M.damage_near(me, spell, opts)
    opts = opts or {}
    local damage = opts.damage or 0
    local mp = opts.mp or 0
    local sound = opts.sound
    local effect = opts.effect
    if me:is(OBJECT_TYPE.CHARACTER) then
        local err = me:assert(STATE.GHOST, STATE.RIDING)
        if err then
            me:message(err)
            return false
        end
    end
    if me:mp() < mp then
        M.message_mp_lack(me)
        return false
    end
    me:mp_down(mp)
    M.message_learned(me, spell)
    me:sound(sound)
    me:action(ACTION.CAST_SPELL, DURATION.SPELL, 1)
    local skill_rate = me:skill_damage_rate() / 1000.0
    for _, you in pairs(M.near(me, OBJECT_TYPE.LIFE)) do
        if M.damageable_life(me, you) then
            if execute_mob_spell_hit(me, you, spell) then
                local result = M.magic_hit(me, you, damage, { rate = skill_rate, effect = effect })
                if result == M.magic_hit_result.HIT and you:is(OBJECT_TYPE.CHARACTER) then
                    M.message_applied(you, me, spell)
                end
            end
        end
    end
    return true
end

function M.damage_near_target(me, you, spell, opts)
    opts = opts or {}
    local damage = opts.damage or 0
    local mp = opts.mp or 0
    local sound = opts.sound
    local effect = opts.effect

    if me:is(OBJECT_TYPE.CHARACTER) then
        local err = me:assert(STATE.GHOST, STATE.RIDING)
        if err then
            me:message(err)
            return false
        end
    end

    local any_target = opts.any_target == true
    if any_target and you:is(OBJECT_TYPE.CHARACTER) then
        if you:assert(STATE.GHOST) then
            me:message(text('MESSAGE_EXCEPTION_INVALID_TARGET'))
            return false
        end
    elseif you:is(OBJECT_TYPE.CHARACTER) then
        if not M.assert_map_damage(me, you) then
            return false
        end
    elseif not you:is(OBJECT_TYPE.LIFE) and not (any_target and you:is(OBJECT_TYPE.NPC)) then
        me:message(text('MESSAGE_EXCEPTION_INVALID_TARGET'))
        return false
    end

    if me:mp() < mp then
        M.message_mp_lack(me)
        return false
    end
    me:mp_down(mp)
    M.message_learned(me, spell)
    me:sound(sound)
    me:action(ACTION.CAST_SPELL, DURATION.SPELL, 1)
    local skill_rate = me:skill_damage_rate() / 1000.0
    local near_targets = M.near(you, OBJECT_TYPE.LIFE)
    table.insert(near_targets, you)
    for _, target in pairs(near_targets) do
        if target == me or not M.damageable_life(me, target) then
            if any_target and target == you and effect then
                target:effect(effect)
            end
            goto CONTINUE_SPELL_DAMAGE_NEAR_TARGET
        end

        if execute_mob_spell_hit(me, target, spell) then
            local result = M.magic_hit(me, target, damage, { rate = skill_rate, effect = effect })
            if result == M.magic_hit_result.HIT and target:is(OBJECT_TYPE.CHARACTER) then
                M.message_applied(target, me, spell)
            end
        end
        ::CONTINUE_SPELL_DAMAGE_NEAR_TARGET::
    end
    return true
end

function M.damage_area(me, you, spell, opts)
    opts           = opts or {}
    local damage   = opts.damage or 0
    local hp       = opts.hp or 0
    local mp       = opts.mp or 0
    local sound    = opts.sound
    local effect   = opts.effect or {}
    local physical = opts.physical == true

    if me:is(OBJECT_TYPE.CHARACTER) then
        local err = me:assert(STATE.GHOST, STATE.RIDING)
        if err then
            me:message(err)
            return false
        end
    end
    if me:mp() < mp then
        M.message_mp_lack(me)
        return false
    end
    me:mp_down(mp, false)
    M.message_learned(me, spell)

    if type(you) == 'userdata' then
        you = { you }
    end

    local skill_rate = me:skill_damage_rate() / 1000.0
    local targets = {}
    for _, obj in pairs(you) do
        if M.damageable_life(me, obj) then
            local amount = damage
            if type(damage) == 'function' then
                amount = damage(obj)
            end
            if execute_mob_spell_hit(me, obj, spell) then
                if physical then
                    if not M.resisted(obj, RESIST.SPELL) then
                        if obj:is(OBJECT_TYPE.CHARACTER) then
                            M.message_applied(obj, me, spell)
                        end
                        if effect.you then
                            obj:effect(effect.you)
                        end
                        table.insert(targets, { obj, amount })
                    end
                else
                    local result = M.magic_hit(me, obj, amount, {
                        rate = skill_rate,
                        effect = effect.you
                    })
                    if result == M.magic_hit_result.HIT and obj:is(OBJECT_TYPE.CHARACTER) then
                        M.message_applied(obj, me, spell)
                    end
                end
            end
        end
    end

    if #targets > 0 then
        me:damage_to(targets, { critical = false, rate = skill_rate, physical = true })
    end

    me:sound(sound)
    if effect.me then me:effect(effect.me) end
    me:action(ACTION.CAST_SPELL, DURATION.SPELL, 1)

    if hp > 0 then
        me:hp_down(hp, false)
    end
    me:update()

    return true
end

function M.heal(me, you, spell, opts)
    opts = opts or {}
    local hp = opts.hp or 0
    local mp = opts.mp or 0
    local sound = opts.sound
    local effect = opts.effect
    if me:is(OBJECT_TYPE.CHARACTER) then
        local err = me:assert(STATE.GHOST, STATE.RIDING)
        if err then
            me:message(err)
            return false
        end
    end
    if not you:is(OBJECT_TYPE.CHARACTER) or you:assert(STATE.GHOST) then
        me:message(text('MESSAGE_EXCEPTION_INVALID_TARGET'))
        return false
    end
    if not M.cast(me, you, spell, { mp = mp, sound = sound, effect = effect }) then
        return false
    end

    if execute_mob_spell_hit(me, you, spell) then
        you:heal(hp)
    end
    return true
end

function M.heal_near(me, you, spell, opts)
    opts = opts or {}
    local hp = opts.hp or 0
    local mp = opts.mp or 0
    local sound = opts.sound
    local effect = opts.effect
    if me:is(OBJECT_TYPE.CHARACTER) then
        local err = me:assert(STATE.GHOST, STATE.RIDING)
        if err then
            me:message(err)
            return false
        end
    end
    if not you:is(OBJECT_TYPE.CHARACTER) or you:assert(STATE.GHOST) then
        me:message(text('MESSAGE_EXCEPTION_INVALID_TARGET'))
        return false
    end
    if me:mp() < mp then
        M.message_mp_lack(me)
        return false
    end
    me:mp_down(mp)
    local targets = {}
    for _, ch in pairs(M.near(you, OBJECT_TYPE.CHARACTER)) do
        if not ch:assert(STATE.GHOST) then
            table.insert(targets, ch)
        end
    end
    table.insert(targets, you)
    me:action(ACTION.CAST_SPELL, DURATION.SPELL, 1)
    M.message_learned(me, spell)
    for _, ch in pairs(targets) do
        if execute_mob_spell_hit(me, ch, spell) then
            ch:heal(hp)
        end
        if effect then
            ch:effect(effect)
        end
        if sound then
            ch:sound(sound)
        end
        if me ~= ch then
            M.message_learned_other(ch, me, spell)
        end
    end
    return true
end

function M.baekho_delay(mp)
    local delay = mp / 10000
    if mp > 100000 then
        delay = delay - (mp - 100000) / 100000
    end
    return math.max(0, math.floor(delay))
end

function M.heal_group(me, spell, opts)
    opts = opts or {}
    local hp = opts.hp or 0
    local mp = opts.mp or 0
    local sound = opts.sound
    local effect = opts.effect
    if me:is(OBJECT_TYPE.CHARACTER) then
        local err = me:assert(STATE.GHOST, STATE.RIDING)
        if err then
            me:message(err)
            return false
        end
    end
    local map = me:map()
    if not map then
        return false
    end
    local group = me:group()
    if not group then
        me:message(text('SCRIPT_LIB_SPELL_DBC74381'))
        return false
    end
    if me:mp() < mp then
        M.message_mp_lack(me)
        return false
    end
    me:mp_down(mp)
    me:action(ACTION.CAST_SPELL, DURATION.SPELL, 1)
    M.message_learned(me, spell)
    for _, ch in pairs(group:nears(map, { me:position() })) do
        if me ~= ch and not ch:assert(STATE.GHOST) then
            if execute_mob_spell_hit(me, ch, spell) then
                ch:heal(hp)
            end
            if effect then ch:effect(effect) end
            if sound then ch:sound(sound) end
            M.message_learned_other(ch, me, spell)
        end
    end
    return true
end

function M.heal_group_baekho(me, spell, opts)
    opts = opts or {}
    local sound = opts.sound
    local effect = opts.effect
    if me:is(OBJECT_TYPE.CHARACTER) then
        local err = me:assert(STATE.GHOST, STATE.RIDING)
        if err then
            me:message(err)
            return false
        end
    end
    local map = me:map()
    if not map then
        return false
    end
    local group = me:group()
    if not group then
        me:message(text('SCRIPT_LIB_SPELL_DBC74381'))
        return false
    end
    local near_by_name = {}
    for _, ch in pairs(group:nears(map, { me:position() })) do
        near_by_name[ch:name()] = ch
    end
    local targets = {}
    for _, name in ipairs(group:members()) do
        local ch = near_by_name[name]
        if ch ~= nil and me ~= ch and not ch:assert(STATE.GHOST) then
            table.insert(targets, ch)
        end
    end
    if #targets == 0 then
        return false
    end
    local start_mp = me:mp()
    local rem = start_mp
    local heals = {}
    local delay_mp = start_mp
    for i = 1, #targets do
        delay_mp = rem
        heals[i] = rem * 3 // 2
        rem = rem // 2
    end
    local cost = start_mp - rem
    if me:mp() < cost then
        M.message_mp_lack(me)
        return false
    end
    me:mp_down(cost)
    me:action(ACTION.CAST_SPELL, DURATION.SPELL, 1)
    M.message_learned(me, spell)
    for i, ch in ipairs(targets) do
        if execute_mob_spell_hit(me, ch, spell) then
            ch:heal(heals[i])
        end
        if effect then
            ch:effect(effect)
        end
        if sound then
            ch:sound(sound)
        end
        M.message_learned_other(ch, me, spell)
    end
    return true, M.baekho_delay(delay_mp)
end

function M.disguise_look(me, mobs, name)
    local names = {}
    for _, mob in ipairs(mobs) do
        local mob_name
        local look
        if type(mob) == 'table' then
            mob_name = mob.name
            look = mob.look
        else
            mob_name = mob:name()
            look = mob:look()
        end

        if mob_name == name then
            return look
        end
        table.insert(names, mob_name)
    end

    me:message(text('SCRIPT_LIB_SPELL_C7CAEA1B'))
    for _, mob_name in ipairs(names) do
        me:message(mob_name)
    end
    return nil
end

function M.disguise(me, mobs, name, spell, opts)
    opts            = opts or {}
    local mp        = opts.mp or 0
    local sound     = opts.sound
    local effect    = opts.effect
    local buff_time = opts.buff_time or 0

    if me:is(OBJECT_TYPE.CHARACTER) then
        local err = me:assert(STATE.GHOST, STATE.RIDING)
        if err then
            me:message(err)
            return false
        end
    end

    local look = M.disguise_look(me, mobs, name)
    if not look then
        return false
    end

    if M.buff_cast(me, me, spell, { mp = mp, sound = sound, effect = effect }) then
        me:buff(spell, buff_time)
        me:mimic({ disguise = look, armor_color = me:armor_color() })
        return true
    end

    return false
end

function M.nears_exclude_item(me)
    local result = {}
    for _, obj in pairs(me:nears()) do
        if not obj:is(OBJECT_TYPE.ITEM) then
            table.insert(result, obj)
        end
    end
    return result
end

function M.front_exclude_item(me)
    local x, y = me:front_position()
    for _, obj in pairs(me:nears()) do
        if obj:is(OBJECT_TYPE.ITEM) then
            goto CONTINUE
        end

        local obj_x, obj_y = obj:position()
        if obj_x == x and obj_y == y then
            return obj
        end
        ::CONTINUE::
    end
    return nil
end

function M.front_obj(x, y, direction, step, objects, type)
    if direction == DIRECTION.LEFT then
        x = x - step
    elseif direction == DIRECTION.RIGHT then
        x = x + step
    elseif direction == DIRECTION.TOP then
        y = y - step
    else
        y = y + step
    end

    for _, obj in pairs(objects) do
        local obj_x, obj_y = obj:position()
        if x == obj_x and y == obj_y then
            if type == nil then
                if not obj:is(OBJECT_TYPE.ITEM) then
                    return obj
                end
            elseif obj:is(type) then
                return obj
            end
        end
    end

    return nil
end

function M.failed_attack(me, sp, delay)
    if sp ~= nil and (delay or 0) > 0 and me:is(OBJECT_TYPE.CHARACTER) then
        me:spell(sp):delay(delay)
    end
    local message = text('SCRIPT_LIB_SPELL_3C90782A')
    me:chat(message, CHAT_TYPE.BLUE)
    broadcast(string.format('[%s]: %s', me:name(), message), MESSAGE_TYPE.SHOUT, BROADCAST_TYPE.WORLD,
        { respect_roar = true })
end

function M.weapon_damage(me, mp, message, damage)
    local mp = 60
    if me:mp() < mp then
        M.message_mp_lack(me)
        return false
    end
    me:mp_down(mp)

    local weapon = me:weapon()
    if weapon ~= nil and weapon:model():named(message, { locale = locale() }) then
        me:message(text('SCRIPT_LIB_SPELL_56777066', message))
        me:weapon_damage(damage)
        return true
    else
        me:message(text('SCRIPT_LIB_SPELL_1AED9DB8'))
        return false
    end
end

return M
