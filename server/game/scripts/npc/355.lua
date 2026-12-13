-- npc: 오단미
local enum = require('lib.enum')
local festival = require('lib.festival')
local quest = require('lib.quest')

local function run_seotdal(me, npc)
    local q = quest.get_annual(me, quest.QUEST_SEOTDAL_GIFTS)
    if q == nil or q:step() < 1 or q:completed() then
        return false
    end

    local w, d, b = festival.seotdal_flags(q)
    if d == 1 or me:has_items('귤', 1) then
        me:dialog(npc, text('SCRIPT_NPC_355_D7559E30'), { prev = false, next = false })
        return true
    end

    if not me:has_items('곶감', 1) then
        return false
    end

    local btn = me:dialog(npc, text('SCRIPT_NPC_355_9DABF776'), { prev = false, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return true
    end
    btn = me:dialog(npc, text('SCRIPT_NPC_355_D3144FA9'), { prev = false, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return true
    end

    local code = me:exchange({ ['item'] = { ['곶감'] = 1 } },
        { ['item'] = { ['귤'] = 1 } }
    )
    if code == enum.exchange_result.LACK_COST then
        me:dialog(npc, text('SCRIPT_NPC_355_38FFEFE5'), { prev = false, next = false })
        return true
    end
    if code == enum.exchange_result.LACK_CAPACITY then
        me:dialog(npc, text('SCRIPT_NPC_355_68B8BFA1'), { prev = false, next = false })
        return true
    end

    festival.set_seotdal_flags(q, w, 1, b)
    me:dialog(npc, text('SCRIPT_NPC_355_0A103A21'), { prev = false, next = false })
    return true
end

-- Dialog from yeondailyy blog screenshots (2023-11-15 post images).
-- TODO(2026-음력10월 / 김장절): 배추·총각·동치미·열무 재료표는 trash 없음. 조사일 양력 2026-08-10.
local function run_kimjang(me, npc)
    local btn = me:dialog(npc, text('SCRIPT_NPC_355_14B5F390'), { prev = false, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return
    end

    btn = me:dialog(npc, text('SCRIPT_NPC_355_FCBA536D'),
        { prev = false, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return
    end

    btn = me:dialog(npc, text('SCRIPT_NPC_355_903EEEC1', id2item(3028):name(), id2item(3022):name()),
        { prev = false, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return
    end

    local sel, list_btn = me:list(npc, text('SCRIPT_NPC_355_C65A75E3', id2item(3022):name()), {
        text('SCRIPT_NPC_355_97551CAD'),
        text('SCRIPT_NPC_355_647F801D'),
    }, { prev = false })
    if list_btn == DIALOG_RESULT.QUIT or sel == nil then
        return
    end

    if sel ~= 1 then
        return
    end

    if not me:has_items("자호의가죽", 1) or not me:has_items("여우모피", 5) then
        return
    end

    local kimchi_sel, kimchi_btn = me:list(npc, text('SCRIPT_NPC_355_1CED9D06'), {
        text('SCRIPT_NPC_355_0FB7F92C', id2item(60072):name()),
        text('SCRIPT_NPC_355_0FB7F92C', id2item(60073):name()),
        text('SCRIPT_NPC_355_0FB7F92C', id2item(60074):name()),
        text('SCRIPT_NPC_355_0FB7F92C', id2item(60070):name()),
        text('SCRIPT_NPC_355_0FB7F92C', id2item(60075):name()),
    }, { prev = false })
    if kimchi_btn == DIALOG_RESULT.QUIT or kimchi_sel == nil then
        return
    end

    if kimchi_sel ~= 4 then
        -- TODO(2026-음력10월 / 김장절): other kimchi material sets not transcribed / not in trash
        return
    end

    btn = me:dialog(npc, text('SCRIPT_NPC_355_927A23ED'), { prev = false, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return
    end

    local code = me:exchange({ ['item'] = { ["자호의가죽"] = 1, ["여우모피"] = 5 } },
        { ['item'] = { ["파"] = 1, ["고춧가루"] = 1, ["액젓"] = 1, ["마늘"] = 1 } }
    )
    if code == enum.exchange_result.LACK_COST then
        return
    end
    if code == enum.exchange_result.LACK_CAPACITY then
        return
    end

    btn = me:dialog(npc, text('SCRIPT_NPC_355_6061072A'), { prev = false, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return
    end
    me:dialog(npc, text('SCRIPT_NPC_355_7F6ADBA4', text('MAP_NAME_10941')), { prev = false, next = false })
end

return {
    on_click = function(me, npc)
        local btn = me:dialog(npc, text('SCRIPT_NPC_355_85FACB52', id2npc(355):name()), { prev = false, next = false })
        if btn == DIALOG_RESULT.QUIT then
            return
        end

        if festival.is('섣달') then
            if run_seotdal(me, npc) then
                return
            end
            me:dialog(npc, text('SCRIPT_NPC_355_0B293D2B'), { prev = false, next = false })
            return
        end

        if festival.is('김장') then
            run_kimjang(me, npc)
            return
        end

        if not festival.is('단오') then
            return
        end

        local sel, list_btn = me:list(npc, text('SCRIPT_NPC_354_6FEAE164'), {
            text('SCRIPT_NPC_355_06BD2A0C'),
            text('SCRIPT_NPC_355_206E36CF'),
            text('SCRIPT_NPC_355_2E77134F'),
            text('SCRIPT_NPC_355_F1205C90'),
        }, { prev = false })
        if list_btn == DIALOG_RESULT.QUIT then
            return
        end

        if sel == 1 then
            btn = me:dialog(npc, text('SCRIPT_NPC_355_7D72EBE2'), { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            btn = me:dialog(npc, text('SCRIPT_NPC_355_A73143DF'), { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            btn = me:dialog(npc, text('SCRIPT_NPC_355_97D4C6FB'), { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            btn = me:dialog(npc, text('SCRIPT_NPC_355_19FB86BC'), { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            btn = me:dialog(npc, text('SCRIPT_NPC_355_D42D8B1E', id2item(20196):name()), { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            btn = me:dialog(npc, text('SCRIPT_NPC_355_4077E9E4', id2item(20196):name()), { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            btn = me:dialog(npc, text('SCRIPT_NPC_355_C28C9A35'), { prev = false, next = false })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            return
        end

        if sel == 2 then
            btn = me:dialog(npc, text('SCRIPT_NPC_355_9FE4700B'), { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            btn = me:dialog(npc, text('SCRIPT_NPC_355_AC5142D4'), { prev = false, next = false })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            local reward = nil
            local r = math.random(1, 3)
            if r == 1 then
                reward = { ['item'] = { ["창포뿌리"] = 1 } }
            elseif r == 3 then
                reward = { ['item'] = { ["창포물"] = 1 } }
            end
            local code = me:exchange({ ['item'] = { ["창포"] = 1 } },
                reward
            )
            if code == enum.exchange_result.LACK_COST then
                me:dialog(npc, text('SCRIPT_NPC_355_AA435876'), { prev = false, next = false })
                return
            end
            if code == enum.exchange_result.LACK_CAPACITY then
                me:dialog(npc, text('SCRIPT_NPC_355_66CAC70C'), { prev = false, next = false })
                return
            end
            if reward and reward['item']["창포뿌리"] then
                btn = me:dialog(npc, text('SCRIPT_NPC_355_F06C6E10', id2item(20196):name()), { prev = false, next = true })
                if btn == DIALOG_RESULT.QUIT then
                    return
                end
                btn = me:dialog(npc, text('SCRIPT_NPC_355_79CE299F', id2item(20197):name()), { prev = false, next = false })
                if btn == DIALOG_RESULT.QUIT then
                    return
                end
            elseif reward and reward['item']["창포물"] then
                btn = me:dialog(npc, text('SCRIPT_NPC_355_9969DB10', id2item(20196):name()), { prev = false, next = true })
                if btn == DIALOG_RESULT.QUIT then
                    return
                end
                btn = me:dialog(npc, text('SCRIPT_NPC_355_E037B290'),
                    { prev = false, next = false })
                if btn == DIALOG_RESULT.QUIT then
                    return
                end
            else
                btn = me:dialog(npc, text('SCRIPT_NPC_355_F0E7649C', id2item(20196):name()), { prev = false, next = false })
                if btn == DIALOG_RESULT.QUIT then
                    return
                end
            end
            return
        end

        if sel == 3 then
            btn = me:dialog(npc, text('SCRIPT_NPC_355_D669B4BC', id2item(20197):name()), { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            btn = me:dialog(npc, text('SCRIPT_NPC_355_9EFC810E'),
                { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            local code = me:exchange({ ['item'] = { ["창포뿌리"] = 5 } },
                { ['item'] = { ["비녀"] = 1 } }
            )
            if code == enum.exchange_result.LACK_COST then
                btn = me:dialog(npc, text('SCRIPT_NPC_355_44BC9AAE', id2item(20197):name()), { prev = false, next = false })
                if btn == DIALOG_RESULT.QUIT then
                    return
                end
                return
            end
            if code == enum.exchange_result.LACK_CAPACITY then
                me:dialog(npc, text('SCRIPT_NPC_355_6788FF54'), { prev = false, next = false })
                return
            end
            me:dialog(npc, text('SCRIPT_NPC_355_5047EBE5', id2item(20197):name()), { prev = false, next = false })
            return
        end

        if sel == 4 then
            if me:isbuff("반짝반짝") then
                if me:mkitem("망개떡", 1) == nil then
                    me:dialog(npc, text('SCRIPT_NPC_355_1AE7A49E', id2item(8018):name()), { prev = false, next = false })
                    return
                end
                btn = me:dialog(npc, text('SCRIPT_NPC_355_D5763FFF'), { prev = false, next = true })
                if btn == DIALOG_RESULT.QUIT then
                    return
                end
                local btn = me:dialog(npc, text('SCRIPT_NPC_355_70609165', id2item(8018):name()), { prev = false, next = false })
                if btn == DIALOG_RESULT.QUIT then
                    return
                end
            else
                me:dialog(npc, text('SCRIPT_NPC_355_3E9DAF2A'), { prev = false, next = false })
            end
        end
    end
}
