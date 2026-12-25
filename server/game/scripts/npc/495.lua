-- npc: 출발도우미

local enum = require('lib.enum')
local server = require('lib.server')
local MAP_ID_LOBBY = 12010
local MAP_ID_GAME = 12011
local MAP_ID_FINISH = 12016
local MAP_ID_DEATH = 12017

local SURVIVE_ITEMS = { ["노란비서"] = 1, ["소환비서"] = 1, ["동동주"] = 1, ["막걸리"] = 1 }

local function current_rank()
    local rank = property("surviverun_rank")
    if rank == nil or rank == 0 then
        return 1
    end
    return rank
end

local function prize_for(rank)
    local prize_name = "노란비서"
    if rank == 1 then
        return property("survive_prize_1") or prize_name
    elseif rank == 2 then
        return property("survive_prize_2") or prize_name
    elseif rank <= 10 then
        return property("survive_prize_10") or prize_name
    else
        return property("survive_prize_joiner") or prize_name
    end
end

return {
    on_click = function(me, npc)
        local m = me:map()
        if m == nil or m:model() == nil then
            return
        end
        local map_id = m:model():id()

        if map_id == MAP_ID_DEATH then
            local btn = me:dialog(npc, text('SCRIPT_NPC_495_7ABCC643'), { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            btn = me:dialog(npc, text('SCRIPT_NPC_495_B99EDBFF'), { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            me:revive()
            local lobby = id2map(MAP_ID_LOBBY)
            if lobby then
                local x = math.random(45, 55)
                local y = math.random(44, 54)
                me:map(lobby, x, y)
            end
            return
        end

        if map_id == MAP_ID_FINISH then
            local shown_rank = current_rank()
            local congrats = text('SCRIPT_NPC_495_3EA27E86', me:name(), shown_rank, name2item(prize_for(shown_rank)):name())
            local btn = me:dialog(npc, congrats, { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end

            local rank = current_rank()
            property("surviverun_rank", rank + 1)
            local prize_name = prize_for(rank)
            local code = me:exchange({ ['item'] = { ["서바이벌증표"] = 1 } },
                { ['item'] = { [prize_name] = 1 } }
            )
            if code ~= enum.exchange_result.OK and property("surviverun_rank") == rank + 1 then
                property("surviverun_rank", rank)
            end
            if code == enum.exchange_result.LACK_CAPACITY then
                me:dialog(npc, text('SCRIPT_NPC_495_4DF70804'), { prev = false, next = false })
                return
            elseif code == enum.exchange_result.LACK_COST then
                me:dialog(npc, text('SCRIPT_NPC_495_ED4E9BB3', id2item(12444):name()), { prev = false, next = false })
            elseif rank ~= shown_rank then
                me:message(text('SCRIPT_NPC_495_1B5AC6FA', rank, name2item(prize_name):name()), MESSAGE_TYPE.STATE)
            end
            local exit_map = id2map(14)
            if exit_map then
                me:map(exit_map, 70, 140)
            end
            return
        end

        if map_id == MAP_ID_LOBBY then
            if not me:has_items("서바이벌증표", 1) then
                local sel, list_btn = me:list(npc, text('SCRIPT_NPC_495_B546508F', id2item(12444):name()), {
                    text('SCRIPT_NPC_495_B3455A71'),
                    text('SCRIPT_NPC_495_5F265E2B', id2item(12444):name()),
                }, { prev = false })
                if list_btn == DIALOG_RESULT.QUIT then
                    return
                end
                if sel == 1 then
                    local code = me:exchange({ ['item'] = SURVIVE_ITEMS },
                        { ['item'] = { ["서바이벌증표"] = 1 } }
                    )
                    if code == enum.exchange_result.LACK_COST then
                        local lack = {}
                        if not me:has_items("노란비서", 1) then
                            lack[#lack + 1] = name2item("노란비서"):name()
                        end
                        if not me:has_items("소환비서", 1) then
                            lack[#lack + 1] = name2item("소환비서"):name()
                        end
                        if not me:has_items("동동주", 1) then
                            lack[#lack + 1] = name2item("동동주"):name()
                        end
                        if not me:has_items("막걸리", 1) then
                            lack[#lack + 1] = name2item("막걸리"):name()
                        end
                        if #lack > 0 then
                            me:dialog(npc,
                                text('SCRIPT_NPC_495_BE01AF13', me:name(), table.concat(lack, ", ")),
                                { prev = false, next = false })
                        else
                            me:dialog(npc, text('SCRIPT_NPC_495_108CE110'), { prev = false, next = false })
                        end
                        return
                    elseif code == enum.exchange_result.LACK_CAPACITY then
                        me:dialog(npc, text('SCRIPT_NPC_495_4D5F553C'), { prev = false, next = false })
                        return
                    end
                    me:dialog(npc, text('SCRIPT_NPC_495_70FCF184', id2item(12444):name()), { prev = false, next = false })
                else
                    local btn = me:dialog(npc,
                        text('SCRIPT_NPC_495_10A472CD', id2item(12444):name(), id2item(4000):name(), id2item(4001):name(), id2item(2200):name(), id2item(2201):name()),
                        { prev = false, next = true })
                    if btn == DIALOG_RESULT.QUIT then
                        return
                    end
                    me:dialog(npc, text('SCRIPT_NPC_495_E52283A0'),
                        { prev = false, next = false })
                end
                return
            end

            local sel, list_btn = me:list(npc, text('SCRIPT_NPC_495_E4543E3A', id2item(12444):name()), {
                text('SCRIPT_NPC_495_6016143B'),
                text('SCRIPT_NPC_495_E85EB549'),
                text('SCRIPT_NPC_495_43AFA02B'),
            }, { prev = false })
            if list_btn == DIALOG_RESULT.QUIT then
                return
            end
            if sel == 1 then
                local btn = me:dialog(npc,
                    text('SCRIPT_NPC_495_1E598611'),
                    { prev = false, next = true })
                if btn == DIALOG_RESULT.QUIT then
                    return
                end
                local run_map = id2map(MAP_ID_GAME)
                if run_map then
                    local x = math.random(6, 13)
                    local y = 5 + math.random(0, 3)
                    me:map(run_map, x, y)
                end
            elseif sel == 3 then
                local btn = me:dialog(npc, text('SCRIPT_NPC_495_B48F80D7', id2item(12444):name()), { prev = false, next = true })
                if btn == DIALOG_RESULT.QUIT then
                    return
                end
                local sel2, list_btn2 = me:list(npc, text('SCRIPT_NPC_495_F36394E5', id2item(12444):name()), { text('SCRIPT_NPC_495_642252E7'), text('SCRIPT_NPC_495_E85EB549') },
                    { prev = false })
                if list_btn2 == DIALOG_RESULT.QUIT then
                    return
                end
                if sel2 == 1 then
                    local exit_map = id2map(14)
                    if exit_map ~= nil then
                        me:map(exit_map, 70, 140,
                            server.item_cost('scripts/npc/495.lua', "서바이벌증표", 1, ITEM_DELETE_TYPE.GIVE))
                    end
                end
            end
            return
        end

        local btn = me:dialog(npc, text('SCRIPT_NPC_495_77BFF4A2'),
            { prev = false, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        btn = me:dialog(npc, text('SCRIPT_NPC_495_7CE7D3BA'), { prev = false, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        local sel, list_btn = me:list(npc, text('SCRIPT_NPC_495_6FA7D7D0'), {
            text('SCRIPT_NPC_495_E8496265'),
            text('SCRIPT_NPC_495_AFB0205F'),
        }, { prev = false })
        if list_btn == DIALOG_RESULT.QUIT then
            return
        end
        if sel == 1 then
            local lobby = id2map(MAP_ID_LOBBY)
            if lobby then
                local x = math.random(45, 55)
                local y = math.random(44, 54)
                me:map(lobby, x, y)
            else
                me:dialog(npc, text('SCRIPT_NPC_495_39BE2FB3'), { prev = false, next = false })
            end
        else
            local btn = me:dialog(npc, text('SCRIPT_NPC_495_5DEB44B2', id2npc(495):name()), { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            local btn = me:dialog(npc, text('SCRIPT_NPC_495_790AEB6E', text('MAP_NAME_12016')),
                { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            local btn = me:dialog(npc, text('SCRIPT_NPC_495_A53121BE'),
                { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            local btn = me:dialog(npc,
                text('SCRIPT_NPC_495_A9135267', id2item(12444):name(), id2item(2200):name(), id2item(2201):name(), id2item(4001):name(), id2item(4000):name()),
                { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            me:dialog(npc, text('SCRIPT_NPC_495_C17596C0'), { prev = false, next = false })
        end
    end,

    on_before_warp = function(me, name, count, delete_type)
        return server.pay_item(me, name, count, delete_type)
    end,
}
