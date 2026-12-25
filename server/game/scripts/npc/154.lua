-- npc: 혜천대사
local enum = require('lib.enum')

return {
    on_click = function(me, npc)
        if me:level() < 20 then
            me:dialog(npc, text('SCRIPT_NPC_154_7F308162', text('MAP_NAME_12187')), { prev = false, next = false })
            return
        end

        local sel, btn = me:pursuit(npc, text('SCRIPT_NPC_154_4F604C01'), {
            text('SCRIPT_NPC_154_62228C9F'),
            text('SCRIPT_NPC_154_21335711'),
        })
        if btn == DIALOG_RESULT.QUIT then
            return
        end

        if sel == 1 then
            if me:spell("백열장") then
                local d = me:dialog(npc, text('SCRIPT_NPC_154_B2D8D202'), { prev = false, next = true })
                if d == DIALOG_RESULT.QUIT then
                    return
                end
                d = me:dialog(npc, text('SCRIPT_NPC_154_E7340EDE', text('MAP_NAME_12187')),
                    { prev = false, next = true })
                if d == DIALOG_RESULT.QUIT then
                    return
                end
                me:dialog(npc, text('SCRIPT_NPC_154_E6160FE0', text('MAP_NAME_12187'), text('MAP_NAME_12187')), { prev = false, next = false })
                return
            end
            local d = me:dialog(npc, text('SCRIPT_NPC_154_74C61CBC', text('MAP_NAME_12187'), text('MAP_NAME_12187')),
                { prev = false, next = true })
            if d == DIALOG_RESULT.QUIT then
                return
            end
            d = me:dialog(npc, text('SCRIPT_NPC_154_EBF74D1C', text('MAP_NAME_12187')), { prev = false, next = true })
            if d == DIALOG_RESULT.QUIT then
                return
            end
            local sel2, btn2 = me:list(npc, text('SCRIPT_NPC_154_CC6A17F3', text('MAP_NAME_12187')), {
                text('SCRIPT_NPC_154_3D13B20E'),
                text('SCRIPT_NPC_154_13476594'),
            }, { prev = false })
            if btn2 == DIALOG_RESULT.QUIT then
                return
            end
            if sel2 == 1 then
                if me:money() < 10000 then
                    me:dialog(npc, text('SCRIPT_NPC_154_457E2654'), { prev = false, next = false })
                    return
                end
                if me:spell("백열장") then
                    me:dialog(npc, text('SCRIPT_NPC_154_9E7FE9DD', text('MAP_NAME_12187')), { prev = false, next = false })
                else
                    local code = me:exchange({ ['money'] = 10000 }, { ['spell'] = { "백열장" } })
                    if code == enum.exchange_result.LACK_CAPACITY then
                        me:dialog(npc, text('SCRIPT_LIB_CASTLE_NPC_0171BD4A'), { prev = false, next = false })
                        return
                    elseif code == enum.exchange_result.LACK_COST then
                        me:dialog(npc, text('SCRIPT_NPC_154_457E2654'), { prev = false, next = false })
                        return
                    end
                    local d = me:dialog(npc, text('SCRIPT_NPC_154_78378111'), { prev = false, next = true })
                    if d == DIALOG_RESULT.QUIT then
                        return
                    end
                    me:dialog(npc, text('SCRIPT_NPC_154_A80EC2E8', text('MAP_NAME_12187')), { prev = false, next = false })
                end
            else
                me:dialog(npc, text('SCRIPT_NPC_154_BE84183F'), { prev = false, next = false })
            end
            return
        end

        if sel == 2 then
            local whirlwind_kick_name = id2spell(119):name()
            if me:spell("선풍각") then
                me:dialog(npc, text('SCRIPT_NPC_154_D1930D1F', whirlwind_kick_name, whirlwind_kick_name),
                    { prev = false, next = false })
                return
            end
            local one_star_whirlwind_kick_name = id2spell(120):name()
            local two_star_whirlwind_kick_name = id2spell(121):name()
            local dialogs = {
                text('SCRIPT_NPC_154_EDCB7555', text('MAP_NAME_12187'), whirlwind_kick_name),
                text('SCRIPT_NPC_154_1C4DF267', whirlwind_kick_name),
                text('SCRIPT_NPC_154_7F379428', whirlwind_kick_name, whirlwind_kick_name),
                text('SCRIPT_NPC_154_809FA5B1', whirlwind_kick_name, one_star_whirlwind_kick_name, one_star_whirlwind_kick_name, one_star_whirlwind_kick_name,
                    two_star_whirlwind_kick_name, two_star_whirlwind_kick_name),
                text('SCRIPT_NPC_154_9030329A', whirlwind_kick_name, whirlwind_kick_name),
                text('SCRIPT_NPC_154_964F51B0', whirlwind_kick_name, whirlwind_kick_name),
            }
            for i, msg in ipairs(dialogs) do
                local d = me:dialog(npc, msg, { prev = false, next = true })
                if d == DIALOG_RESULT.QUIT then
                    return
                end
            end
            local sel2, btn2 = me:list(npc, text('SCRIPT_NPC_154_1EB1C251', text('MAP_NAME_12187'), whirlwind_kick_name), {
                text('SCRIPT_NPC_154_3D13B20E'),
                text('SCRIPT_NPC_154_13476594'),
            }, { prev = false })
            if btn2 == DIALOG_RESULT.QUIT then
                return
            end
            if sel2 == 1 then
                if me:money() < 20000 then
                    me:dialog(npc, text('SCRIPT_NPC_154_457E2654'), { prev = false, next = false })
                    return
                end
                if me:spell("선풍각") then
                    me:dialog(npc, text('SCRIPT_NPC_154_9E7FE9DD', text('MAP_NAME_12187')), { prev = false, next = false })
                else
                    local code = me:exchange({ ['money'] = 20000 }, { ['spell'] = { "선풍각" } })
                    if code == enum.exchange_result.LACK_CAPACITY then
                        me:dialog(npc, text('SCRIPT_LIB_CASTLE_NPC_0171BD4A'), { prev = false, next = false })
                        return
                    elseif code == enum.exchange_result.LACK_COST then
                        me:dialog(npc, text('SCRIPT_NPC_154_457E2654'), { prev = false, next = false })
                        return
                    end
                    local d = me:dialog(npc, text('SCRIPT_NPC_154_78378111'), { prev = false, next = true })
                    if d == DIALOG_RESULT.QUIT then
                        return
                    end
                    me:dialog(npc, text('SCRIPT_NPC_154_A80EC2E8', text('MAP_NAME_12187')), { prev = false, next = false })
                end
            else
                me:dialog(npc, text('SCRIPT_NPC_154_BE84183F'), { prev = false, next = false })
            end
        end
    end
}
