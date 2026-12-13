local sky_maze = require('lib.sky_maze')
local siege = require('schedule.siege')

local M = {}

M.functions = {
    ['명령어'] = {
        ['privilege'] = ROLE.USER,
        ['usage'] = text('SCRIPT_LIB_COMMAND_25FCB2D4'),
        ['command'] = function(me, args)
            local user_role = me:role()
            local available_commands = {}

            for cmd_name, cmd_data in pairs(M.functions) do
                if cmd_name ~= '명령어' then
                    local privilege = nil
                    local usage = nil

                    if type(cmd_data) == 'table' then
                        privilege = cmd_data['privilege'] or ROLE.ADMIN
                        usage = cmd_data['usage'] or ''
                    else
                        privilege = ROLE.ADMIN
                        usage = text('SCRIPT_LIB_COMMAND_2B3759A9')
                    end

                    if user_role >= privilege then
                        table.insert(available_commands, {
                            name = cmd_name,
                            usage = usage,
                            privilege = privilege
                        })
                    end
                end
            end

            table.sort(available_commands, function(a, b)
                return a.name < b.name
            end)

            me:message(text('SCRIPT_LIB_COMMAND_260BA451'), MESSAGE_TYPE.BROWN)
            for i, cmd in ipairs(available_commands) do
                local role_name = ''
                if cmd.privilege == ROLE.OWNER then
                    role_name = '[OWNER]'
                elseif cmd.privilege == ROLE.SUPERADMIN then
                    role_name = '[SUPERADMIN]'
                elseif cmd.privilege == ROLE.ADMIN then
                    role_name = '[ADMIN]'
                elseif cmd.privilege == ROLE.MODERATOR then
                    role_name = '[MODERATOR]'
                end

                local line = string.format("%d. /%s %s", i, cmd.name, cmd.usage)
                if role_name ~= '' then
                    line = line .. ' ' .. role_name
                end
                me:message(line, MESSAGE_TYPE.BROWN)
            end
            me:message(text('SCRIPT_LIB_COMMAND_6D35B948', #available_commands), MESSAGE_TYPE.BROWN)

            return true
        end,
    },

    ['주사위'] = {
        ['privilege'] = ROLE.USER,
        ['usage'] = text('SCRIPT_LIB_COMMAND_FEE96355'),
        ['command'] = function(me, args)
            me:chat(text('SCRIPT_LIB_COMMAND_D3050767', math.random(1, 100)))
            return true
        end,
    },

    ['관리자'] = {
        ['privilege'] = ROLE.ADMIN,
        ['usage'] = text('SCRIPT_LIB_COMMAND_1F2DAD85'),
        ['command'] = function(me, args)
            me:mkspell('강제이동(좌)')
            me:mkspell('강제이동(하)')
            me:mkspell('강제이동(우)')
            me:mkspell('잠복근무')
            me:mkspell('강제이동(상)')
            return true
        end,
    },

    ['관전'] = {
        ['privilege'] = ROLE.ADMIN,
        ['usage'] = text('SCRIPT_LIB_COMMAND_16064696'),
        ['command'] = function(me, args)
            local name = table.unpack(args)
            if not name then
                me:message(text('SCRIPT_LIB_COMMAND_6F63A2FC'))
                return true
            end

            local you = name2ch(name)
            if you == nil then
                me:message(text('SCRIPT_LIB_COMMAND_EC198EE7', name))
                return true
            end

            if me:spectate(you) ~= true then
                me:message(text('SCRIPT_LIB_COMMAND_FF1E1ADE'))
                return true
            end

            me:message(text('SCRIPT_LIB_COMMAND_2C6D641E', name))
            return true
        end,
    },

    ['관전해제'] = {
        ['privilege'] = ROLE.ADMIN,
        ['usage'] = text('SCRIPT_LIB_COMMAND_E84C2DB8'),
        ['command'] = function(me, args)
            if me:spectate() ~= true then
                me:message(text('SCRIPT_LIB_COMMAND_8158C5C5'))
                return true
            end

            me:message(text('SCRIPT_LIB_COMMAND_B3CFBBB7'))
            return true
        end,
    },

    ['권한변경'] = {
        ['privilege'] = ROLE.ADMIN,
        ['usage'] = text('SCRIPT_LIB_COMMAND_7FF4A83E'),
        ['command'] = function(me, args)
            local name, role = table.unpack(args)
            if not name or not role then
                me:message(text('SCRIPT_LIB_COMMAND_E837C459'))
                return true
            end

            role = tonumber(role)
            if not role or role < 0 then
                me:message(text('SCRIPT_LIB_COMMAND_179929AA'))
                return true
            end

            local you = name2ch(name)
            if you == nil then
                me:message(text('SCRIPT_LIB_COMMAND_EC198EE7', name))
                return true
            end

            if you:role() >= me:role() then
                me:message(text('MESSAGE_BULLETIN_NOT_AUTH'))
                return true
            end

            if role >= me:role() then
                me:message(text('MESSAGE_BULLETIN_NOT_AUTH'))
                return true
            end

            you:role(role, me)
            me:message(text('SCRIPT_LIB_COMMAND_5D8F306F', name, role))
            return true
        end,
    },

    ['경험치'] = {
        ['privilege'] = ROLE.ADMIN,
        ['usage'] = text('SCRIPT_LIB_COMMAND_AAEF7117'),
        ['command'] = function(me, args)
            local exp = table.unpack(args)
            if not exp then
                me:message(text('SCRIPT_LIB_COMMAND_BD3BFDA7'))
                return true
            end
            if not me:exp(tonumber(exp)) then
                me:message(text('SCRIPT_LIB_COMMAND_C3A65617'))
            end
            return true
        end,
    },

    ['맵이동'] = {
        ['privilege'] = ROLE.ADMIN,
        ['usage'] = text('SCRIPT_LIB_COMMAND_CFB82611'),
        ['command'] = function(me, args)
            local name, x, y, slot = table.unpack(args)
            if not name then
                me:message(text('SCRIPT_LIB_COMMAND_872C1F60'))
                return true
            end

            local map = name2map(name, { locale = locale() })
            if map == nil then
                me:message(text('SCRIPT_LIB_COMMAND_418BA517', name))
                return true
            end

            if slot ~= nil then
                slot = tonumber(slot)
                if not slot or slot < 1 then
                    me:message(text('SCRIPT_LIB_COMMAND_F407847B'))
                    return true
                end
            end

            if x ~= nil and y ~= nil then
                x = tonumber(x)
                y = tonumber(y)
                if not x or not y then
                    me:message(text('SCRIPT_LIB_COMMAND_06B01F05'))
                    return true
                end
            end

            if slot ~= nil then
                map = map:instance(slot)
                if map == nil then
                    me:message(text('SCRIPT_LIB_COMMAND_FCEF5F5C', name, slot))
                    return true
                end
            end

            -- Without slot always land on S; never CAPACITY/GROUP auto-route to an unknown C.
            local opts = { skip_instance_rule = true }
            if x ~= nil and y ~= nil then
                me:map(map, x, y, opts)
            else
                me:map(map, opts)
            end
            return true
        end,
    },

    ['사운드'] = {
        ['privilege'] = ROLE.ADMIN,
        ['usage'] = text('SCRIPT_LIB_COMMAND_ADEC2981'),
        ['command'] = function(me, args)
            local sound = table.unpack(args)
            if not sound then
                me:message(text('SCRIPT_LIB_COMMAND_B0692EFD'))
                return true
            end
            sound = tonumber(sound)
            if not sound or sound < 0 then
                me:message(text('SCRIPT_LIB_COMMAND_202CD47A'))
                return true
            end
            me:sound(sound)
            return true
        end,
    },

    ['액션'] = {
        ['privilege'] = ROLE.ADMIN,
        ['usage'] = text('SCRIPT_LIB_COMMAND_AEC1944D'),
        ['command'] = function(me, args)
            local action = table.unpack(args)
            if not action then
                me:message(text('SCRIPT_LIB_COMMAND_6DCA8587'))
                return true
            end
            action = tonumber(action)
            if not action or action < 0 then
                me:message(text('SCRIPT_LIB_COMMAND_B494BAC0'))
                return true
            end
            me:action(action)
            return true
        end,
    },

    ['날씨'] = {
        ['privilege'] = ROLE.ADMIN,
        ['usage'] = text('SCRIPT_LIB_COMMAND_595ACD29'),
        ['command'] = function(me, args)
            local value = table.unpack(args)
            if not value then
                me:message(text('SCRIPT_LIB_COMMAND_30B49D57'))
                return true
            end
            value = math.tointeger(tonumber(value))
            if value == nil or weather(value) ~= true then
                me:message(text('SCRIPT_LIB_COMMAND_D88B0530'))
                return true
            end
            me:message(text('SCRIPT_LIB_COMMAND_5B5AC5C9', value))
            return true
        end,
    },

    ['날씨갱신'] = {
        ['privilege'] = ROLE.ADMIN,
        ['usage'] = text('SCRIPT_LIB_COMMAND_09964E91'),
        ['command'] = function(me, args)
            local names = {
                [0] = text('SCRIPT_LIB_COMMAND_9A7F95E7'),
                [1] = text('SCRIPT_LIB_COMMAND_D3B0E1A3'),
                [2] = text('SCRIPT_LIB_COMMAND_374A4989'),
                [3] = text('SCRIPT_LIB_COMMAND_81A0AE3B'),
            }
            local before, after = weather_reroll()
            local before_name = names[before] or tostring(before)
            local after_name = names[after] or tostring(after)
            if before == after then
                me:message(text('SCRIPT_LIB_COMMAND_CE26CDE2', before_name), MESSAGE_TYPE.BROWN)
            else
                me:message(text('SCRIPT_LIB_COMMAND_B25D9163', before_name, after_name), MESSAGE_TYPE.BROWN)
            end
            return true
        end,
    },

    ['밝기'] = {
        ['privilege'] = ROLE.ADMIN,
        ['usage'] = text('SCRIPT_LIB_COMMAND_9CA1C61A'),
        ['command'] = function(me, args)
            local value = table.unpack(args)
            if not value then
                me:message(text('SCRIPT_LIB_COMMAND_4D3ED1BD'))
                return true
            end
            value = tonumber(value)
            if not value or value < 0 then
                me:message(text('SCRIPT_LIB_COMMAND_D70FE390'))
                return true
            end
            bright(value)
            return true
        end,
    },

    ['타이머'] = {
        ['privilege'] = ROLE.ADMIN,
        ['usage'] = text('SCRIPT_LIB_COMMAND_BE1464FA'),
        ['command'] = function(me, args)
            local time_arg = args[1]
            local mode_arg = args[2]
            if not time_arg then
                me:message(text('SCRIPT_LIB_COMMAND_72CF50AB'))
                me:message(text('SCRIPT_LIB_COMMAND_65792A30'))
                return true
            end

            if time_arg == '제거' then
                me:timer(0, TIMER_TYPE.OFF)
                return true
            else
                local time = tonumber(time_arg)
                if not time or time < 0 then
                    me:message(text('SCRIPT_LIB_COMMAND_133DFFC6'))
                    return true
                end

                local timer_type = TIMER_TYPE.DECREASE
                if mode_arg then
                    if mode_arg == '증가' then
                        timer_type = TIMER_TYPE.INCREASE
                    elseif mode_arg == '감소' then
                        timer_type = TIMER_TYPE.DECREASE
                    else
                        me:message(text('SCRIPT_LIB_COMMAND_72CF50AB'))
                        return true
                    end
                end

                me:timer(time, timer_type)
                return true
            end
        end,
    },

    ['스크립트타이머'] = {
        ['privilege'] = ROLE.ADMIN,
        ['usage'] = text('SCRIPT_LIB_COMMAND_46DCE883'),
        ['command'] = function(me, args)
            local action = args[1]
            if action ~= '시작' and action ~= '중지' then
                me:message(text('SCRIPT_LIB_COMMAND_F4D43092'))
                return true
            end

            local map_id = tonumber(args[2])
            local map = nil
            if map_id ~= nil then
                map = id2map(map_id)
            else
                map = me:map()
                if map ~= nil then
                    map_id = map:model():id()
                end
            end
            if map == nil then
                me:message(text('SCRIPT_LIB_COMMAND_802BDCF6'))
                return true
            end

            local NAME = 'script_timer_smoke'
            local PATH = 'scripts/lib/script_timer_smoke.lua'

            if action == '중지' then
                local ok = map:cancel_timer(NAME)
                if ok then
                    me:message(text('SCRIPT_LIB_COMMAND_33717180', map_id, NAME))
                else
                    me:message(text('SCRIPT_LIB_COMMAND_E7534430'))
                end
                return true
            end

            local interval = tonumber(args[3]) or 1000
            if interval <= 0 then
                me:message(text('SCRIPT_LIB_COMMAND_ADE58E4B'))
                return true
            end

            local id = map:set_timer(interval, PATH, 'on_tick', { name = NAME })
            if id == nil then
                me:message(text('SCRIPT_LIB_COMMAND_A5B9F8BA'))
                return true
            end

            me:message(text('SCRIPT_LIB_COMMAND_59343300', map_id, interval, tostring(id)))
            return true
        end,
    },

    ['현재시간'] = {
        ['privilege'] = ROLE.ADMIN,
        ['usage'] = text('SCRIPT_LIB_COMMAND_EAC58B5A'),
        ['command'] = function(me, args)
            if #args == 0 then
                local dt = datetime()
                if dt.lunar_year ~= nil then
                    local leap = dt.lunar_leap and text('SCRIPT_LIB_COMMAND_CBBDE047') or ''
                    me:message(text('SCRIPT_LIB_COMMAND_CD1D8A21', dt.year, dt.month, dt.day, dt.hour, dt.minute, dt.second, dt.lunar_year, dt.lunar_month, dt.lunar_day, leap),
                        MESSAGE_TYPE.BROWN)
                else
                    me:message(text('SCRIPT_LIB_COMMAND_2CCE77E8', dt.year, dt.month, dt.day, dt.hour, dt.minute, dt.second), MESSAGE_TYPE.BROWN)
                end
                return true
            end

            local lunar = args[#args] == '음력'
            local date_args = args
            if lunar then
                date_args = { table.unpack(args, 1, #args - 1) }
            end

            local value = table.concat(date_args, ' ')
            if not string.match(value, '^%d%d%d%d%-%d%d%-%d%d %d%d:%d%d:%d%d$') then
                me:message(text('SCRIPT_LIB_COMMAND_E0AAAA96'))
                return true
            end

            if lunar then
                local y, m, d, hh, mm, ss = string.match(value, '^(%d%d%d%d)%-(%d%d)%-(%d%d) (%d%d):(%d%d):(%d%d)$')
                local solar, err = from_lunar({
                    year = tonumber(y),
                    month = tonumber(m),
                    day = tonumber(d),
                    leap = false,
                }, tonumber(hh), tonumber(mm), tonumber(ss))
                if solar == nil then
                    me:message(text('SCRIPT_LIB_COMMAND_892BB444', err or "unknown error"), MESSAGE_TYPE.BROWN)
                    return true
                end
                value = string.format("%04d-%02d-%02d %02d:%02d:%02d",
                    solar.year, solar.month, solar.day, solar.hour, solar.minute, solar.second)
            end

            local success, error_message = now(value)
            if success then
                if lunar then
                    me:message(text('SCRIPT_LIB_COMMAND_3D9B8AE3', value), MESSAGE_TYPE.BROWN)
                else
                    me:message(text('SCRIPT_LIB_COMMAND_295831C6', value), MESSAGE_TYPE.BROWN)
                end
            else
                me:message(text('SCRIPT_LIB_COMMAND_33E9AE87', error_message or "unknown error"), MESSAGE_TYPE.BROWN)
            end
            return true
        end,
    },

    ['현재시간초기화'] = {
        ['privilege'] = ROLE.ADMIN,
        ['usage'] = text('SCRIPT_LIB_COMMAND_6B4F834A'),
        ['command'] = function(me, args)
            local success, error_message = now("reset")
            if success then
                me:message(text('SCRIPT_LIB_COMMAND_4228C1EF'), MESSAGE_TYPE.BROWN)
            else
                me:message(text('SCRIPT_LIB_COMMAND_4C5FCBB3', error_message or "unknown error"), MESSAGE_TYPE.BROWN)
            end
            return true
        end,
    },

    ['시간가속'] = {
        ['privilege'] = ROLE.ADMIN,
        ['usage'] = text('SCRIPT_LIB_COMMAND_5632547D'),
        ['command'] = function(me, args)
            local value = table.unpack(args)
            if not value then
                me:message(text('SCRIPT_LIB_COMMAND_B9399862'))
                return true
            end

            local success, error_message = time_forward(value)
            if success then
                me:message(text('SCRIPT_LIB_COMMAND_11AAEE13', value), MESSAGE_TYPE.BROWN)
            else
                me:message(text('SCRIPT_LIB_COMMAND_D52A4E45', error_message or "unknown error"), MESSAGE_TYPE.BROWN)
            end
            return true
        end,
    },

    ['시간역전'] = {
        ['privilege'] = ROLE.ADMIN,
        ['usage'] = text('SCRIPT_LIB_COMMAND_00FCFA62'),
        ['command'] = function(me, args)
            local value = table.unpack(args)
            if not value then
                me:message(text('SCRIPT_LIB_COMMAND_C56FA7C3'))
                return true
            end

            local success, error_message = time_backward(value)
            if success then
                me:message(text('SCRIPT_LIB_COMMAND_5DF75557', value), MESSAGE_TYPE.BROWN)
            else
                me:message(text('SCRIPT_LIB_COMMAND_EDAFF148', error_message or "unknown error"), MESSAGE_TYPE.BROWN)
            end
            return true
        end,
    },

    ['공성시작'] = {
        ['privilege'] = ROLE.ADMIN,
        ['usage'] = text('SCRIPT_LIB_COMMAND_75E74677'),
        ['command'] = function(me, args)
            local name = table.unpack(args)
            if not name then
                me:message(text('SCRIPT_LIB_COMMAND_6E5C1C03'))
                return true
            end

            local divine_beast = siege.NAME_TO_DIVINE_BEAST[name]
            if divine_beast == nil then
                me:message(text('SCRIPT_LIB_COMMAND_E8054B07'))
                return true
            end

            local ok, result = siege.start_siege(divine_beast)
            if ok then
                me:message(text('SCRIPT_LIB_COMMAND_B354B112', name, result), MESSAGE_TYPE.BROWN)
            else
                me:message(text('SCRIPT_LIB_COMMAND_43CD3B59', result or "unknown error"), MESSAGE_TYPE.BROWN)
            end
            return true
        end,
    },

    ['공성종료'] = {
        ['privilege'] = ROLE.ADMIN,
        ['usage'] = text('SCRIPT_LIB_COMMAND_24393853'),
        ['command'] = function(me, args)
            local requested, failed = siege.end_active_sieges()
            if #requested == 0 and #failed == 0 then
                me:message(text('SCRIPT_LIB_COMMAND_0A034151'), MESSAGE_TYPE.BROWN)
            end
            if #requested > 0 then
                me:message(text('SCRIPT_LIB_COMMAND_E60A7255', table.concat(requested, ', ')),
                    MESSAGE_TYPE.BROWN)
            end
            if #failed > 0 then
                me:message(text('SCRIPT_LIB_COMMAND_C692BB94', table.concat(failed, ', ')), MESSAGE_TYPE.BROWN)
            end
            return true
        end,
    },

    ['공성준비'] = {
        ['privilege'] = ROLE.ADMIN,
        ['usage'] = text('SCRIPT_LIB_COMMAND_1C62B053'),
        ['command'] = function(me, args)
            local clan = me:clan()
            if clan == nil or clan:role(me:name()) ~= CLAN_ROLE.MASTER then
                if clan ~= nil then
                    local err = clan:leave(me)
                    if err ~= nil then
                        me:message(text('SCRIPT_LIB_COMMAND_59461C6F', err), MESSAGE_TYPE.BROWN)
                        return true
                    end
                end

                local err = me:create_clan(me:name())
                if err ~= nil then
                    me:message(text('SCRIPT_LIB_COMMAND_59461C6F', err), MESSAGE_TYPE.BROWN)
                    return true
                end
            end

            clan = me:clan()
            me:message(text('SCRIPT_LIB_COMMAND_AEF873D0', clan and clan:name() or '?'), MESSAGE_TYPE.BROWN)
            return true
        end,
    },

    ['타이틀'] = {
        ['privilege'] = ROLE.ADMIN,
        ['usage'] = text('SCRIPT_LIB_COMMAND_37803514'),
        ['command'] = function(me, args)
            local value = table.unpack(args)
            if not value then
                me:message(text('SCRIPT_LIB_COMMAND_54BE9042'))
                return true
            end
            if me:title(value) ~= true then
                me:message(text('SCRIPT_LIB_COMMAND_60898A80'))
            end
            return true
        end,
    },

    ['이펙트'] = {
        ['privilege'] = ROLE.ADMIN,
        ['usage'] = text('SCRIPT_LIB_COMMAND_6536776E'),
        ['command'] = function(me, args)
            local value = table.unpack(args)
            if not value then
                me:message(text('SCRIPT_LIB_COMMAND_C38295FF'))
                return true
            end
            value = tonumber(value)
            if not value or value < 0 then
                me:message(text('SCRIPT_LIB_COMMAND_23FEE8A5'))
                return true
            end
            me:effect(value)
            return true
        end,
    },

    ['변신'] = {
        ['privilege'] = ROLE.ADMIN,
        ['usage'] = text('SCRIPT_LIB_COMMAND_6532A511'),
        ['command'] = function(me, args)
            local value = table.unpack(args)
            if not value then
                me:message(text('SCRIPT_LIB_COMMAND_5A10E795'))
                return true
            end
            value = tonumber(value)
            if not value or value < 0 then
                me:message(text('SCRIPT_LIB_COMMAND_09F4D56A'))
                return true
            end
            -- mob/npc table look = json raw + 0x7FFF (server.init build hook)
            local MOB_LOOK_OFFSET = 0x7FFF
            local wire = value
            if value < MOB_LOOK_OFFSET then
                wire = value + MOB_LOOK_OFFSET
            end
            me:mimic({ disguise = wire, armor_color = me:armor_color() })
            me:message(text('SCRIPT_LIB_COMMAND_A88E75A7', value, wire))
            return true
        end,
    },

    ['랜덤의태'] = {
        ['privilege'] = ROLE.ADMIN,
        ['usage'] = text('SCRIPT_LIB_COMMAND_2AFF2D28'),
        ['command'] = function(me, args)
            me:mimic({
                hair = math.random(1, 102),
                hair_color = math.random(1, 31),
                gender = math.random(1, 2),
                state = math.random(0, 2),
                weapon = math.random(1, 231),
                armor = math.random(1, 231),
                shield = math.random(1, 231),
                disguise = nil
            })
            return true
        end,
    },

    ['변신해제'] = {
        ['privilege'] = ROLE.ADMIN,
        ['usage'] = text('SCRIPT_LIB_COMMAND_A513E949'),
        ['command'] = function(me, args)
            me:mimic(nil)
            return true
        end,
    },

    ['마법배우기'] = {
        ['privilege'] = ROLE.ADMIN,
        ['usage'] = text('SCRIPT_LIB_COMMAND_90F94DAA'),
        ['command'] = function(me, args)
            local name = table.unpack(args)
            if not name then
                me:message(text('SCRIPT_LIB_COMMAND_E6218FDE'))
                return true
            end
            me:mkspell(name, { locale = locale() })
            return true
        end,
    },

    ['마법지우기'] = {
        ['privilege'] = ROLE.ADMIN,
        ['usage'] = text('SCRIPT_LIB_COMMAND_5F52ACC3'),
        ['command'] = function(me, args)
            if #args == 0 then
                me:rmspell()
            else
                local slot = table.unpack(args)
                slot = tonumber(slot)
                if not slot or slot < 0 then
                    me:message(text('SCRIPT_LIB_COMMAND_5B96945F'))
                    return true
                end
                me:rmspell(slot)
            end
            return true
        end,
    },

    ['몬스터생성'] = {
        ['privilege'] = ROLE.ADMIN,
        ['usage'] = text('SCRIPT_LIB_COMMAND_8AD13E91'),
        ['command'] = function(me, args)
            local name, x, y, count_arg = table.unpack(args)
            if not name then
                me:message(text('SCRIPT_LIB_COMMAND_CDD50018'))
                return true
            end

            local count = 1
            if x == nil then
                x, y = me:position()
            elseif y == nil then
                count = tonumber(x)
                if not count or count < 1 then
                    me:message(text('SCRIPT_LIB_COMMAND_AE300459'))
                    return true
                end
                x, y = me:position()
            else
                x = tonumber(x)
                y = tonumber(y)
                if not x or not y then
                    me:message(text('SCRIPT_LIB_COMMAND_06B01F05'))
                    return true
                end
                if count_arg ~= nil then
                    count = tonumber(count_arg)
                    if not count or count < 1 then
                        me:message(text('SCRIPT_LIB_COMMAND_AE300459'))
                        return true
                    end
                end
            end

            for i = 1, count do
                me:spawn_mob(name, x, y, { owned = false, locale = locale() })
            end
            return true
        end,
    },

    ['몬스터범위생성'] = {
        ['privilege'] = ROLE.ADMIN,
        ['usage'] = text('SCRIPT_LIB_COMMAND_A39FBA33'),
        ['command'] = function(me, args)
            local name, distance = table.unpack(args)

            if not name or not distance then
                me:message(text('SCRIPT_LIB_COMMAND_7730861D'))
                return true
            end

            distance = tonumber(distance)
            if not distance or distance < 0 then
                me:message(text('SCRIPT_LIB_COMMAND_AF7F108C'))
                return true
            end

            local player_x, player_y = me:position()
            local spawned_count = 0
            local oids = {}

            local distance_squared = distance * distance
            for dx = -distance, distance do
                for dy = -distance, distance do
                    if dx ~= 0 or dy ~= 0 then
                        local distance_sq = dx * dx + dy * dy

                        if distance_sq <= distance_squared then
                            local target_x = player_x + dx
                            local target_y = player_y + dy

                            if target_x >= 0 and target_y >= 0 and target_x < 1000 and target_y < 1000 then
                                local mob = me:spawn_mob(name, target_x, target_y, { owned = false, notify = false, locale = locale() })
                                if mob then
                                    spawned_count = spawned_count + 1
                                    table.insert(oids, mob:oid())
                                end
                            end
                        end
                    end
                end
            end

            if spawned_count > 0 then
                local map = me:map()
                map:bulk_update(oids)
                me:message(text('SCRIPT_LIB_COMMAND_761DE94F', name, spawned_count, distance))
            else
                me:message(text('SCRIPT_LIB_COMMAND_5F9AD9A5', name))
            end

            return true
        end,
    },

    ['몬스터제거'] = {
        ['privilege'] = ROLE.ADMIN,
        ['usage'] = text('SCRIPT_LIB_COMMAND_E9EC0077'),
        ['command'] = function(me, args)
            local map = me:map()
            if map == nil then
                me:message(text('SCRIPT_LIB_COMMAND_E2CD2ECE'))
                return true
            end

            local objects = map:objects(OBJECT_TYPE.MOB)
            for _, object in ipairs(objects) do
                if object:body() == nil then
                    object:destroy()
                end
            end

            return true
        end,
    },

    ['몬스터범위제거'] = {
        ['privilege'] = ROLE.ADMIN,
        ['usage'] = text('SCRIPT_LIB_COMMAND_6F0E3BCE'),
        ['command'] = function(me, args)
            local distance = tonumber(table.unpack(args))
            if distance == nil or distance < 0 then
                me:message(text('SCRIPT_LIB_COMMAND_241B23B3'))
                return true
            end

            local map = me:map()
            if map == nil then
                me:message(text('SCRIPT_LIB_COMMAND_E2CD2ECE'))
                return true
            end

            local player_x, player_y = me:position()
            local distance_squared = distance * distance
            local removed_count = 0

            local objects = map:objects(OBJECT_TYPE.MOB)
            for _, object in ipairs(objects) do
                if object:body() ~= nil then
                    goto continue
                end

                local mob_x, mob_y = object:position()
                local dx = mob_x - player_x
                local dy = mob_y - player_y
                if dx * dx + dy * dy <= distance_squared then
                    object:destroy()
                    removed_count = removed_count + 1
                end
                ::continue::
            end

            if removed_count > 0 then
                me:message(text('SCRIPT_LIB_COMMAND_1873130F', distance, removed_count))
            end

            return true
        end,
    },

    ['아이템범위제거'] = {
        ['privilege'] = ROLE.ADMIN,
        ['usage'] = text('SCRIPT_LIB_COMMAND_80CF297D'),
        ['command'] = function(me, args)
            local distance = tonumber(table.unpack(args))
            if distance == nil or distance < 0 then
                me:message(text('SCRIPT_LIB_COMMAND_F8CD9FDF'))
                return true
            end

            local map = me:map()
            if map == nil then
                me:message(text('SCRIPT_LIB_COMMAND_E2CD2ECE'))
                return true
            end

            local player_x, player_y = me:position()
            local distance_squared = distance * distance
            local removed_count = 0

            local objects = map:objects(OBJECT_TYPE.ITEM)
            for _, object in ipairs(objects) do
                local item_x, item_y = object:position()
                local dx = item_x - player_x
                local dy = item_y - player_y
                if dx * dx + dy * dy <= distance_squared then
                    object:destroy()
                    removed_count = removed_count + 1
                end
            end

            if removed_count > 0 then
                me:message(text('SCRIPT_LIB_COMMAND_7464464C', distance, removed_count))
            end

            return true
        end,
    },

    ['직업바꾸기'] = {
        ['privilege'] = ROLE.ADMIN,
        ['usage'] = text('SCRIPT_LIB_COMMAND_136DAA66'),
        ['command'] = function(me, args)
            local name = table.unpack(args)
            if not name then
                me:message(text('SCRIPT_LIB_COMMAND_C2E0788A'))
                return true
            end
            local class, promotion = name2class(name)
            if class ~= nil then
                me:class(class)
                me:promotion(promotion)
            else
                me:message(text('SCRIPT_LIB_COMMAND_7AC5F9A5', name))
                return true
            end
            return true
        end,
    },

    ['레벨바꾸기'] = {
        ['privilege'] = ROLE.ADMIN,
        ['usage'] = text('SCRIPT_LIB_COMMAND_B2C7AED6'),
        ['command'] = function(me, args)
            local level = table.unpack(args)
            if not level then
                me:message(text('SCRIPT_LIB_COMMAND_1DED1C0D'))
                return true
            end
            if not me:level(tonumber(level)) then
                me:message(text('SCRIPT_LIB_COMMAND_5ECE2233'))
            end
            return true
        end,
    },

    ['힘바꾸기'] = {
        ['privilege'] = ROLE.ADMIN,
        ['usage'] = text('SCRIPT_LIB_COMMAND_FA023470'),
        ['command'] = function(me, args)
            local value = table.unpack(args)
            if not value then
                me:message(text('SCRIPT_LIB_COMMAND_919C7A69'))
                return true
            end
            if not me:base_str(tonumber(value)) then
                me:message(text('SCRIPT_LIB_COMMAND_B56C0D98'))
            end
            return true
        end,
    },

    ['민첩바꾸기'] = {
        ['privilege'] = ROLE.ADMIN,
        ['usage'] = text('SCRIPT_LIB_COMMAND_D205CA3F'),
        ['command'] = function(me, args)
            local value = table.unpack(args)
            if not value then
                me:message(text('SCRIPT_LIB_COMMAND_ED1F7158'))
                return true
            end
            if not me:base_dex(tonumber(value)) then
                me:message(text('SCRIPT_LIB_COMMAND_4F5FD243'))
            end
            return true
        end,
    },

    ['지력바꾸기'] = {
        ['privilege'] = ROLE.ADMIN,
        ['usage'] = text('SCRIPT_LIB_COMMAND_0D7B5679'),
        ['command'] = function(me, args)
            local value = table.unpack(args)
            if not value then
                me:message(text('SCRIPT_LIB_COMMAND_CC0C594F'))
                return true
            end
            if not me:base_int(tonumber(value)) then
                me:message(text('SCRIPT_LIB_COMMAND_3EF6DC77'))
            end
            return true
        end,
    },

    ['스탯바꾸기'] = {
        ['privilege'] = ROLE.ADMIN,
        ['usage'] = text('SCRIPT_LIB_COMMAND_B17CB02F'),
        ['command'] = function(me, args)
            local str, dex, int = table.unpack(args)
            if not str or not dex or not int then
                me:message(text('SCRIPT_LIB_COMMAND_90274CCE'))
                return true
            end
            if not me:base_str(tonumber(str)) or not me:base_dex(tonumber(dex)) or not me:base_int(tonumber(int)) then
                me:message(text('SCRIPT_LIB_COMMAND_A1E61DCB'))
            end
            return true
        end,
    },

    ['체력바꾸기'] = {
        ['privilege'] = ROLE.ADMIN,
        ['usage'] = text('SCRIPT_LIB_COMMAND_5ACDE59A'),
        ['command'] = function(me, args)
            local value = table.unpack(args)
            if not value then
                me:message(text('SCRIPT_LIB_COMMAND_C0275723'))
                return true
            end
            value = tonumber(value)
            if not value or value < 0 then
                me:message(text('SCRIPT_LIB_COMMAND_DD064D59'))
                return true
            end
            me:base_hp(value)
            me:hp(me:maxhp())
            me:revive()
            return true
        end,
    },

    ['마력바꾸기'] = {
        ['privilege'] = ROLE.ADMIN,
        ['usage'] = text('SCRIPT_LIB_COMMAND_3AC0FDB8'),
        ['command'] = function(me, args)
            local value = table.unpack(args)
            if not value then
                me:message(text('SCRIPT_LIB_COMMAND_F7E594A6'))
                return true
            end
            value = tonumber(value)
            if not value or value < 0 then
                me:message(text('SCRIPT_LIB_COMMAND_6BB7029B'))
                return true
            end
            me:base_mp(value)
            me:mp(me:maxmp())
            return true
        end,
    },

    ['현재체력'] = {
        ['privilege'] = ROLE.ADMIN,
        ['usage'] = text('SCRIPT_LIB_COMMAND_FC191BFE'),
        ['command'] = function(me, args)
            local value = table.unpack(args)
            if not value then
                me:message(text('SCRIPT_LIB_COMMAND_6982A949'))
                return true
            end
            value = tonumber(value)
            if not value or value < 0 then
                me:message(text('SCRIPT_LIB_COMMAND_DD064D59'))
                return true
            end
            me:hp(value)
            return true
        end,
    },

    ['죽이기'] = {
        ['privilege'] = ROLE.ADMIN,
        ['usage'] = text('SCRIPT_LIB_COMMAND_2F0D2BCB'),
        ['command'] = function(me, args)
            local name = table.unpack(args)
            if not name then
                me:message(text('SCRIPT_LIB_COMMAND_10DBF68A'))
                return true
            end
            local you = name2ch(name)
            if you == nil then
                me:message(text('SCRIPT_LIB_COMMAND_EC198EE7', name))
                return true
            end
            you:damage(you:hp())
            return true
        end,
    },

    ['현재마력'] = {
        ['privilege'] = ROLE.ADMIN,
        ['usage'] = text('SCRIPT_LIB_COMMAND_3313EF34'),
        ['command'] = function(me, args)
            local value = table.unpack(args)
            if not value then
                me:message(text('SCRIPT_LIB_COMMAND_69B59A0C'))
                return true
            end
            value = tonumber(value)
            if not value or value < 0 then
                me:message(text('SCRIPT_LIB_COMMAND_6BB7029B'))
                return true
            end
            me:mp(value)
            return true
        end,
    },

    ['자연회복'] = {
        ['privilege'] = ROLE.ADMIN,
        ['usage'] = text('SCRIPT_LIB_COMMAND_C87373FE'),
        ['command'] = function(me, args)
            local value = table.unpack(args)
            if value == nil then
                if me:natural_recovery() then
                    me:message(text('SCRIPT_LIB_COMMAND_81DAB0F3'))
                else
                    me:message(text('SCRIPT_LIB_COMMAND_DC14C71E'))
                end
            elseif value == '켜기' then
                me:natural_recovery(true)
                me:message(text('SCRIPT_LIB_COMMAND_EEC6A816'))
            elseif value == '끄기' then
                me:natural_recovery(false)
                me:message(text('SCRIPT_LIB_COMMAND_55FDB74F'))
            else
                me:message(text('SCRIPT_LIB_COMMAND_D4CA8EB6'))
            end
            return true
        end,
    },

    ['아이템생성'] = {
        ['privilege'] = ROLE.ADMIN,
        ['usage'] = text('SCRIPT_LIB_COMMAND_47E88FF9'),
        ['command'] = function(me, args)
            local name = args[1]
            if not name then
                me:message(text('SCRIPT_LIB_COMMAND_EA5092CF'))
                return true
            end

            local count = 1
            if args[2] ~= nil then
                count = tonumber(args[2])
                if count == nil then
                    me:message(text('SCRIPT_LIB_COMMAND_B70E067D'))
                    return true
                end
            end

            local expire_sec = nil
            if args[3] ~= nil then
                expire_sec = tonumber(args[3])
                if expire_sec == nil or expire_sec < 1 then
                    me:message(text('SCRIPT_LIB_COMMAND_C9AFCD2F'))
                    return true
                end
            end

            if me:mkitem(name, count, { expire = expire_sec, locale = locale() }) == nil then
                me:message(text('SCRIPT_LIB_COMMAND_26D60F89'))
            end
            return true
        end,
    },

    ['월드맵'] = {
        ['privilege'] = ROLE.ADMIN,
        ['usage'] = text('SCRIPT_LIB_COMMAND_97340126'),
        ['command'] = function(me, args)
            local name = table.unpack(args)
            if not name then
                me:message(text('SCRIPT_LIB_COMMAND_6647BE78'))
                return true
            end
            me:world_map(name, { locale = locale() })
            return true
        end,
    },

    ['스크립트'] = {
        ['privilege'] = ROLE.ADMIN,
        ['usage'] = text('SCRIPT_LIB_COMMAND_DBF04C62'),
        ['command'] = function(me, args)
            local script_file = args[1] or 'scripts/script.lua'
            local func_name = args[2] or 'func'
            if not script_file:match('%.lua$') then
                script_file = script_file .. '.lua'
            end
            me:script(script_file, func_name, table.unpack(args, 3))
            return true
        end,
    },

    ['천상미궁셔플'] = {
        ['privilege'] = ROLE.ADMIN,
        ['usage'] = text('SCRIPT_LIB_COMMAND_EBC9B064'),
        ['command'] = function(me, args)
            local value = args[1]
            if value ~= nil then
                value = tonumber(value)
            end
            sky_maze.shuffle(sky_maze.NORMAL, value)
            sky_maze.shuffle(sky_maze.PK, value ~= nil and value + 1 or nil)
            local msg = text('SCRIPT_LIB_COMMAND_D26DEA3A')
            if value ~= nil then
                msg = msg .. " (seed=" .. tostring(value) .. ")"
            end
            me:message(msg, MESSAGE_TYPE.NOTIFY)
            return true
        end,
    },

    ['천상미궁루트'] = {
        ['privilege'] = ROLE.ADMIN,
        ['usage'] = text('SCRIPT_LIB_COMMAND_AC45DCEB', text('MAP_NAME_2700')),
        ['command'] = function(me, args)
            sky_maze.print_route(me, sky_maze.NORMAL)
            return true
        end,
    },

    ['머리바꾸기'] = {
        ['privilege'] = ROLE.ADMIN,
        ['usage'] = text('SCRIPT_LIB_COMMAND_EF1C67A0'),
        ['command'] = function(me, args)
            local value = table.unpack(args)
            if not value then
                me:message(text('SCRIPT_LIB_COMMAND_801CB726'))
                return true
            end
            if not me:hair(tonumber(value)) then
                me:message(text('SCRIPT_LIB_COMMAND_C418F24F'))
            end
            return true
        end,
    },

    ['얼굴바꾸기'] = {
        ['privilege'] = ROLE.ADMIN,
        ['usage'] = text('SCRIPT_LIB_COMMAND_CC0A7224'),
        ['command'] = function(me, args)
            local value = table.unpack(args)
            if not value then
                me:message(text('SCRIPT_LIB_COMMAND_3F195CBF'))
                return true
            end
            if not me:face(tonumber(value)) then
                me:message(text('SCRIPT_LIB_COMMAND_C0003CAA'))
            end
            return true
        end,
    },

    ['탈것바꾸기'] = {
        ['privilege'] = ROLE.ADMIN,
        ['usage'] = text('SCRIPT_LIB_COMMAND_2F3BC286'),
        ['command'] = function(me, args)
            if me:client_version() ~= 651 or me:ui_mode() ~= 1 then
                me:message(text('SCRIPT_LIB_COMMAND_BF7F69D5'))
                me:chat('client version: ' .. me:client_version())
                me:chat('ui mode: ' .. me:ui_mode())
                return true
            end
            local value = table.unpack(args)
            if not value then
                me:message(text('SCRIPT_LIB_COMMAND_E6925192'))
                return true
            end
            value = tonumber(value)
            if not value or value < 0 or value > 65535 then
                me:message(text('SCRIPT_LIB_COMMAND_C0E03735'))
                return true
            end
            me:state(STATE.RIDING)
            me:ridable_id(value)
            return true
        end,
    },

    ['머리염색'] = {
        ['privilege'] = ROLE.ADMIN,
        ['usage'] = text('SCRIPT_LIB_COMMAND_415CCFA3'),
        ['command'] = function(me, args)
            local value = table.unpack(args)
            if not value then
                me:message(text('SCRIPT_LIB_COMMAND_5DDF1805'))
                return true
            end
            if not me:color(tonumber(value)) then
                me:message(text('SCRIPT_LIB_COMMAND_C3620A2C'))
            end
            return true
        end,
    },

    ['갑옷염색'] = {
        ['privilege'] = ROLE.ADMIN,
        ['usage'] = text('SCRIPT_LIB_COMMAND_DAFAD990'),
        ['command'] = function(me, args)
            local value = table.unpack(args)
            if not value then
                me:message(text('SCRIPT_LIB_COMMAND_94E6C8AA'))
                return true
            end
            value = tonumber(value)
            if value == nil or not me:armor_color(value) then
                me:message(text('SCRIPT_LIB_COMMAND_C3620A2C'))
            end
            return true
        end,
    },

    ['무기염색'] = {
        ['privilege'] = ROLE.ADMIN,
        ['usage'] = text('SCRIPT_LIB_COMMAND_E2ACEBF2'),
        ['command'] = function(me, args)
            local value = table.unpack(args)
            if not value then
                me:message(text('SCRIPT_LIB_COMMAND_99444C0E'))
                return true
            end
            value = tonumber(value)
            if value == nil or not me:weapon_color(value) then
                me:message(text('SCRIPT_LIB_COMMAND_C3620A2C'))
            end
            return true
        end,
    },

    ['방패염색'] = {
        ['privilege'] = ROLE.ADMIN,
        ['usage'] = text('SCRIPT_LIB_COMMAND_20F5D8E4'),
        ['command'] = function(me, args)
            local value = table.unpack(args)
            if not value then
                me:message(text('SCRIPT_LIB_COMMAND_81030224'))
                return true
            end
            value = tonumber(value)
            if value == nil or not me:shield_color(value) then
                me:message(text('SCRIPT_LIB_COMMAND_C3620A2C'))
            end
            return true
        end,
    },

    ['맵타일'] = {
        ['privilege'] = ROLE.ADMIN,
        ['usage'] = text('SCRIPT_LIB_COMMAND_8A971E44'),
        ['command'] = function(me, args)
            local map = me:map()
            if map == nil then
                me:message(text('SCRIPT_LIB_COMMAND_E2CD2ECE'))
                return true
            end

            local x, y = me:position()
            if #args == 0 then
                local id, obj, blocked = map:tile(x, y)
                if id == nil then
                    me:message(text('SCRIPT_LIB_COMMAND_0612C39E'))
                    return true
                end

                if blocked then
                    blocked = 'true'
                else
                    blocked = 'false'
                end
                me:message(text('SCRIPT_LIB_COMMAND_C86EA6B1', id, obj, blocked), MESSAGE_TYPE.POPUP)
            else
                local value = table.unpack(args)
                if not value then
                    me:message(text('SCRIPT_LIB_COMMAND_F3C72A71'))
                    return true
                end
                value = tonumber(value)
                if not value or value < 0 then
                    me:message(text('SCRIPT_LIB_COMMAND_E21C0F24'))
                    return true
                end
                map:tile(x, y, value)
            end
            return true
        end,
    },

    ['서버저장'] = {
        ['privilege'] = ROLE.ADMIN,
        ['usage'] = text('SCRIPT_LIB_COMMAND_B1E56BEF'),
        ['command'] = function(me, args)
            save()
            return true
        end,
    },

    ['랜덤이동'] = {
        ['privilege'] = ROLE.ADMIN,
        ['usage'] = text('SCRIPT_LIB_COMMAND_A54F62A9'),
        ['command'] = function(me, args)
            local maps = maps()
            if not maps or #maps == 0 then
                me:message(text('SCRIPT_LIB_COMMAND_0A607EB9'))
                return true
            end
            local map = maps[math.random(1, #maps)]
            local x = math.random(0, map:width())
            local y = math.random(0, map:height())
            me:map(map, x, y)
            return true
        end,
    },

    ['엔피씨생성'] = {
        ['privilege'] = ROLE.ADMIN,
        ['usage'] = text('SCRIPT_LIB_COMMAND_D18A1B6D'),
        ['command'] = function(me, args)
            local name, map_name, x, y = table.unpack(args)
            if not name then
                me:message(text('SCRIPT_LIB_COMMAND_393A7647'))
                return true
            end

            local map = nil
            if map_name == nil then
                map = me:map()
            else
                map = name2map(map_name, { locale = locale() })
                if not map then
                    me:message(text('SCRIPT_LIB_COMMAND_418BA517', map_name))
                    return true
                end
            end

            if x == nil or y == nil then
                x, y = me:position()
            else
                x = tonumber(x)
                y = tonumber(y)
                if not x or not y then
                    me:message(text('SCRIPT_LIB_COMMAND_06B01F05'))
                    return true
                end
            end

            local direction = me:direction()
            mknpc(name, map, x, y, { direction = direction, locale = locale() })
            return true
        end,
    },

    ['엔피씨제거'] = {
        ['privilege'] = ROLE.ADMIN,
        ['usage'] = text('SCRIPT_LIB_COMMAND_02028D1C'),
        ['command'] = function(me, args)
            local front = me:front(OBJECT_TYPE.NPC)
            if front == nil then
                return true
            end

            front:destroy()
            return true
        end,
    },

    ['내구도'] = {
        ['privilege'] = ROLE.ADMIN,
        ['usage'] = text('SCRIPT_LIB_COMMAND_2DEC5432'),
        ['command'] = function(me, args)
            local percent = table.unpack(args)
            if not percent then
                me:message(text('SCRIPT_LIB_COMMAND_8798A726'))
                return true
            end
            percent = tonumber(percent)
            if not percent or percent < 0 or percent > 100 then
                me:message(text('SCRIPT_LIB_COMMAND_57133B9C'))
                return true
            end
            percent = math.max(0, math.min(100, percent))
            for parts, equipment in pairs(me:equipments()) do
                local model = equipment:model()
                equipment:durability(math.floor(model:durability() * percent / 100))
            end

            for _, item in pairs(me:items()) do
                local model = item:model()
                if model:attr(ITEM_ATTRIBUTE.EQUIPMENT) then
                    item:durability(math.floor(model:durability() * percent / 100))
                end
            end
            return true
        end,
    },

    ['sleep'] = {
        ['privilege'] = ROLE.ADMIN,
        ['usage'] = text('SCRIPT_LIB_COMMAND_C2A6054C'),
        ['command'] = function(me, args)
            local time = table.unpack(args)
            if not time then
                me:message(text('SCRIPT_LIB_COMMAND_BD8C6C06'))
                return true
            end
            time = tonumber(time)
            if not time or time < 0 then
                me:message(text('SCRIPT_LIB_COMMAND_1F886985'))
                return true
            end
            sleep(time)
            me:message('done')
            return true
        end,
    },

    ['광고'] = {
        ['privilege'] = ROLE.ADMIN,
        ['usage'] = text('SCRIPT_LIB_COMMAND_E94BF562'),
        ['command'] = function(me, args)
            local width, height, url, time = table.unpack(args)
            if not width or not height or not url then
                me:message(text('SCRIPT_LIB_COMMAND_E6D938AA'))
                return true
            end

            width = tonumber(width)
            height = tonumber(height)
            if not width or not height or width <= 0 or height <= 0 then
                me:message(text('SCRIPT_LIB_COMMAND_2A005BDF'))
                return true
            end

            if time then
                time = tonumber(time)
                if not time or time <= 0 then
                    me:message(text('SCRIPT_LIB_COMMAND_133DFFC6'))
                    return true
                end
            end

            me:ad(width, height, url, time)
            return true
        end,
    },

    ['웹'] = {
        ['privilege'] = ROLE.ADMIN,
        ['usage'] = text('SCRIPT_LIB_COMMAND_1C81FB9A'),
        ['command'] = function(me, args)
            local type, url, message = table.unpack(args)
            if not type or not url then
                me:message(text('SCRIPT_LIB_COMMAND_150B9D11'))
                return true
            end

            type = tonumber(type)
            if not type or type < 0 then
                me:message(text('SCRIPT_LIB_COMMAND_DC150E37'))
                return true
            end

            me:web(type, url)
            return true
        end,
    },

    ['도감'] = {
        ['privilege'] = ROLE.ADMIN,
        ['usage'] = text('SCRIPT_LIB_COMMAND_8E509419'),
        ['command'] = function(me, args)
            local group_id = tonumber(args[1])
            local slot = tonumber(args[2])
            if group_id == nil or slot == nil then
                me:message(text('SCRIPT_LIB_COMMAND_4417F0DE'))
                return true
            end
            local onoff = true
            if args[3] ~= nil then
                local n = tonumber(args[3])
                if n ~= nil then
                    onoff = n ~= 0
                else
                    onoff = args[3] ~= 'false'
                end
            end
            me:collection(group_id, slot, onoff)
            return true
        end,
    },

    ['도감채우기'] = {
        ['privilege'] = ROLE.ADMIN,
        ['usage'] = text('SCRIPT_LIB_COMMAND_E467EE3D'),
        ['command'] = function(me, args)
            local added = me:collection_unlock_all()
            me:message(text('SCRIPT_LIB_COMMAND_50A2D98D', added or 0))
            return true
        end,
    },

    ['unknown_4f'] = {
        ['privilege'] = ROLE.ADMIN,
        ['usage'] = text('SCRIPT_LIB_COMMAND_2C264EC8'),
        ['command'] = function(me, args)
            me:unknown_4f()
            return true
        end,
    },

    ['notice'] = {
        ['privilege'] = ROLE.ADMIN,
        ['usage'] = text('SCRIPT_LIB_COMMAND_0B508686'),
        ['command'] = function(me, args)
            local flag = 1
            local from = 1
            if tonumber(args[1]) then
                flag = tonumber(args[1])
                from = 2
            end

            local text = table.concat(args, ' ', from, #args)
            if text == '' then
                text = 'test'
            end

            me:notice(flag, text)
            return true
        end,
    },

    ['group_portrait'] = {
        ['privilege'] = ROLE.ADMIN,
        ['usage'] = text('SCRIPT_LIB_COMMAND_4D93789C'),
        ['command'] = function(me, args)
            local subtype, count = table.unpack(args)
            me:group_portrait(tonumber(subtype) or 2, tonumber(count) or 0)
            return true
        end,
    },

    ['web_map_markers'] = {
        ['privilege'] = ROLE.ADMIN,
        ['usage'] = text('SCRIPT_LIB_COMMAND_8B0E4331'),
        ['command'] = function(me, args)
            local values = {}
            local i = 1
            while i <= #args do
                values[#values + 1] = tonumber(args[i]) or 0
                values[#values + 1] = tonumber(args[i + 1]) or 0
                values[#values + 1] = args[i + 2] or ''
                i = i + 3
            end
            me:web_map_markers(table.unpack(values))
            return true
        end,
    },

    ['web_map'] = {
        ['privilege'] = ROLE.ADMIN,
        ['usage'] = text('SCRIPT_LIB_COMMAND_88D5438D'),
        ['command'] = function(me, args)
            me:web_map()
            return true
        end,
    },

    ['browser'] = {
        ['privilege'] = ROLE.ADMIN,
        ['usage'] = text('SCRIPT_LIB_COMMAND_D4F48D16'),
        ['command'] = function(me, args)
            me:browser()
            return true
        end,
    },

    ['move_confirm_noscroll'] = {
        ['privilege'] = ROLE.ADMIN,
        ['usage'] = text('SCRIPT_LIB_COMMAND_1F4F5062'),
        ['command'] = function(me, args)
            local dir, x, y, vx, vy, slot = table.unpack(args)
            if dir or x or y or vx or vy or slot then
                me:move_confirm_noscroll(tonumber(dir) or 0, tonumber(x) or 0, tonumber(y) or 0,
                    tonumber(vx) or 0, tonumber(vy) or 0, tonumber(slot) or 0)
            else
                me:move_confirm_noscroll()
            end
            return true
        end,
    },

    ['UI화면'] = {
        ['privilege'] = ROLE.ADMIN,
        ['usage'] = text('SCRIPT_LIB_COMMAND_DB2230B2'),
        ['command'] = function(me, args)
            local screen = tonumber(table.unpack(args)) or 0
            me:ui(screen)
            return true
        end,
    },

    ['아이템던지기확인'] = {
        ['privilege'] = ROLE.ADMIN,
        ['usage'] = text('SCRIPT_LIB_COMMAND_97B39EB7'),
        ['command'] = function(me, args)
            local slot = tonumber(table.unpack(args)) or 0
            me:item_throw_confirm(slot)
            return true
        end,
    },

    ['친구목록동기화'] = {
        ['privilege'] = ROLE.ADMIN,
        ['usage'] = '[0|1] - send friends_sync (0x6A): 0=disable sync, non-zero=enable sync',
        ['command'] = function(me, args)
            local enabled = tonumber(table.unpack(args)) or 0
            me:friends_sync(enabled)
            return true
        end,
    },

    ['c2s_relay'] = {
        ['privilege'] = ROLE.ADMIN,
        ['usage'] = text('SCRIPT_LIB_COMMAND_5F0EDA2C'),
        ['command'] = function(me, args)
            if args and #args > 0 then
                me:c2s_relay(table.concat(args, ' '))
            else
                me:c2s_relay()
            end
            return true
        end,
    },

    ['user_info'] = {
        ['privilege'] = ROLE.ADMIN,
        ['usage'] = text('SCRIPT_LIB_COMMAND_2C7162A6'),
        ['command'] = function(me, args)
            local type_val = tonumber(args and args[1]) or 0
            if args and #args > 1 then
                local s = {}
                for i = 1, 8 do
                    s[i] = (args[i + 1] and tostring(args[i + 1]) ~= '') and tostring(args[i + 1]) or nil
                end
                me:user_info(type_val, s[1], s[2], s[3], s[4], s[5], s[6], s[7], s[8])
            else
                me:user_info(type_val)
            end
            return true
        end,
    },

    ['popup_message'] = {
        ['privilege'] = ROLE.ADMIN,
        ['usage'] = text('SCRIPT_LIB_COMMAND_9FFD4877'),
        ['command'] = function(me, args)
            local text = args and args[1]
            local p0, p1, p2, p3 = tonumber(args and args[2]), tonumber(args and args[3]), tonumber(args and args[4]),
                tonumber(args and args[5])
            if text then
                me:popup_message(text, p0, p1, p2, p3)
            else
                me:popup_message()
            end
            return true
        end,
    },

    ['popup_input'] = {
        ['privilege'] = ROLE.ADMIN,
        ['usage'] = text('SCRIPT_LIB_COMMAND_C7BDB760'),
        ['command'] = function(me, args)
            local text = args and args[1]
            local p0, p1, p2, p3 = tonumber(args and args[2]), tonumber(args and args[3]), tonumber(args and args[4]),
                tonumber(args and args[5])
            local result
            if text then
                result = me:popup_input(text, p0, p1, p2, p3)
            else
                result = me:popup_input()
            end
            me:chat(string.format('popup_input result: %s', tostring(result)))
            return true
        end,
    },

    ['세시화면'] = {
        ['privilege'] = ROLE.ADMIN,
        ['usage'] = '[screen] [direction] [x] [y] - holyday_screen packet (cmd 0x5A, test)',
        ['command'] = function(me, args)
            local screen = tonumber(args[1]) or 0
            local direction = tonumber(args[2]) or 0
            local x = tonumber(args[3]) or 0
            local y = tonumber(args[4]) or 0
            me:holyday_screen(screen, direction, { x, y })
            return true
        end,
    },

    ['메일쓰기'] = {
        ['privilege'] = ROLE.ADMIN,
        ['usage'] = text('SCRIPT_LIB_COMMAND_C3881A2A'),
        ['command'] = function(me, args)
            local to, title, contents = table.unpack(args)
            if not to or not title or not contents then
                me:message(text('SCRIPT_LIB_COMMAND_0AB86587'))
                return true
            end
            me:send_mail(to, title, contents)
            return true
        end,
    },

    ['시스템메일'] = {
        ['privilege'] = ROLE.ADMIN,
        ['usage'] = text('SCRIPT_LIB_COMMAND_EB302DB4'),
        ['command'] = function(me, args)
            local title, contents = args[1], args[2]
            if not title or not contents then
                me:message(text('SCRIPT_LIB_COMMAND_B3F5062A'))
                return true
            end

            local expire_date = nil
            if #args > 2 then
                expire_date = table.concat(args, " ", 3)
            end

            local success = me:send_system_mail(title, contents, expire_date)
            if success == true then
                me:message(text('SCRIPT_LIB_COMMAND_6EEF30A3'), MESSAGE_TYPE.BROWN)
            elseif success == nil then
                me:message(text('SCRIPT_LIB_COMMAND_2A234C28'), MESSAGE_TYPE.BROWN)
            else
                me:message(text('SCRIPT_LIB_COMMAND_B16B9D81'), MESSAGE_TYPE.BROWN)
            end
            return true
        end,
    },

    ['밴'] = {
        ['privilege'] = ROLE.ADMIN,
        ['usage'] = text('SCRIPT_LIB_COMMAND_F2392444'),
        ['command'] = function(me, args)
            local name, reason, days = table.unpack(args)
            if not name or not reason then
                me:message(text('SCRIPT_LIB_COMMAND_08EDE93C'))
                return true
            end

            if days then
                days = tonumber(days)
                if days ~= nil then
                    days = math.tointeger(days)
                end
                if days == nil or days < 0 or days > 3650 then
                    me:message(text('SCRIPT_LIB_COMMAND_769A243F'))
                    return true
                end
            end

            local success, error_msg = ban(me, name, reason, days)
            if success then
                if days and days > 0 then
                    me:message(text('SCRIPT_LIB_COMMAND_76D97AF9', name, days, reason), MESSAGE_TYPE.BROWN)
                else
                    me:message(text('SCRIPT_LIB_COMMAND_3A7F72E7', name, reason), MESSAGE_TYPE.BROWN)
                end
            else
                me:message(text('SCRIPT_LIB_COMMAND_F5DCBD44', error_msg or text('SCRIPT_LIB_COMMAND_5E9F6B80')), MESSAGE_TYPE.BROWN)
            end
            return true
        end,
    },

    ['밴해제'] = {
        ['privilege'] = ROLE.ADMIN,
        ['usage'] = text('SCRIPT_LIB_COMMAND_00390C15'),
        ['command'] = function(me, args)
            local name = table.unpack(args)
            if not name then
                me:message(text('SCRIPT_LIB_COMMAND_8718541F'))
                return true
            end

            local success, error_msg = unban(me, name)
            if success then
                me:message(text('SCRIPT_LIB_COMMAND_C2532C2F', name), MESSAGE_TYPE.BROWN)
            else
                me:message(text('SCRIPT_LIB_COMMAND_B8B8910F', error_msg or text('SCRIPT_LIB_COMMAND_5E9F6B80')), MESSAGE_TYPE.BROWN)
            end
            return true
        end,
    },

    ['쿨타임초기화'] = {
        ['privilege'] = ROLE.ADMIN,
        ['usage'] = text('SCRIPT_LIB_COMMAND_6E23C3A2'),
        ['command'] = function(me, args)
            for slot, spell in pairs(me:spells()) do
                spell:delay(0)
            end
            return true
        end,
    },

    ['금전'] = {
        ['privilege'] = ROLE.ADMIN,
        ['usage'] = text('SCRIPT_LIB_COMMAND_60A5966D'),
        ['command'] = function(me, args)
            local money = table.unpack(args)
            if not money then
                me:message(text('SCRIPT_LIB_COMMAND_92A522CB'))
                return true
            end
            if not me:money(tonumber(money)) then
                me:message(text('SCRIPT_LIB_COMMAND_3AB88663'))
            end
            return true
        end,
    },

    ['성전환'] = {
        ['privilege'] = ROLE.ADMIN,
        ['usage'] = text('SCRIPT_LIB_COMMAND_14217155'),
        ['command'] = function(me, args)
            if me:gender() == GENDER.MALE then
                me:gender(GENDER.FEMALE)
            else
                me:gender(GENDER.MALE)
            end
            return true
        end,
    },

    ['성별바꾸기'] = {
        ['privilege'] = ROLE.ADMIN,
        ['usage'] = text('SCRIPT_LIB_COMMAND_64FC6E08'),
        ['command'] = function(me, args)
            local gender = table.unpack(args)
            if not gender then
                me:message(text('SCRIPT_LIB_COMMAND_595D8EC1'))
                return true
            end

            gender = tonumber(gender)
            if not gender or gender < 0 or gender > 1 then
                me:message(text('SCRIPT_LIB_COMMAND_DDD5D55A'))
                return true
            end
            me:gender(gender)
            return true
        end,
    },

    ['업적'] = {
        ['privilege'] = ROLE.ADMIN,
        ['usage'] = text('SCRIPT_LIB_COMMAND_A3FB0949'),
        ['command'] = function(me, args)
            local id, text, icon, color = table.unpack(args)
            if not id or not text or not icon or not color then
                me:message(text('SCRIPT_LIB_COMMAND_B648D266'))
                return true
            end

            id = math.tointeger(tonumber(id))
            if id == nil or id < 0 or id > 0xFFFFFFFF then
                me:message(text('SCRIPT_LIB_COMMAND_FA0A1CEA'))
                return true
            end

            icon = tonumber(icon)
            if icon == nil or icon < 0 or icon > 255 then
                me:message(text('SCRIPT_LIB_COMMAND_00072A49'))
                return true
            end

            color = tonumber(color)
            if color == nil or color < 0 or color > 255 then
                me:message(text('SCRIPT_LIB_COMMAND_C3620A2C'))
                return true
            end

            if me:push_achievement(id, text, icon, color) == nil then
                me:message(text('SCRIPT_LIB_COMMAND_0207C5AB'))
            end
            return true
        end,
    },

    ['업적초기화'] = {
        ['privilege'] = ROLE.ADMIN,
        ['usage'] = text('SCRIPT_LIB_COMMAND_78C29A24'),
        ['command'] = function(me, args)
            local achievements = me:achievements()
            for _, achievement in pairs(achievements) do
                me:erase_achievement(achievement:id())
            end
            return true
        end,
    },

    ['버프해제'] = {
        ['privilege'] = ROLE.ADMIN,
        ['usage'] = text('SCRIPT_LIB_COMMAND_1E5FBB0B'),
        ['command'] = function(me, args)
            for _, buff in pairs(me:buffs()) do
                me:unbuff(buff)
            end
            return true
        end,
    },

    ['아이템삭제'] = {
        ['privilege'] = ROLE.ADMIN,
        ['usage'] = text('SCRIPT_LIB_COMMAND_55C1D1E4'),
        ['command'] = function(me, args)
            local map = me:map()
            if map == nil then
                me:message(text('SCRIPT_LIB_COMMAND_E2CD2ECE'))
                return true
            end

            for _, item in pairs(map:objects(OBJECT_TYPE.ITEM)) do
                item:destroy()
            end
            return true
        end,
    },

    ['아이템초기화'] = {
        ['privilege'] = ROLE.ADMIN,
        ['usage'] = text('SCRIPT_LIB_COMMAND_55EFC97D'),
        ['command'] = function(me, args)
            for slot, item in pairs(me:items()) do
                me:rmitem(slot, item:count())
            end
            return true
        end,
    },

    ['리스폰'] = {
        ['privilege'] = ROLE.ADMIN,
        ['usage'] = text('SCRIPT_LIB_COMMAND_54478C16'),
        ['command'] = function(me, args)
            local global = table.unpack(args)
            if global == nil then
                global = 0
            else
                global = tonumber(global)
                if not global or global < 0 or global > 1 then
                    me:message(text('SCRIPT_LIB_COMMAND_403AB568'))
                    return true
                end
            end
            me:rezen_force(global == 1)
            return true
        end,
    },

    ['퀘스트완료'] = {
        ['privilege'] = ROLE.ADMIN,
        ['usage'] = text('SCRIPT_LIB_COMMAND_C6A9C3E8'),
        ['command'] = function(me, args)
            local id = table.unpack(args)
            if not id then
                me:message(text('SCRIPT_LIB_COMMAND_7CCF701E'))
                return true
            end

            local quest = me:quest(tonumber(id))
            if not quest then
                me:message(text('SCRIPT_LIB_COMMAND_16405DBB'))
                return true
            end
            if not quest:complete() then
                me:message(text('SCRIPT_LIB_COMMAND_19E19423'))
                return true
            end
            return true
        end,
    },

    ['퀘스트설정'] = {
        ['privilege'] = ROLE.ADMIN,
        ['usage'] = text('SCRIPT_LIB_COMMAND_1C99B0FF'),
        ['command'] = function(me, args)
            local id, step, progress, param = table.unpack(args)
            if not id then
                me:message(text('SCRIPT_LIB_COMMAND_502CB9BC'))
                return true
            end

            id = tonumber(id)
            param = tostring(param or '')
            local quest = me:quest(id)
            local started = false
            if not quest then
                quest = me:start_quest(id)
                if not quest then
                    me:message(text('SCRIPT_LIB_COMMAND_DA988D5F'))
                    return true
                end
                started = true
            end
            if not quest:step(tonumber(step)) then
                if started then
                    me:remove_quest(id)
                end
                me:message(text('SCRIPT_LIB_COMMAND_33AA3CEF'))
                return true
            end
            if not quest:progress(tonumber(progress)) then
                if started then
                    me:remove_quest(id)
                end
                me:message(text('SCRIPT_LIB_COMMAND_722C5999'))
                return true
            end
            if not quest:param(param) then
                me:message(text('SCRIPT_LIB_COMMAND_6409E225'))
            end
            return true
        end,
    },

    ['퀘스트제거'] = {
        ['privilege'] = ROLE.ADMIN,
        ['usage'] = text('SCRIPT_LIB_COMMAND_7DD29022'),
        ['command'] = function(me, args)
            local id = table.unpack(args)
            if not id then
                me:message(text('SCRIPT_LIB_COMMAND_FB6E3958'))
                return true
            end

            if not me:remove_quest(tonumber(id)) then
                me:message(text('SCRIPT_LIB_COMMAND_16405DBB'))
            end
            return true
        end,
    },

    ['퀘스트진행'] = {
        ['privilege'] = ROLE.ADMIN,
        ['usage'] = text('SCRIPT_LIB_COMMAND_F285CADD'),
        ['command'] = function(me, args)
            local id = args[1]
            local value = args[2]
            if not id or not value then
                me:message(text('SCRIPT_LIB_COMMAND_FA245532'))
                return true
            end
            local quest = me:quest(tonumber(id))
            if not quest then
                me:message(text('SCRIPT_LIB_COMMAND_2F46E09F'))
                return true
            end
            value = tonumber(value)
            if not quest:progress(value) then
                me:message(text('SCRIPT_LIB_COMMAND_722C5999'))
                return true
            end
            me:message(text('SCRIPT_LIB_COMMAND_66BFEF5F', id, value))
            return true
        end,
    },

    ['신수바꾸기'] = {
        ['privilege'] = ROLE.ADMIN,
        ['usage'] = text('SCRIPT_LIB_COMMAND_D9C1B62F'),
        ['command'] = function(me, args)
            local divine_beast_name = table.unpack(args)
            if not divine_beast_name then
                me:message(text('SCRIPT_LIB_COMMAND_9C7260E4'))
                return true
            end

            local divine_beast_value = nil
            if divine_beast_name == '청룡' then
                divine_beast_value = DIVINE_BEAST.AZURE_DRAGON
            elseif divine_beast_name == '주작' then
                divine_beast_value = DIVINE_BEAST.VERMILION_BIRD
            elseif divine_beast_name == '백호' then
                divine_beast_value = DIVINE_BEAST.WHITE_TIGER
            elseif divine_beast_name == '현무' then
                divine_beast_value = DIVINE_BEAST.BLACK_TORTOISE
            else
                me:message(text('SCRIPT_LIB_COMMAND_928267A8'))
                return true
            end

            local success = me:divine_beast(divine_beast_value)
            if success then
                me:message(text('SCRIPT_LIB_COMMAND_FB9A29F5', divine_beast_name),
                    MESSAGE_TYPE.BROWN)
            else
                me:message(text('SCRIPT_LIB_COMMAND_5194A23D'), MESSAGE_TYPE.BROWN)
            end
            return true
        end,
    },

    ['국적바꾸기'] = {
        ['privilege'] = ROLE.ADMIN,
        ['usage'] = text('SCRIPT_LIB_COMMAND_6682D7D2'),
        ['command'] = function(me, args)
            local nation_name = table.unpack(args)
            if not nation_name then
                me:message(text('SCRIPT_LIB_COMMAND_DA3EB996'))
                return true
            end

            local nation_value = nil
            if nation_name == '고구려' then
                nation_value = NATION.GOGURYEO
            elseif nation_name == '부여' then
                nation_value = NATION.BUYEO
            else
                me:message(text('SCRIPT_LIB_COMMAND_05170E64'))
                return true
            end

            local success = me:nation(nation_value)
            if success then
                me:message(text('SCRIPT_LIB_COMMAND_48CB465A', nation_name),
                    MESSAGE_TYPE.BROWN)
            else
                me:message(text('SCRIPT_LIB_COMMAND_F13E4840'), MESSAGE_TYPE.BROWN)
            end
            return true
        end,
    },

    ['인품설정'] = {
        ['privilege'] = ROLE.ADMIN,
        ['usage'] = text('SCRIPT_LIB_COMMAND_6AF446CC'),
        ['command'] = function(me, args)
            local value = tonumber(table.unpack(args))
            if not me:reputation(value) then
                me:message(text('SCRIPT_LIB_COMMAND_A58CF776'))
                return true
            end

            me:message(text('SCRIPT_LIB_COMMAND_4EFE27AA', value), MESSAGE_TYPE.STATE)
            return true
        end,
    },

    ['평가권설정'] = {
        ['privilege'] = ROLE.ADMIN,
        ['usage'] = text('SCRIPT_LIB_COMMAND_73610806'),
        ['command'] = function(me, args)
            local max = CONST.REPUTATION.MAX_EVALUATION
            local value = tonumber(table.unpack(args))
            if not me:evaluation(value) then
                me:message(text('SCRIPT_LIB_COMMAND_CEBE75AD', max))
                return true
            end

            me:message(text('SCRIPT_LIB_COMMAND_613F617C', value), MESSAGE_TYPE.STATE)
            return true
        end,
    },

    ['서버종료'] = {
        ['privilege'] = ROLE.SUPERADMIN,
        ['usage'] = text('SCRIPT_LIB_COMMAND_F5245A07'),
        ['command'] = function(me, args)
            local delay = table.unpack(args)
            if delay == nil then
                delay = 10
            else
                delay = tonumber(delay)
                if not delay or delay <= 0 then
                    me:message(text('SCRIPT_LIB_COMMAND_ED519027'))
                    return true
                end
            end

            while delay > 0 do
                local term
                if delay > 600 then
                    term = math.min(600, delay - 600)
                elseif delay > 60 then
                    term = math.min(60, delay - 60)
                elseif delay > 10 then
                    term = math.min(10, delay - 10)
                else
                    term = 1
                end

                local times = delay
                local hours = times // 3600
                times = times - (hours * 3600)

                local mins = times // 60
                times = times - (mins * 60)

                local secs = times % 60
                local message = ''
                if hours > 0 then
                    message = text('MESSAGE_LOGIN_ELAPSED_HOURS', hours)
                end

                if mins > 0 then
                    message = text('SCRIPT_LIB_COMMAND_100674AA', message, mins)
                end

                if secs > 0 then
                    message = text('SCRIPT_LIB_COMMAND_553E3BCA', message, secs)
                end

                broadcast(text('SCRIPT_LIB_COMMAND_4FE841FF', message), MESSAGE_TYPE.NOTIFY, BROADCAST_TYPE.GLOBAL)
                sleep(term * 1000)
                delay = delay - term
            end
            shutdown(me)
            return true
        end,
    },

    ['크래시'] = {
        ['privilege'] = ROLE.OWNER,
        ['usage'] = text('SCRIPT_LIB_COMMAND_D5422BD7'),
        ['command'] = function(me, args)
            me:message(text('SCRIPT_LIB_COMMAND_3DCDA6F1'), MESSAGE_TYPE.NOTIFY)
            crash()
            return true
        end,
    },

    ['경험치배율'] = {
        ['privilege'] = ROLE.ADMIN,
        ['usage'] = text('SCRIPT_LIB_COMMAND_C37F17F7'),
        ['command'] = function(me, args)
            if #args == 0 then
                local multiplier = exp_multiplier()
                me:message(text('SCRIPT_LIB_COMMAND_D59B1E65', multiplier), MESSAGE_TYPE.BROWN)
            else
                local value = tonumber(table.unpack(args))
                if not value or value ~= value or value < 0 or value > 100 then
                    me:message(text('SCRIPT_LIB_COMMAND_B6FC389A'))
                    return true
                end
                local ok, err = exp_multiplier(value)
                if not ok then
                    me:message(text('SCRIPT_LIB_COMMAND_8224751F', tostring(err)), MESSAGE_TYPE.BROWN)
                    return true
                end
                me:message(text('SCRIPT_LIB_COMMAND_DDE81BF1', value),
                    MESSAGE_TYPE.BROWN)
            end
            return true
        end,
    },

    ['드롭률배율'] = {
        ['privilege'] = ROLE.ADMIN,
        ['usage'] = text('SCRIPT_LIB_COMMAND_B0B54192'),
        ['command'] = function(me, args)
            if #args == 0 then
                local multiplier = drop_rate_multiplier()
                me:message(text('SCRIPT_LIB_COMMAND_50CA96C7', multiplier), MESSAGE_TYPE.BROWN)
            else
                local value = tonumber(table.unpack(args))
                if not value or value ~= value or value < 0 or value > 100 then
                    me:message(text('SCRIPT_LIB_COMMAND_B6FC389A'))
                    return true
                end
                local ok, err = drop_rate_multiplier(value)
                if not ok then
                    me:message(text('SCRIPT_LIB_COMMAND_203C0203', tostring(err)), MESSAGE_TYPE.BROWN)
                    return true
                end
                me:message(text('SCRIPT_LIB_COMMAND_5735316C', value),
                    MESSAGE_TYPE.BROWN)
            end
            return true
        end,
    },

    ['테이블패치'] = {
        ['privilege'] = ROLE.ADMIN,
        ['usage'] = text('SCRIPT_LIB_COMMAND_1925D067'),
        ['command'] = function(me, args)
            local ok, err = reload_table()
            if ok then
                me:message(text('SCRIPT_LIB_COMMAND_01F00F4F'), MESSAGE_TYPE.BROWN)
            else
                me:message(err or text('SCRIPT_LIB_COMMAND_69B71A17'))
            end
            return true
        end,
    },

    ['HTTP지연'] = {
        ['privilege'] = ROLE.ADMIN,
        ['usage'] = text('SCRIPT_LIB_COMMAND_31DEB8B8'),
        ['command'] = function(me, args)
            local service = nil
            local value_arg = args[1]
            if #args >= 1 and tonumber(args[1]) == nil then
                service = args[1]
                value_arg = args[2]
            end

            if value_arg == nil then
                local delay = service and http_response_delay(service) or http_response_delay()
                me:message(text('SCRIPT_LIB_COMMAND_884643CF', service or text('SCRIPT_LIB_COMMAND_934DD25E'), delay), MESSAGE_TYPE.BROWN)
                return true
            end

            local value = tonumber(value_arg)
            if not value or value < 0 then
                me:message(text('SCRIPT_LIB_COMMAND_AEB48F81'))
                return true
            end

            if service then
                http_response_delay(service, value)
            else
                http_response_delay(value)
            end
            me:message(text('SCRIPT_LIB_COMMAND_DADE7E71', service or text('SCRIPT_LIB_COMMAND_934DD25E'), value),
                MESSAGE_TYPE.BROWN)
            return true
        end,
    },

    ['HTTP장애'] = {
        ['privilege'] = ROLE.ADMIN,
        ['usage'] = text('SCRIPT_LIB_COMMAND_325C0B6D'),
        ['command'] = function(me, args)
            if #args == 0 then
                me:message(text('SCRIPT_LIB_COMMAND_9880FE97'))
                return true
            end

            local service = args[1]
            if #args >= 2 then
                local arg = string.lower(tostring(args[2]))
                if arg == 'on' or arg == '1' or arg == 'true' then
                    http_fault(service, 'unreachable')
                elseif arg == 'lost' then
                    http_fault(service, 'lost')
                elseif arg == 'off' or arg == '0' or arg == 'false' then
                    http_fault(service, 'off')
                else
                    me:message(text('SCRIPT_LIB_COMMAND_9A498A31'))
                    return true
                end
            end

            local state = string.upper(http_fault(service))
            me:message(text('SCRIPT_LIB_COMMAND_BB6C1051', service, state), MESSAGE_TYPE.BROWN)
            return true
        end,
    },

    ['거래소초기화'] = {
        ['privilege'] = ROLE.ADMIN,
        ['usage'] = text('SCRIPT_LIB_COMMAND_6071BD1D'),
        ['command'] = function(me, args)
            local err, count = me:marketplace_clear()
            if err ~= nil then
                me:message(text('SCRIPT_LIB_COMMAND_78D14F3C', tostring(err)), MESSAGE_TYPE.BROWN)
            else
                me:message(text('SCRIPT_LIB_COMMAND_517238C5', count), MESSAGE_TYPE.BROWN)
            end
            return true
        end,
    },

    ['HTTP보류'] = {
        ['privilege'] = ROLE.ADMIN,
        ['usage'] = text('SCRIPT_LIB_COMMAND_2CB9E1F7'),
        ['command'] = function(me, args)
            local count = nil
            if #args == 0 then
                count = http_hold()
            else
                local action = string.lower(tostring(args[1]))
                if action == 'on' and args[2] ~= nil then
                    count = http_hold('on', args[2])
                elseif action == 'send' or action == 'off' then
                    count = http_hold(action)
                else
                    me:message(text('SCRIPT_LIB_COMMAND_6723BC00'))
                    return true
                end
            end

            me:message(text('SCRIPT_LIB_COMMAND_1951BA9E', count), MESSAGE_TYPE.BROWN)
            return true
        end,
    },

    ['정산타이머'] = {
        ['privilege'] = ROLE.ADMIN,
        ['usage'] = text('SCRIPT_LIB_COMMAND_7A1536C1'),
        ['command'] = function(me, args)
            if #args >= 1 then
                local arg = string.lower(tostring(args[1]))
                if arg == 'on' then
                    settle_timer(true)
                elseif arg == 'off' then
                    settle_timer(false)
                else
                    me:message(text('SCRIPT_LIB_COMMAND_7E537A3A'))
                    return true
                end
            end

            local state = settle_timer() and "ON" or "OFF"
            me:message(text('SCRIPT_LIB_COMMAND_09D80F21', state), MESSAGE_TYPE.BROWN)
            return true
        end,
    },

    ['이속'] = {
        ['privilege'] = ROLE.ADMIN,
        ['usage'] = text('SCRIPT_LIB_COMMAND_AC494219'),
        ['command'] = function(me, args)
            if #args == 0 then
                me:message(text('SCRIPT_LIB_COMMAND_0039C5E3', me:base_speed(), me:buff_speed(), me:speed()), MESSAGE_TYPE.BROWN)
                return true
            end

            local value = tonumber(args[1])
            if value == nil or value < 0 or value > 10 or value ~= math.floor(value) then
                me:message(text('SCRIPT_LIB_COMMAND_9AE2A9FC'))
                return true
            end

            me:base_speed(value)
            me:message(text('SCRIPT_LIB_COMMAND_A97A9D45', me:base_speed(), me:speed()), MESSAGE_TYPE.BROWN)
            return true
        end,
    }
}

return M
