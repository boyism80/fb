-- npc: 백주연
local quest = require('lib.quest')
local enum = require('lib.enum')
local festival = require('lib.festival')

local function run_junghwa(me, npc)
    local q = quest.get_annual(me, quest.QUEST_BAEK_MONGYEON)
    if q == nil or q:step() < 1 then
        me:dialog(npc, text('SCRIPT_NPC_119_C2CE1EEB'), { prev = false, next = false })
        return
    end
    if me:has_items("실패", 1) then
        me:dialog(npc, text('SCRIPT_NPC_119_C2CE1EEB'), { prev = false, next = false })
        return
    end

    local button = me:dialog(npc, text('SCRIPT_NPC_361_FD4C7A7B'), { prev = false, next = true })
    if button == DIALOG_RESULT.QUIT then
        return
    end
    button = me:dialog(npc, text('SCRIPT_NPC_361_6403A314'), { prev = false, next = true })
    if button == DIALOG_RESULT.QUIT then
        return
    end
    button = me:dialog(npc, text('SCRIPT_NPC_361_FA425582'), { prev = false, next = true })
    if button == DIALOG_RESULT.QUIT then
        return
    end
    if me:mkitem("실패", 1) == nil then
        me:dialog(npc, text('SCRIPT_LIB_NPC_1AE7A49E', text('SCRIPT_NPC_361_732FE33A')), { prev = false, next = false })
    end
end

local function run_dongji(me, npc)
    local menu1 = me:has_items("팥죽", 1) and text('SCRIPT_NPC_361_A8219FD5') or text('SCRIPT_NPC_361_CAF1E80B')
    local sel, list_btn = me:list(npc, text('SCRIPT_LIB_CLAN_NPC_4F604C01'), {
        menu1,
        text('SCRIPT_NPC_361_AF429BAF'),
    }, { prev = false })
    if list_btn == DIALOG_RESULT.QUIT or sel == nil then
        return
    end

    if sel == 2 then
        me:dialog(npc, text('SCRIPT_NPC_361_8210B13C'), { prev = false, next = false })
        return
    end

    if sel ~= 1 then
        return
    end

    local has_key = me:has_items("동지창고열쇠", 1)
    local has_cinnamon = me:has_items("계피", 1)
    local has_porridge = me:has_items("팥죽", 1)

    -- Handle rewards/turn-ins before key grant.
    if has_porridge then
        local btn = me:dialog(npc, text('SCRIPT_NPC_361_FD3F6C99'), { prev = false, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        btn = me:dialog(npc, text('SCRIPT_NPC_361_FD5CDD98'), { prev = false, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        btn = me:dialog(npc, text('SCRIPT_NPC_361_400DD943'), { prev = false, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        local code = me:exchange({ ['item'] = { ["팥죽"] = 1 } },
            { ['item'] = { ["고약"] = 1 } }
        )
        if code == enum.exchange_result.LACK_COST then
            return
        end
        if code == enum.exchange_result.LACK_CAPACITY then
            me:dialog(npc, text('SCRIPT_NPC_361_D768ACB6'), { prev = false, next = false })
            return
        end
        me:message(text('SCRIPT_NPC_361_63502DF6'), MESSAGE_TYPE.STATE)
        return
    end

    if has_cinnamon then
        local btn = me:dialog(npc, text('SCRIPT_NPC_361_FD03B403', id2mob(1344):name(), id2mob(1345):name()),
            { prev = false, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        btn = me:dialog(npc, text('SCRIPT_NPC_361_AA63A25F'), { prev = false, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        local code = me:exchange({ ['item'] = { ["계피"] = 1 } },
            { ['item'] = { ["팥"] = 1 } }
        )
        if code == enum.exchange_result.LACK_COST then
            return
        end
        if code == enum.exchange_result.LACK_CAPACITY then
            me:dialog(npc, text('SCRIPT_NPC_361_160BB894'), { prev = false, next = false })
            return
        end
        me:message(text('SCRIPT_NPC_361_8BBE4FD8'), MESSAGE_TYPE.STATE)
        return
    end

    if has_key then
        me:dialog(npc, text('SCRIPT_NPC_361_147ECC08', text('MAP_NAME_10953'), id2item(12461):name()),
            { prev = false, next = false })
        return
    end

    local btn = me:dialog(npc, text('SCRIPT_NPC_361_C6BDB97F'),
        { prev = false, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return
    end
    btn = me:dialog(npc, text('SCRIPT_NPC_361_3605E112'), { prev = false, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return
    end
    btn = me:dialog(npc, text('SCRIPT_NPC_361_79B1C5C8'), { prev = false, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return
    end
    btn = me:dialog(npc, text('SCRIPT_NPC_361_6FEF722A'),
        { prev = false, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return
    end
    btn = me:dialog(npc, text('SCRIPT_NPC_361_C83F7648', text('MAP_NAME_10953')),
        { prev = false, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return
    end
    if me:mkitem("동지창고열쇠", 1) == nil then
        me:dialog(npc, text('SCRIPT_NPC_361_B58696A7', id2item(12461):name()), { prev = false, next = false })
        return
    end
    me:message(text('SCRIPT_NPC_361_9FB0030C', id2item(12461):name()), MESSAGE_TYPE.STATE)
end

local function run_chilseok(me, npc)
    local sel, list_btn = me:list(npc, text('SCRIPT_NPC_361_8E26176C'), {
        text('SCRIPT_NPC_361_27E65DFC'),
        text('SCRIPT_NPC_361_50D5BCA6'),
    }, { prev = false })
    if list_btn == DIALOG_RESULT.QUIT or sel == nil then
        return
    end

    if sel == 1 then
        local btn = me:dialog(npc, text('SCRIPT_NPC_361_69E9590B'), { prev = false, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        btn = me:dialog(npc, text('SCRIPT_NPC_361_F8CFBF38'), { prev = false, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        btn = me:dialog(npc,
            text('SCRIPT_NPC_361_B7DD0C5E', id2mob(1351):name(), text('MAP_NAME_10957'), id2mob(60007):name()),
            { prev = false, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        btn = me:dialog(npc, text('SCRIPT_NPC_361_CEAA4824', id2mob(1351):name()),
            { prev = false, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        me:dialog(npc, text('SCRIPT_NPC_361_977F29FE', text('MAP_NAME_10954')), { prev = false, next = false })
        return
    end

    if sel == 2 then
        local btn = me:dialog(npc, text('SCRIPT_NPC_361_9948E53A'), { prev = false, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        local cook_sel, cook_btn = me:list(npc, text('SCRIPT_NPC_361_F4B21AAC'), {
            text('SCRIPT_NPC_361_994BB307', id2item(12439):name()),
            text('SCRIPT_NPC_361_1FA84BF5'),
        }, { prev = false })
        if cook_btn == DIALOG_RESULT.QUIT or cook_sel == nil then
            return
        end

        if cook_sel == 1 then
            if not me:has_items("식용호박", 1) then
                me:dialog(npc, text('SCRIPT_NPC_361_EB5ABB55', id2item(12411):name(), id2item(12439):name()), { prev = false, next = false })
                return
            end
            btn = me:dialog(npc, text('SCRIPT_NPC_361_A7218A51', id2item(12411):name(), id2item(12439):name()), { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            local code = me:exchange({ ['item'] = { ["식용호박"] = 1 } },
                { ['item'] = { ["호박부침"] = 1 } }
            )
            if code == enum.exchange_result.LACK_COST then
                me:dialog(npc, text('SCRIPT_NPC_361_EB5ABB55', id2item(12411):name(), id2item(12439):name()), { prev = false, next = false })
                return
            end
            if code == enum.exchange_result.LACK_CAPACITY then
                me:dialog(npc, text('SCRIPT_NPC_361_1AE7A49E', id2item(12439):name()), { prev = false, next = false })
                return
            end
            me:dialog(npc, text('SCRIPT_NPC_361_006F171F', id2item(12439):name()), { prev = false, next = false })
            return
        end

        if cook_sel == 2 then
            if not me:has_items("잉어", 1) then
                me:dialog(npc, text('SCRIPT_NPC_361_7F9B0B15', id2item(12438):name()), { prev = false, next = false })
                return
            end
            btn = me:dialog(npc, text('SCRIPT_NPC_361_012ADB4A'), { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            btn = me:dialog(npc, text('SCRIPT_NPC_361_7DEE68C0'), { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            btn = me:dialog(npc, text('SCRIPT_NPC_361_09750A04'), { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            local code = me:exchange({ ['item'] = { ["잉어"] = 1 } },
                { ['item'] = { ["잉어구이"] = 1 } }
            )
            if code == enum.exchange_result.LACK_COST then
                me:dialog(npc, text('SCRIPT_NPC_361_7F9B0B15', id2item(12438):name()), { prev = false, next = false })
                return
            end
            if code == enum.exchange_result.LACK_CAPACITY then
                me:dialog(npc, text('SCRIPT_NPC_361_B58696A7', id2item(12438):name()), { prev = false, next = false })
                return
            end
            me:dialog(npc, text('SCRIPT_NPC_361_C2C6ADE8'), { prev = false, next = false })
        end
    end
end

local function run_kimjang(me, npc)
    -- yeondailyy screenshots: list prompt + 칠석이벤트 → salt dialog
    local sel, list_btn = me:list(npc, text('SCRIPT_LIB_CLAN_NPC_4F604C01'), {
        text('SCRIPT_NPC_361_B7B9608A'),
        text('SCRIPT_NPC_361_54702B2B'),
    }, { prev = false })
    if list_btn == DIALOG_RESULT.QUIT or sel == nil then
        return
    end

    if sel ~= 1 then
        return
    end

    if me:has_items("소금", 1) then
        return
    end

    local btn = me:dialog(npc, text('SCRIPT_NPC_361_1F245FD4'), { prev = false, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return
    end

    me:mkitem("소금", 1)
end

return {
    on_click = function(me, npc)
        local button = me:dialog(npc, text('SCRIPT_NPC_361_85FACB52', id2npc(361):name()), { prev = false, next = false })
        if button == DIALOG_RESULT.QUIT then
            return
        end

        if festival.is('김장') then
            run_kimjang(me, npc)
        elseif festival.is('동지') then
            run_dongji(me, npc)
        elseif festival.is('칠석') then
            run_chilseok(me, npc)
        elseif festival.is('중화절') then
            run_junghwa(me, npc)
        else
            me:dialog(npc, text('SCRIPT_NPC_119_C2CE1EEB'), { prev = false, next = false })
        end
    end
}
