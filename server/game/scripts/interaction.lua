-- C++ entry points (see server/game/src/handler and object code).
local lib = require('lib.interaction')
local spell = require('lib.spell')
local npc = require('lib.npc')
local command = require('lib.command')
local castle_lib = require('lib.castle')

local npc_chat_handlers = {
    {
        priority = 10,
        anchors = { '산다', '줘', '주세요' },
        pattern = lib.chat_regex.BUY,
        condition = function(npc_obj)
            return #npc_obj:model():sell() > 0
        end,
        func = function(me, npc_obj, params)
            local count = 1
            if params.count ~= nil then
                count = tonumber(params.count)
            end
            return npc.sell_item(me, npc_obj, params.name, count)
        end,
    },
    {
        priority = 20,
        anchors = { '판다', '팜', '팔게' },
        pattern = lib.chat_regex.SELL,
        condition = function(npc_obj)
            return npc_obj:model():buy() ~= nil
        end,
        func = function(me, npc_obj, params)
            local count = nil
            if params.all ~= nil then
                count = nil
            elseif params.count ~= nil then
                count = tonumber(params.count)
            else
                count = 1
            end
            return npc.buy_item(me, npc_obj, params.name, count)
        end,
    },
    {
        priority = 30,
        anchors = { '고쳐', '수리' },
        pattern = lib.chat_regex.REPAIR,
        condition = function(npc_obj)
            local interaction = npc_obj:model():interaction()
            return (interaction & NPC_INTERACTION.REPAIR) == NPC_INTERACTION.REPAIR
        end,
        func = function(me, npc_obj, params)
            if params.all ~= nil then
                return npc.repair(me, npc_obj, nil)
            elseif params.name ~= nil then
                return npc.repair(me, npc_obj, params.name)
            else
                return false
            end
        end,
    },
    {
        priority = 40,
        anchors = { '맡아' },
        pattern = lib.chat_regex.DEPOSIT_MONEY,
        condition = function(npc_obj)
            local interaction = npc_obj:model():interaction()
            return (interaction & NPC_INTERACTION.DEPOSIT_MONEY) == NPC_INTERACTION.DEPOSIT_MONEY
        end,
        func = function(me, npc_obj, params)
            local money = nil
            if params.all ~= nil then
                money = me:money()
            elseif params.money ~= nil then
                money = tonumber(params.money)
            else
                return false
            end
            return npc.deposit_money(me, npc_obj, money)
        end,
    },
    {
        priority = 50,
        anchors = { '돌려' },
        pattern = lib.chat_regex.WITHDRAW_MONEY,
        condition = function(npc_obj)
            local interaction = npc_obj:model():interaction()
            return (interaction & NPC_INTERACTION.DEPOSIT_MONEY) == NPC_INTERACTION.DEPOSIT_MONEY
        end,
        func = function(me, npc_obj, params)
            local money = nil
            if params.all ~= nil then
                money = nil
            elseif params.money ~= nil then
                money = tonumber(params.money)
            else
                return false
            end
            return npc.withdraw_money(me, npc_obj, money)
        end,
    },
    {
        priority = 60,
        anchors = { '맡아' },
        pattern = lib.chat_regex.STORE_ITEM,
        condition = function(npc_obj)
            local interaction = npc_obj:model():interaction()
            return (interaction & NPC_INTERACTION.STORE_ITEM) == NPC_INTERACTION.STORE_ITEM
        end,
        func = function(me, npc_obj, params)
            local count = nil
            if params.all ~= nil then
                count = nil
            elseif params.count ~= nil then
                count = tonumber(params.count)
            else
                count = 1
            end
            return npc.store_item(me, npc_obj, params.name, count)
        end,
    },
    {
        priority = 70,
        anchors = { '돌려' },
        pattern = lib.chat_regex.RETRIEVE_ITEM,
        condition = function(npc_obj)
            local interaction = npc_obj:model():interaction()
            return (interaction & NPC_INTERACTION.STORE_ITEM) == NPC_INTERACTION.STORE_ITEM
        end,
        func = function(me, npc_obj, params)
            local count = nil
            if params.all ~= nil then
                count = nil
            elseif params.count ~= nil then
                count = tonumber(params.count)
            else
                count = 1
            end
            return npc.retrieve_item(me, npc_obj, params.name, count)
        end,
    },
    {
        priority = 80,
        anchors = { '파니', '파냐', '팔고' },
        pattern = lib.chat_regex.SELL_LIST,
        condition = function(npc_obj)
            return #npc_obj:model():sell() > 0
        end,
        func = function(me, npc_obj, params)
            return npc.sell_item_list(me, npc_obj)
        end,
    },
    {
        priority = 90,
        anchors = { '사니', '사냐', '사고' },
        pattern = lib.chat_regex.BUY_LIST,
        condition = function(npc_obj)
            return npc_obj:model():buy() ~= nil
        end,
        func = function(me, npc_obj, params)
            return npc.buy_item_list(me, npc_obj)
        end,
    },
    {
        priority = 100,
        anchors = { '얼마' },
        pattern = lib.chat_regex.SELL_PRICE,
        condition = function(npc_obj)
            return #npc_obj:model():sell() > 0
        end,
        func = function(me, npc_obj, params)
            return npc.sell_item_price(me, npc_obj, params.name)
        end,
    },
    {
        priority = 110,
        anchors = { '얼마에' },
        pattern = lib.chat_regex.BUY_PRICE,
        condition = function(npc_obj)
            return npc_obj:model():buy() ~= nil
        end,
        func = function(me, npc_obj, params)
            return npc.buy_item_price(me, npc_obj, params.name)
        end,
    },
    {
        priority = 120,
        anchors = { '맡고' },
        pattern = lib.chat_regex.DEPOSITED_MONEY,
        condition = function(npc_obj)
            local interaction = npc_obj:model():interaction()
            return (interaction & NPC_INTERACTION.DEPOSIT_MONEY) == NPC_INTERACTION.DEPOSIT_MONEY
        end,
        func = function(me, npc_obj, params)
            return npc.deposited_money(me, npc_obj)
        end,
    },
    {
        priority = 130,
        anchors = { '명명', '이름을' },
        pattern = lib.chat_regex.RENAME_WEAPON,
        condition = function(npc_obj)
            local interaction = npc_obj:model():interaction()
            return (interaction & NPC_INTERACTION.RENAME) == NPC_INTERACTION.RENAME
        end,
        func = function(me, npc_obj, params)
            return npc.rename_weapon(me, npc_obj, params.weapon, params.name)
        end,
    },
    {
        priority = 140,
        anchors = { '맡고' },
        pattern = lib.chat_regex.HOLD_ITEM_LIST,
        condition = function(npc_obj)
            local interaction = npc_obj:model():interaction()
            return (interaction & NPC_INTERACTION.STORE_ITEM) == NPC_INTERACTION.STORE_ITEM
        end,
        func = function(me, npc_obj, params)
            return npc.store_item_list(me, npc_obj)
        end,
    },
    {
        priority = 150,
        anchors = { '맡고', '몇', '얼마나' },
        pattern = lib.chat_regex.HOLD_ITEM_COUNT,
        condition = function(npc_obj)
            local interaction = npc_obj:model():interaction()
            return (interaction & NPC_INTERACTION.STORE_ITEM) == NPC_INTERACTION.STORE_ITEM
        end,
        func = function(me, npc_obj, params)
            return npc.store_item_count(me, npc_obj, params.name)
        end,
    },
    {
        priority = 160,
        anchors = { '살려' },
        pattern = lib.chat_regex.REVIVE,
        condition = function(npc_obj)
            local interaction = npc_obj:model():interaction()
            return (interaction & NPC_INTERACTION.REVIVE) == NPC_INTERACTION.REVIVE
        end,
        func = function(me, npc_obj, params)
            return npc.revive(me, npc_obj, params.no ~= nil)
        end,
    },
    {
        priority = 170,
        anchors = { '감사합니다', '고맙습니다' },
        literal = true,
        condition = function(npc_obj)
            local interaction = npc_obj:model():interaction()
            return (interaction & NPC_INTERACTION.REVIVE) == NPC_INTERACTION.REVIVE
        end,
        func = function(me, npc_obj, params)
            return npc.appreciate(me, npc_obj)
        end,
    },
    {
        priority = 180,
        anchors = { '참가' },
        literal = true,
        func = function(me, npc_obj, params)
            return me:script(string.format('scripts/npc/%d.lua', npc_obj:model():id()), 'on_join', npc_obj) == true
        end,
    },
    {
        priority = 190,
        anchors = { '검정깃발' },
        literal = true,
        func = function(me, npc_obj, params)
            return me:script(string.format('scripts/npc/%d.lua', npc_obj:model():id()), 'on_black_flag', npc_obj) == true
        end,
    },
    {
        priority = 200,
        anchors = { '안녕' },
        literal = true,
        func = function(me, npc_obj, params)
            return me:script(string.format('scripts/npc/%d.lua', npc_obj:model():id()), 'on_hello', npc_obj) == true
        end,
    },
}

local npc_chat_handlers_by_anchor = {}

for _, handler in ipairs(npc_chat_handlers) do
    for _, anchor in ipairs(handler.anchors) do
        local bucket = npc_chat_handlers_by_anchor[anchor]
        if bucket == nil then
            bucket = {}
            npc_chat_handlers_by_anchor[anchor] = bucket
        end
        table.insert(bucket, handler)
    end
end

local function collect_npc_chat_handlers(message)
    local seen = {}
    local candidates = {}

    for anchor, handlers in pairs(npc_chat_handlers_by_anchor) do
        if string.find(message, anchor, 1, true) ~= nil then
            for _, handler in ipairs(handlers) do
                if seen[handler] == nil then
                    seen[handler] = true
                    table.insert(candidates, handler)
                end
            end
        end
    end

    table.sort(candidates, function(a, b)
        return a.priority < b.priority
    end)

    return candidates
end

local function dispatch_npc_chat(me, npcs, message)
    local candidates = collect_npc_chat_handlers(message)

    for _, handler in ipairs(candidates) do
        local params = nil
        if handler.literal then
            params = {}
        else
            params = regex(handler.pattern, message)
            if params == nil then
                goto continue_handler
            end
        end

        for _, npc_obj in ipairs(npcs) do
            if handler.condition ~= nil then
                if not handler.condition(npc_obj) then
                    goto continue_npc
                end
            end
            if handler.func(me, npc_obj, params) then
                return true
            end
            ::continue_npc::
        end
        ::continue_handler::
    end

    return false
end

local function make_baram_birth_label()
    local epoch = os.time { year = 1996, month = 3, day = 31, hour = 0, min = 0, sec = 0 }
    local now = os.time()
    local diff_sec = now - epoch
    local total_ms = diff_sec * 1000

    -- 1 Baram day = 3 real hours = 10800000 milliseconds
    local baram_days = math.floor(total_ms / 10800000)
    local baram_year = math.floor(baram_days / 365) + 1
    local remain_days = baram_days % 365
    local baram_month = math.min(math.floor(remain_days / 30) + 1, 12)

    local season
    if baram_month == 12 or baram_month == 1 or baram_month == 2 then
        season = text('SCRIPT_INTERACTION_CC89F131')
    elseif baram_month >= 3 and baram_month <= 5 then
        season = text('SCRIPT_INTERACTION_AE74B19E')
    elseif baram_month >= 6 and baram_month <= 8 then
        season = text('SCRIPT_INTERACTION_BCD8E1C6')
    else
        season = text('SCRIPT_INTERACTION_801E290B')
    end

    return text('SCRIPT_INTERACTION_6A81CBBA', baram_year, season)
end

-- Matchmaking events (see server/game/src/matchmaker.cpp, handler/amqp/matchmaking_*.cpp)
-- reason: 0=timeout, 1=decline
-- outcome: 0=excluded, 1=requeued

local function matchmaking_clear_timer(me)
    me:timer(0, TIMER_TYPE.OFF)
end

local function clan_changed(me)
    castle_lib.strip_all(me)
    castle_lib.evict(me)
end

local function strike(me, you, facing, rate, sound)
    if you == nil or not spell.damageable_life(me, you) or lib.is_miss(me, you, facing) then
        return 0
    end

    lib.damage(me, you, rate, sound)
    return 1
end

local function on_attack(me, additional_attack, victim)
    local map = me:map()
    if map == nil then
        return 0
    end

    local pk = castle_lib.map_pk_enabled(me)
    local enemy_type = OBJECT_TYPE.LIFE
    if not pk or (me:is(OBJECT_TYPE.CHARACTER) and me:option(OPTION.PK_PROTECT)) then
        enemy_type = OBJECT_TYPE.MOB
    end

    if additional_attack == nil then
        additional_attack = false
    end

    if not additional_attack then
        me:action(ACTION.ATTACK, DURATION.ATTACK)
    end

    local weapon = nil
    local is_bow = false
    if me:is(OBJECT_TYPE.CHARACTER) then
        weapon = me:weapon()
        if weapon ~= nil then
            local model = weapon:model()
            is_bow = model:type() == WEAPON_TYPE.BOW

            local sound = model:sound()
            if sound == 0 then
                if not is_bow then
                    sound = SOUND.SWING
                end
            end
            if not additional_attack then
                me:sound(sound)
            end
        end
    end

    local count = 0
    local x, y = me:position()
    local direction = me:direction()
    if is_bow then
        count = count + strike(me, me:front(enemy_type, 14), 'front', nil, 701)
    else
        local front = victim
        if front == nil then
            front = me:front(enemy_type)
        end
        local damaged_sound = nil
        if weapon ~= nil then
            damaged_sound = SOUND.DAMAGE
        end
        count = count + strike(me, front, 'front', nil, damaged_sound)

        if me:isbuff('측면공격') then
            local points = {}
            if direction == DIRECTION.LEFT or direction == DIRECTION.RIGHT then
                table.insert(points, { x, y - 1 })
                table.insert(points, { x, y + 1 })
            else
                table.insert(points, { x - 1, y })
                table.insert(points, { x + 1, y })
            end

            local nears = me:nears(enemy_type, points, false)
            for _, obj in pairs(nears) do
                count = count + strike(me, obj, 'side', 0.4, damaged_sound)
            end
        end

        if me:isbuff('후면공격') then
            local points = {}
            if direction == DIRECTION.LEFT then
                table.insert(points, { x + 1, y })
            elseif direction == DIRECTION.TOP then
                table.insert(points, { x, y + 1 })
            elseif direction == DIRECTION.RIGHT then
                table.insert(points, { x - 1, y })
            else
                table.insert(points, { x, y - 1 })
            end

            local nears = me:nears(enemy_type, points, false)
            for _, obj in pairs(nears) do
                count = count + strike(me, obj, 'back', 0.5, damaged_sound)
            end
        end
    end

    if me:isbuff('투명') and count > 0 then
        me:unbuff('투명')
    end

    if me:isbuff('분신') and not additional_attack then
        count = count + on_attack(me, true, victim)
    end

    lib.any_action(me)
    return count
end

local function on_npc_chat(me, message, shout)
    if me:trading() then
        return false
    end

    local map = me:map()
    if map == nil then
        return false
    end

    local npcs = {}
    if shout then
        npcs = map:objects(OBJECT_TYPE.NPC)
    else
        local x, y = me:position()
        npcs = map:nears({ x, y }, OBJECT_TYPE.NPC)
    end

    if #npcs == 0 then
        return false
    end

    return dispatch_npc_chat(me, npcs, message)
end

return {
    on_attack = on_attack,

    on_character_kill = function(killer, victim)
        if killer == nil or victim == nil then
            return
        end
        if not killer:is(OBJECT_TYPE.CHARACTER) or not victim:is(OBJECT_TYPE.CHARACTER) then
            return
        end
        if not castle_lib.map_siege_castle(victim) then
            return
        end
        if not castle_lib.map_pk_enabled(victim) then
            return
        end

        broadcast(text('SCRIPT_INTERACTION_B9B7CD58', victim:name(), killer:name()), MESSAGE_TYPE.WORLD)
    end,

    on_equipment_active = function(me, parts, equipment)
        if parts == EQUIPMENT_PARTS.WEAPON and me:weapon_damage() > 0 then
            me:message(text('SCRIPT_INTERACTION_94D6FE5F'))
            me:weapon_damage(0)
        end

        lib.any_action(me)
    end,

    on_equipment_inactive = function(me, parts, equipment)
        if parts == EQUIPMENT_PARTS.WEAPON and me:weapon_damage() > 0 then
            me:message(text('SCRIPT_INTERACTION_94D6FE5F'))
            me:weapon_damage(0)
        end

        lib.any_action(me)
    end,

    on_loot = function(me)
        for _, buff_name in pairs(spell.relative_buff_name('투명')) do
            if me:isbuff(buff_name) then
                spell.uncloak(me)
                me:unbuff(buff_name)
            end
        end

        if me:super_hide() then
            me:super_hide(false)
            spell.uncloak(me)
        end

        lib.any_action(me)
    end,

    on_door = function(me)
        local map = me:map()
        local door = map:door(me)
        if door == nil then
            return
        end

        local key = me:item('파란열쇠')
        local locked = door:locked()
        if door:locked() and key == nil then
            me:message(text('MESSAGE_DOOR_LOCKED'))
            return
        end

        local opened = door:toggle()
        if opened == nil then
            me:message(text('SCRIPT_INTERACTION_F6A95D5E'))
        else
            if opened then
                me:message(text('MESSAGE_DOOR_OPEN'))
            else
                me:message(text('MESSAGE_DOOR_CLOSE'))
            end
            lib.any_action(me)
        end
    end,

    on_move = function(me)
        lib.any_action(me)
    end,

    on_direction = function(me)
        lib.any_action(me)
    end,

    on_chat = function(me, message)
        if string.sub(message, 1, 1) == '/' then
            message = string.sub(message, 2, string.len(message))
            local args = lib.string_split(message, ' ')

            local cmd = args[1]
            if command.functions[cmd] == nil then
                return false
            end

            local cmd_data = command.functions[cmd]
            local cmd_func = nil
            local required_privilege = ROLE.USER

            if type(cmd_data) == 'table' then
                cmd_func = cmd_data['command']
                required_privilege = cmd_data['privilege'] or ROLE.USER
            else
                cmd_func = cmd_data
            end

            if me:role() < required_privilege then
                me:log_command('/' .. message, false)
                me:message(text('SCRIPT_INTERACTION_DF8F2AC3'))
                return true
            end

            me:log_command('/' .. message, true)
            table.remove(args, 1)
            return cmd_func(me, args)
        end

        return false
    end,

    on_npc_chat = on_npc_chat,

    on_clan_changed = clan_changed,

    on_login = function(me, first_login, transfer)
        clan_changed(me)
        if transfer then
            return
        end

        local clan = me:clan()
        if clan ~= nil and me:role() <= ROLE.USER then
            clan:message(text('SCRIPT_INTERACTION_46B34B18', clan:name(), me:name()), MESSAGE_TYPE.NOTIFY)
        end

        if first_login then
            me:push_achievement(0, text('SCRIPT_INTERACTION_91F15376', make_baram_birth_label()), 0, 47)
        end
        if me:birthday() ~= nil then
            return
        end

        me:script('scripts/npc/0.lua', 'on_birthday', id2npc(0))
    end,

    on_matchmaking_enqueue = function(me, match_type, ticket_id)
        me:timer(1200, TIMER_TYPE.INCREASE)
        me:message(text('SCRIPT_INTERACTION_D60DC963', match_type), MESSAGE_TYPE.STATE)
    end,

    on_matchmaking_dequeue = function(me, match_type, ticket_id, reason)
        matchmaking_clear_timer(me)
        me:message(reason or text('SCRIPT_INTERACTION_030FDBBD', match_type), MESSAGE_TYPE.STATE)
    end,

    on_matchmaking_decline = function(me, match_id, match_type)
        matchmaking_clear_timer(me)
        me:message(text('SCRIPT_INTERACTION_C1F103AA', match_type), MESSAGE_TYPE.STATE)
    end,

    on_matchmaking_confirm = function(me, match_id, match_type)
        me:message(text('SCRIPT_INTERACTION_F6A7986D', match_type), MESSAGE_TYPE.STATE)
    end,

    on_matchmaking_proposed = function(me, match_id, match_type, confirm_seconds)
        me:timer(confirm_seconds, TIMER_TYPE.DECREASE)
        me:message(text('SCRIPT_INTERACTION_3F831057', confirm_seconds, match_type),
            MESSAGE_TYPE.STATE
        )

        local npc = id2npc(0)
        local selected, button = me:list(npc, text('SCRIPT_INTERACTION_8CB73BE7'), { text('MESSAGE_YES'), text('MESSAGE_NO') }, { prev = false })
        if button == DIALOG_RESULT.QUIT then
            return
        end

        if selected == 1 then
            local err = me:matchmaker():confirm()
            if err ~= nil then
                me:message(text('SCRIPT_INTERACTION_41FAA166'), MESSAGE_TYPE.STATE)
            end
        else
            local err = me:matchmaker():decline()
            if err ~= nil then
                me:message(text('SCRIPT_INTERACTION_662D3AE8'), MESSAGE_TYPE.STATE)
            end
        end
    end,

    on_matchmaking_ready = function(me, match_id, match_type, match_team, match_expected, match_team_count)
        matchmaking_clear_timer(me)
        local dest = match_transfer(match_id)
        if dest == nil then
            me:message(text('SCRIPT_INTERACTION_BF67DDB9'), MESSAGE_TYPE.STATE)
            return
        end
        me:transfer_to(dest.ip, dest.port, dest.id, {
            match_id = match_id,
            match_type = match_type,
            match_team = match_team,
            match_expected = match_expected,
            match_team_count = match_team_count
        })
    end,

    on_matchmaking_dissolved = function(me, match_id, match_type, reason, outcome)
        if outcome == 1 then
            me:timer(1200, TIMER_TYPE.INCREASE)
            if reason == 0 then
                me:message(text('SCRIPT_INTERACTION_30C22550', match_type),
                    MESSAGE_TYPE.STATE
                )
            else
                me:message(text('SCRIPT_INTERACTION_6C52650A', match_type),
                    MESSAGE_TYPE.STATE
                )
            end
        else
            matchmaking_clear_timer(me)
            if reason == 0 then
                me:message(text('SCRIPT_INTERACTION_C2C18C41', match_type), MESSAGE_TYPE.STATE)
            else
                me:message(text('SCRIPT_INTERACTION_C9A5E975', match_type), MESSAGE_TYPE.STATE)
            end
        end
    end
}
