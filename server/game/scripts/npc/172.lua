-- npc: 금고주인
local quest = require('lib.quest')
local enum = require('lib.enum')

local ACHIEVEMENT_ACCEPT = 27
local ACHIEVEMENT_DONE = 27
local ITEM_OLD_SAFE = '낡은금고'
local ITEM_OLD_ENVELOPE = '낡은봉투'
local ITEM_OLD_LETTER = '낡은연애편지'
local ITEM_BLACK_DAGGER = '흑장단검'
local CURSE_BUFF_SEC = 1250

local function run_intro_and_accept(me, npc)
    local btn
    ::NPC_172_0001::
    btn = me:dialog(npc, text('SCRIPT_NPC_172_AE908576'), { prev = false, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return
    end
    ::NPC_172_0002::
    local sel, btn = me:list(npc, text('SCRIPT_NPC_172_BD08EC88'), { text('SCRIPT_NPC_172_C86F3C9E'), text('SCRIPT_NPC_172_1DD59538') }, { prev = true })
    if btn == DIALOG_RESULT.QUIT then
        return
    end
    if btn == DIALOG_RESULT.PREV then
        goto NPC_172_0001
    end
    if sel == nil or sel ~= 1 then
        return
    end
    ::NPC_172_0003::
    btn = me:dialog(npc, text('SCRIPT_NPC_172_511BF028'),
        { prev = false, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return
    end
    ::NPC_172_0004::
    sel, btn = me:list(npc, text('SCRIPT_NPC_172_00973D7F'), { text('SCRIPT_NPC_172_8C8546ED'), text('SCRIPT_NPC_172_23CCA0DB') }, { prev = true })
    if btn == DIALOG_RESULT.QUIT then
        return
    end
    if btn == DIALOG_RESULT.PREV then
        goto NPC_172_0003
    end
    if sel == nil or sel ~= 1 then
        return
    end
    ::NPC_172_0005::
    btn = me:dialog(npc, text('SCRIPT_NPC_172_E8C3809E'), { prev = false, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return
    end
    ::NPC_172_0006::
    btn = me:dialog(npc, '..............', { prev = true, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return
    end
    if btn == DIALOG_RESULT.PREV then
        goto NPC_172_0005
    end
    ::NPC_172_0007::
    sel, btn = me:list(npc, text('SCRIPT_NPC_172_492EEA42'), { text('SCRIPT_NPC_172_E606B069'), text('SCRIPT_NPC_172_408D95DF') }, { prev = true })
    if btn == DIALOG_RESULT.QUIT then
        return
    end
    if btn == DIALOG_RESULT.PREV then
        goto NPC_172_0006
    end
    if sel == nil or sel ~= 1 then
        return
    end
    ::NPC_172_0008::
    btn = me:dialog(npc, text('SCRIPT_NPC_172_0AEF6104'), { prev = false, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return
    end
    ::NPC_172_0009::
    btn = me:dialog(npc, text('SCRIPT_NPC_172_C99DC22D'), { prev = true, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return
    end
    if btn == DIALOG_RESULT.PREV then
        goto NPC_172_0008
    end
    ::NPC_172_0010::
    sel, btn = me:list(npc, text('SCRIPT_NPC_172_76E51F93'),
        { text('SCRIPT_NPC_172_4C06AC36'), text('SCRIPT_NPC_172_9A11F841') }, { prev = true })
    if btn == DIALOG_RESULT.QUIT then
        return
    end
    if btn == DIALOG_RESULT.PREV then
        goto NPC_172_0009
    end
    if sel == nil or sel ~= 1 then
        return
    end
    ::NPC_172_0011::
    btn = me:dialog(npc, text('SCRIPT_NPC_172_5B688E45'), { prev = false, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return
    end
    btn = me:dialog(npc, text('SCRIPT_NPC_172_6A21542B'), { prev = false, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return
    end

    if me:mkitem(ITEM_OLD_SAFE, 1) == nil then
        me:dialog(npc, text('SCRIPT_NPC_172_9226DBDF', id2item(20097):name()), { prev = false, next = false })
        return
    end

    local q = me:start_quest(quest.QUEST_STRONGBOX)
    if q == nil then
        return
    end
    q:step(1)
    me:push_achievement(ACHIEVEMENT_ACCEPT, text('SCRIPT_NPC_172_5DF4753C', id2npc(172):name()), 7, 1)
end

local function run_turn_in(me, npc)
    local code = me:exchange({ ['item'] = { [ITEM_OLD_ENVELOPE] = 1 } },
        { ['item'] = { [ITEM_BLACK_DAGGER] = 1 } }
    )
    if code == enum.exchange_result.OK then
        local q = me:quest(quest.QUEST_STRONGBOX)
        if q then
            q:complete()
        end
        me:push_achievement(ACHIEVEMENT_DONE, text('SCRIPT_NPC_172_1A4EC9BD', id2npc(172):name()), 6, 1)
        me:dialog(npc, text('SCRIPT_NPC_172_E7C2B05C', id2item(103):name()),
            { prev = false, next = false })
        return
    end
    if code == enum.exchange_result.LACK_CAPACITY then
        me:dialog(npc, text('SCRIPT_NPC_172_A610E2C4', id2item(103):name()), { prev = false, next = false })
        return
    end
    if me:has_items(ITEM_OLD_LETTER, 1) then
        local sel, btn = me:list(npc, text('SCRIPT_NPC_172_4ECCC9D4'), { text('SCRIPT_NPC_172_B1154B0A'), text('SCRIPT_NPC_172_279D3D49') }, { prev = false })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        if sel == nil then
            return
        end

        if sel == 1 then
            local btn = me:dialog(npc, text('SCRIPT_NPC_172_F7431710'),
                { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            if not me:rmitem(ITEM_OLD_LETTER, 1, ITEM_DELETE_TYPE.GIVE) then
                return
            end
            me:buff('금고주인의저주', CURSE_BUFF_SEC)
            local q = me:quest(quest.QUEST_STRONGBOX)
            if q then
                q:step(2)
            end
        elseif sel == 2 then
            me:dialog(npc, text('SCRIPT_NPC_172_0A4E88FF'), { prev = false, next = false })
        end
        return
    end
    if me:has_items(ITEM_OLD_SAFE, 1) == false then
        if me:mkitem(ITEM_OLD_SAFE, 1) == nil then
            me:dialog(npc, text('SCRIPT_NPC_172_9226DBDF', id2item(20097):name()), { prev = false, next = false })
        else
            me:dialog(npc, text('SCRIPT_NPC_172_BB6E8BF1'), { prev = false, next = false })
        end
        return
    end
    me:dialog(npc, text('SCRIPT_NPC_172_AE975278'), { prev = false, next = false })
end

local function run_cursed_forgiveness(me, npc)
    local q = me:quest(quest.QUEST_STRONGBOX)
    if q == nil then
        return
    end
    local btn = me:dialog(npc, '.....', { prev = false, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return
    end
    local sel, btn = me:list(npc, text('SCRIPT_NPC_172_D238467B'),
        { '......', text('SCRIPT_NPC_172_0552DDCC') }, { prev = false })
    if btn == DIALOG_RESULT.QUIT then
        return
    end
    if sel == nil then
        return
    end

    local btn
    ::NPC_172_0016::
    btn = me:dialog(npc, text('SCRIPT_NPC_172_941BD478'), { prev = false, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return
    end
    ::NPC_172_0017::
    btn = me:dialog(npc, text('SCRIPT_NPC_172_3BB6CEF4'),
        { prev = true, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return
    end
    if btn == DIALOG_RESULT.PREV then
        goto NPC_172_0016
    end
    ::NPC_172_0018::
    sel, btn = me:list(npc, text('SCRIPT_NPC_172_4A3857D3'),
        { text('SCRIPT_NPC_172_E7D5FAB6'), text('SCRIPT_NPC_172_97908E50') }, { prev = true })
    if btn == DIALOG_RESULT.QUIT then
        return
    end
    if btn == DIALOG_RESULT.PREV then
        goto NPC_172_0017
    end
    if sel == nil or sel ~= 1 then
        me:dialog(npc, text('SCRIPT_NPC_172_9D3ED4C5'), { prev = false, next = false })
        return
    end

    if me:mkitem(ITEM_BLACK_DAGGER, 1) == nil then
        me:dialog(npc, text('SCRIPT_NPC_172_A610E2C4', id2item(103):name()), { prev = false, next = false })
        return
    end
    q:complete()
    me:push_achievement(ACHIEVEMENT_DONE, text('SCRIPT_NPC_172_1A4EC9BD', id2npc(172):name()), 6, 1)
    ::NPC_172_0019::
    btn = me:dialog(npc, text('SCRIPT_NPC_172_721D4456', id2item(103):name()), { prev = false, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return
    end
    ::NPC_172_0020::
    btn = me:dialog(npc, text('SCRIPT_NPC_172_27D24121'), { prev = true, next = false })
    if btn == DIALOG_RESULT.PREV then
        goto NPC_172_0019
    end
end

return {
    on_click = function(me, npc)
        local q = me:quest(quest.QUEST_STRONGBOX)
        if q == nil then
            run_intro_and_accept(me, npc)
            return
        end
        if q:completed() then
            me:dialog(npc, text('SCRIPT_NPC_172_ACA33D06'), { prev = false, next = false })
            return
        end
        if q:step() == 1 then
            run_turn_in(me, npc)
            return
        end
        if q:step() == 2 then
            run_cursed_forgiveness(me, npc)
        end
    end
}
