-- npc: 혜천대사
local enum = require('lib.enum')

return {
    on_click = function(me, npc)
        if me:level() < 20 then
            me:dialog(npc, text('SCRIPT_NPC_154_3DCF5260'), { prev = false, next = false })
            return
        end

        local sel, btn = me:pursuit(npc, "안녕하세요. 어떻게 오셨나요?", {
            '소림사백열장전수',
            '소림사선풍각전수',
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
                d = me:dialog(npc, text('SCRIPT_NPC_154_74D53204'),
                    { prev = false, next = true })
                if d == DIALOG_RESULT.QUIT then
                    return
                end
                me:dialog(npc, text('SCRIPT_NPC_154_794B86E5'), { prev = false, next = false })
                return
            end
            local d = me:dialog(npc, text('SCRIPT_NPC_154_16232696'),
                { prev = false, next = true })
            if d == DIALOG_RESULT.QUIT then
                return
            end
            d = me:dialog(npc, text('SCRIPT_NPC_154_BD8106FE'), { prev = false, next = true })
            if d == DIALOG_RESULT.QUIT then
                return
            end
            local sel2, btn2 = me:list(npc, text('SCRIPT_NPC_154_2F0028D4'), {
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
                    me:dialog(npc, text('SCRIPT_NPC_154_8DEADB05'), { prev = false, next = false })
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
                    me:dialog(npc, text('SCRIPT_NPC_154_C2EBD8C9'), { prev = false, next = false })
                end
            else
                me:dialog(npc, text('SCRIPT_NPC_154_BE84183F'), { prev = false, next = false })
            end
            return
        end

        if sel == 2 then
            if me:spell("선풍각") then
                me:dialog(npc, text('SCRIPT_NPC_154_13EB10EC'),
                    { prev = false, next = false })
                return
            end
            local dialogs = {
                text('SCRIPT_NPC_154_C1D42AB1'),
                text('SCRIPT_NPC_154_80140AAF'),
                text('SCRIPT_NPC_154_55035429'),
                text('SCRIPT_NPC_154_F083F531'),
                text('SCRIPT_NPC_154_9B9B10F5'),
                text('SCRIPT_NPC_154_BD63413D'),
            }
            for i, msg in ipairs(dialogs) do
                local d = me:dialog(npc, msg, { prev = false, next = false })
                if d == DIALOG_RESULT.QUIT then
                    return
                end
            end
            local sel2, btn2 = me:list(npc, text('SCRIPT_NPC_154_03E1D7A8'), {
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
                    me:dialog(npc, text('SCRIPT_NPC_154_8DEADB05'), { prev = false, next = false })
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
                    me:dialog(npc, text('SCRIPT_NPC_154_C2EBD8C9'), { prev = false, next = false })
                end
            else
                me:dialog(npc, text('SCRIPT_NPC_154_BE84183F'), { prev = false, next = false })
            end
        end
    end
}
