-- npc: 안도
local quest = require('lib.quest')

local BURY_COUNT = 5
local TALISMAN = '귀신퇴치부적'

local function held_talismans(me)
    local count = 0
    for _, item in pairs(me:items(TALISMAN)) do
        count = count + item:count()
    end
    return count
end

local function regrant_talismans(me, npc, q)
    local missing = BURY_COUNT - q:progress() - held_talismans(me)
    if missing <= 0 then
        return false
    end
    if me:mkitem(TALISMAN, missing) == nil then
        me:dialog(npc, text('SCRIPT_NPC_181_E974898D'), { prev = false, next = false })
        return true
    end
    me:dialog(npc, text('SCRIPT_NPC_181_C95DA4BD'), { prev = false, next = false })
    return true
end

return {
    on_click = function(me, npc)
        local ACHIEVEMENT_GHOST = 29
        local q = me:quest(quest.QUEST_GHOST)
        local btn, sel

        if q == nil then
            ::NPC_181_0001::
            btn = me:dialog(npc, text('SCRIPT_NPC_181_A3B9E6E1'),
                { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            ::NPC_181_0002::
            btn = me:dialog(npc, text('SCRIPT_NPC_181_F1F3D347'), { prev = true, next = true })
            if btn == DIALOG_RESULT.PREV then
                goto NPC_181_0001
            end
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            ::NPC_181_0003::
            sel = me:list(npc, text('SCRIPT_NPC_181_9CCAFE28'),
                { text('SCRIPT_NPC_181_6A0BB324'), text('SCRIPT_NPC_181_AC8E6EAE') })
            if sel == nil or sel ~= 1 then
                if sel == 2 then
                    me:dialog(npc, text('SCRIPT_NPC_181_2340FE26'), { prev = false, next = false })
                end
                return
            end
            ::NPC_181_0004::
            btn = me:dialog(npc, text('SCRIPT_NPC_181_33BD501B'), { prev = true, next = true })
            if btn == DIALOG_RESULT.PREV then
                goto NPC_181_0003
            end
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            btn = me:dialog(npc, text('SCRIPT_NPC_181_84B3F6D0'),
                { prev = true, next = true })
            if btn == DIALOG_RESULT.PREV then
                goto NPC_181_0004
            end
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            if me:mkitem(TALISMAN, BURY_COUNT) == nil then
                me:dialog(npc, text('SCRIPT_NPC_181_E974898D'), { prev = false, next = false })
                return
            end
            local q = me:start_quest(quest.QUEST_GHOST)
            if q == nil then
                me:dialog(npc, text('SCRIPT_LIB_QUEST_C6060FF7'), { prev = false, next = false })
                return
            end
            q:step(1)
            q:progress(0)
            me:push_achievement(ACHIEVEMENT_GHOST, text('SCRIPT_NPC_181_3CCFD907'), 7, 6)
            return
        end

        if q:completed() then
            me:dialog(npc, text('SCRIPT_NPC_181_3CC665D9'), { prev = false, next = false })
            return
        end

        if q:step() == 1 then
            if q:progress() < BURY_COUNT then
                if regrant_talismans(me, npc, q) then
                    return
                end
                me:dialog(npc, text('SCRIPT_NPC_181_A12F879A'), { prev = false, next = false })
                return
            end
            ::NPC_181_0006::
            btn = me:dialog(npc, text('SCRIPT_NPC_181_78840CD1'), { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            ::NPC_181_0007::
            btn = me:dialog(npc, text('SCRIPT_NPC_181_59D9DB7D'),
                { prev = true, next = true })
            if btn == DIALOG_RESULT.PREV then
                goto NPC_181_0006
            end
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            ::NPC_181_0008::
            sel = me:list(npc, text('SCRIPT_NPC_181_B00F9F94'), { text('SCRIPT_NPC_181_BA022A5C'), text('SCRIPT_NPC_181_7C032021') })
            if sel == nil or sel ~= 1 then
                if sel == 2 then
                    me:dialog(npc, text('SCRIPT_NPC_181_B00F9F94'), { prev = false, next = false })
                end
                return
            end
            ::NPC_181_0009::
            btn = me:dialog(npc, text('SCRIPT_NPC_181_87155181'), { prev = true, next = true })
            if btn == DIALOG_RESULT.PREV then
                goto NPC_181_0008
            end
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            btn = me:dialog(npc,
                text('SCRIPT_NPC_181_6A6DC0F4'),
                { prev = true, next = true })
            if btn == DIALOG_RESULT.PREV then
                goto NPC_181_0009
            end
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            q:step(2)
            return
        end

        if q:step() == 2 then
            me:dialog(npc, text('SCRIPT_NPC_181_7F8F7E10'), { prev = false, next = false })
            return
        end

        if q:step() == 3 then
            if q:progress() < BURY_COUNT then
                if regrant_talismans(me, npc, q) then
                    return
                end
                me:dialog(npc, text('SCRIPT_NPC_181_D3ADDC24'), { prev = false, next = false })
                return
            end
            ::NPC_181_0011::
            btn = me:dialog(npc, text('SCRIPT_NPC_181_604FC548'), { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            ::NPC_181_0012::
            btn = me:dialog(npc, text('SCRIPT_NPC_181_89BDEEC9'), { prev = true, next = true })
            if btn == DIALOG_RESULT.PREV then
                goto NPC_181_0011
            end
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            ::NPC_181_0013::
            btn = me:dialog(npc,
                text('SCRIPT_NPC_181_C489CC93'),
                { prev = true, next = true })
            if btn == DIALOG_RESULT.PREV then
                goto NPC_181_0012
            end
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            btn = me:dialog(npc, text('SCRIPT_NPC_181_3BF966E3'), { prev = true, next = true })
            if btn == DIALOG_RESULT.PREV then
                goto NPC_181_0013
            end
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            if me:mkitem('명석부', 1) == nil then
                me:dialog(npc, text('SCRIPT_NPC_181_5E49A0C5', id2item(2144):name()), { prev = false, next = false })
                return
            end
            q:complete()
            me:push_achievement(ACHIEVEMENT_GHOST, text('SCRIPT_NPC_181_6ECCD4F0'), 7, 6)
            return
        end
    end
}
