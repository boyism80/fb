-- npc: 비밀
local quest = require('lib.quest')
local enum = require('lib.enum')
local ASSEMBLE_ITEMS = { "요술구슬", "상하막대", "좌우막대", "누름막대" }
local ASSEMBLE_FEE = 100000
local SELL_PRICE = 150000

return {
    on_click = function(me, npc)
        local q = me:quest(quest.QUEST_MAGIC_BALL)
        local param = (q and q:param()) or "0"

        if param == "0" then
            if me:level() < 35 then
                local btn = me:dialog(npc, text('SCRIPT_NPC_378_F7F9C50D'),
                    { prev = false, next = true })
                if btn == DIALOG_RESULT.QUIT then
                    return
                end
                btn = me:dialog(npc, text('SCRIPT_NPC_378_548DA0BF'), { prev = false, next = true })
                if btn == DIALOG_RESULT.QUIT then
                    return
                end
                me:dialog(npc,
                    text('SCRIPT_NPC_378_2C043ED5'),
                    { prev = false, next = false })
                return
            end
            local btn = me:dialog(npc,
                text('SCRIPT_NPC_378_68B46C4B'),
                { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            btn = me:dialog(npc,
                text('SCRIPT_NPC_378_BD1901BF'),
                { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            btn = me:dialog(npc, text('SCRIPT_NPC_378_710D6C7A', id2item(20166):name(), id2item(20182):name(), id2item(20154):name(), id2item(20101):name()),
                { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            if q == nil then
                q = me:start_quest(quest.QUEST_MAGIC_BALL)
                if q == nil then
                    me:dialog(npc, text('SCRIPT_LIB_COMMAND_DA988D5F'), { prev = false, next = false })
                    return
                end
            end
            if q then
                q:param("1")
            end
            return
        end

        if param == "1" then
            local sel, list_btn = me:list(npc, text('SCRIPT_NPC_378_7A9E94B0'), {
                text('SCRIPT_NPC_378_4743FDBF'),
                text('SCRIPT_NPC_378_D45362D4'),
                text('SCRIPT_NPC_378_16443A1B'),
            }, { prev = false })
            if list_btn == DIALOG_RESULT.QUIT then
                return
            end
            if sel == 1 then
                local btn = me:dialog(npc, text('SCRIPT_NPC_378_C92A2422'),
                    { prev = false, next = true })
                if btn == DIALOG_RESULT.QUIT then
                    return
                end
                local btn = me:dialog(npc,
                    text('SCRIPT_NPC_378_FE938C85'),
                    { prev = false, next = true })
                if btn == DIALOG_RESULT.QUIT then
                    return
                end
                me:dialog(npc, text('SCRIPT_NPC_378_94AF0CB9'), { prev = false, next = false })
                return
            end
            if sel == 2 then
                me:dialog(npc, text('SCRIPT_NPC_378_FE15F4F1'), { prev = false, next = false })
                return
            end
            if sel == 3 then
                local sel2, list_btn2 = me:list(npc, text('SCRIPT_NPC_378_9C3BE631'), {
                    text('SCRIPT_NPC_378_38766AC1'),
                    text('SCRIPT_NPC_378_355080C8'),
                }, { prev = false })
                if list_btn2 == DIALOG_RESULT.QUIT then
                    return
                end
                if sel2 == 1 then
                    local btn = me:dialog(npc,
                        text('SCRIPT_NPC_378_17BDD048'),
                        { prev = false, next = true, wide = true })
                    if btn == DIALOG_RESULT.QUIT then
                        return
                    end
                    me:dialog(npc, text('SCRIPT_NPC_378_339882C5'), { prev = false, next = false, wide = true })
                    return
                end
                if sel2 == 2 then
                    local cost_item = {}
                    for _, name in ipairs(ASSEMBLE_ITEMS) do
                        cost_item[name] = 1
                    end
                    local code = me:exchange({ ['item'] = cost_item, ['money'] = ASSEMBLE_FEE },
                        { ['item'] = { ["요술놀이구슬"] = 1 } }
                    )
                    if code == enum.exchange_result.LACK_COST then
                        me:dialog(npc, text('SCRIPT_NPC_378_D30023CD', id2item(20166):name(), id2item(20154):name(), id2item(20182):name()),
                            { prev = false, next = false })
                        return
                    end
                    if code == enum.exchange_result.LACK_CAPACITY then
                        me:dialog(npc, text('SCRIPT_NPC_378_643D6CE1', id2item(20165):name()), { prev = false, next = false })
                        return
                    end
                    if q then
                        q:param("2")
                    end
                    me:dialog(npc,
                        text('SCRIPT_NPC_378_6F02C152'),
                        { prev = false, next = false })
                end
            end
            return
        end

        local sel, list_btn = me:list(npc, text('SCRIPT_NPC_378_CF562CB0'), {
            text('SCRIPT_NPC_378_617734E9'),
            text('SCRIPT_NPC_378_AEF7E76E'),
        }, { prev = false })
        if list_btn == DIALOG_RESULT.QUIT then
            return
        end
        if sel == 1 then
            local btn = me:dialog(npc, text('SCRIPT_NPC_378_A29A269C'),
                { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            local btn = me:dialog(npc,
                text('SCRIPT_NPC_378_75325670'),
                { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            local sel2, list_btn2 = me:list(npc, text('SCRIPT_NPC_378_198A13FB'), {
                text('SCRIPT_NPC_378_CA209A7B'),
                text('SCRIPT_NPC_378_28C05C4A'),
            }, { prev = false })
            if list_btn2 == DIALOG_RESULT.QUIT then
                return
            end
            if sel2 == 1 then
                local code = me:exchange({ ['item'] = { ["요술놀이구슬"] = 1 } },
                    { ['money'] = SELL_PRICE }
                )
                if code == enum.exchange_result.LACK_COST then
                    me:dialog(npc, text('SCRIPT_NPC_378_B528587B', id2item(20165):name()), { prev = false, next = false })
                    return
                end
                if code == enum.exchange_result.LACK_CAPACITY then
                    me:dialog(npc, text('SCRIPT_NPC_159_6629806A'), { prev = false, next = false })
                    return
                end
                me:dialog(npc, text('SCRIPT_NPC_378_63BF1DE6'), { prev = false, next = false })
            else
                me:dialog(npc,
                    text('SCRIPT_NPC_378_E74D430F'),
                    { prev = false, next = false })
            end
            return
        end
        if sel == 2 then
            local cost_item = {}
            for _, name in ipairs(ASSEMBLE_ITEMS) do
                cost_item[name] = 1
            end
            local code = me:exchange({ ['item'] = cost_item, ['money'] = ASSEMBLE_FEE },
                { ['item'] = { ["요술놀이구슬"] = 1 } }
            )
            if code == enum.exchange_result.LACK_COST then
                me:dialog(npc, text('SCRIPT_NPC_378_D30023CD', id2item(20166):name(), id2item(20154):name(), id2item(20182):name()),
                    { prev = false, next = false })
                return
            end
            if code == enum.exchange_result.LACK_CAPACITY then
                me:dialog(npc, text('SCRIPT_NPC_378_643D6CE1', id2item(20165):name()), { prev = false, next = false })
                return
            end
            me:dialog(npc,
                text('SCRIPT_NPC_378_6F02C152'),
                { prev = false, next = false })
        end
    end
}
