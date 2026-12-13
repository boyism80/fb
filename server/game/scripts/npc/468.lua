-- npc: 성원왕
local quest = require('lib.quest')
local enum = require('lib.enum')
local function do_sub6_start(me, npc)
    ::NPC_468_0001::
    local sel, btn = me:list(npc, text('SCRIPT_NPC_463_B50887B4'), { text('SCRIPT_NPC_463_EDA067AF'), text('SCRIPT_NPC_463_39CB9FF7'), text('SCRIPT_NPC_463_7D066E2F') },
        { prev = false })
    if btn == DIALOG_RESULT.QUIT then
        return false
    end
    if sel == 1 then
        me:dialog(npc, text('SCRIPT_NPC_463_00364A74'), { prev = false, next = false })
        return true
    end
    if sel == 2 then
        me:dialog(npc, text('SCRIPT_NPC_463_53A4C430'), { prev = false, next = false })
        return true
    end
    sel, btn = me:list(npc, text('SCRIPT_NPC_463_85F5CE11'), { text('SCRIPT_NPC_463_0CB4F10A'), text('SCRIPT_NPC_463_14FE532B') }, { prev = true })
    if btn == DIALOG_RESULT.PREV then
        goto NPC_468_0001
    end
    if btn == DIALOG_RESULT.QUIT then
        return true
    end
    if sel ~= 1 then
        me:dialog(npc, text('SCRIPT_NPC_463_2A58BA5B'), { prev = false, next = false })
        return true
    end
    local b = me:dialog(npc, text('SCRIPT_NPC_468_FEE05980'), { prev = true, next = true })
    if b == DIALOG_RESULT.PREV or b == DIALOG_RESULT.QUIT then
        return false
    end
    b = me:dialog(npc, text('SCRIPT_NPC_468_E1C42F34'), { prev = true, next = true })
    if b == DIALOG_RESULT.PREV or b == DIALOG_RESULT.QUIT then
        return false
    end
    b = me:dialog(npc, text('SCRIPT_NPC_468_37E214A0'), { prev = true, next = true })
    if b == DIALOG_RESULT.PREV or b == DIALOG_RESULT.QUIT then
        return false
    end
    local q6 = me:quest(quest.QUEST_SKULL_NECKLACE_6)
    if q6 == nil then
        q6 = me:start_quest(quest.QUEST_SKULL_NECKLACE_6)
        if q6 == nil then
            return true
        end
    end
    if q6 then
        q6:step(1)
    end
    return true
end

local function do_sub6_turnin(me, npc)
    if not me:has_items("호박", 80) then
        me:dialog(npc, text('SCRIPT_NPC_468_64F069E7'), { prev = false, next = false })
        return true
    end
    local b = me:dialog(npc, text('SCRIPT_NPC_468_3D88669D'), { prev = false, next = true })
    if b == DIALOG_RESULT.QUIT then
        return false
    end
    b = me:dialog(npc, text('SCRIPT_NPC_468_C1E6BD59'), { prev = true, next = true })
    if b == DIALOG_RESULT.PREV or b == DIALOG_RESULT.QUIT then
        return false
    end
    local code = me:exchange({ ['item'] = { ["호박"] = 80 } },
        { ['item'] = { ["바다거북의알"] = 1 } }
    )
    if code == enum.exchange_result.LACK_COST then
        me:dialog(npc, text('SCRIPT_NPC_463_11DE086F'), { prev = false, next = false })
        return true
    end
    if code == enum.exchange_result.LACK_CAPACITY then
        me:dialog(npc, text('SCRIPT_NPC_468_9EA56727', id2item(3073):name()), { prev = false, next = false })
        return true
    end
    local q6 = me:quest(quest.QUEST_SKULL_NECKLACE_6)
    if q6 then
        q6:step(2)
    end
    return true
end

return {
    on_click = function(me, npc)
        local q6 = me:quest(quest.QUEST_SKULL_NECKLACE_6)

        if q6 == nil or q6:step() == 0 then
            if do_sub6_start(me, npc) then
                return
            end
            return
        end

        if q6:step() == 1 then
            if do_sub6_turnin(me, npc) then
                return
            end
            return
        end

        local main_q = me:quest(quest.QUEST_SKULL_NECKLACE)
        if main_q then
            local s = main_q:step()
            if s == 20 then
                local b = me:dialog(npc, text('SCRIPT_NPC_468_186C1B7A', id2npc(474):name()), { prev = false, next = true })
                if b == DIALOG_RESULT.QUIT then
                    return
                end
                b = me:dialog(npc, text('SCRIPT_NPC_468_8A92930E'), { prev = true, next = true })
                if b == DIALOG_RESULT.PREV or b == DIALOG_RESULT.QUIT then
                    return
                end
                b = me:dialog(npc, text('SCRIPT_NPC_468_D49BB476'), { prev = true, next = true })
                if b == DIALOG_RESULT.PREV or b == DIALOG_RESULT.QUIT then
                    return
                end
                main_q:step(21)
                return
            end
            if s == 21 then
                me:dialog(npc, text('SCRIPT_NPC_468_702E06B9', id2npc(474):name()), { prev = false, next = false })
                return
            end
            if s == 30 then
                if not me:has_items("마른갈대", 1) then
                    me:dialog(npc, text('SCRIPT_NPC_463_85631015', id2item(14005):name()), { prev = false, next = false })
                    return
                end
                local b = me:dialog(npc, text('SCRIPT_NPC_463_ABAC38D9'), { prev = false, next = true })
                if b == DIALOG_RESULT.QUIT then
                    return
                end
                if not me:rmitem("마른갈대", 1, ITEM_DELETE_TYPE.GIVE) then
                    me:dialog(npc, text('SCRIPT_NPC_463_11DE086F'), { prev = false, next = false })
                    return
                end
                main_q:step(31)
                return
            end
        end

        me:dialog(npc, text('SCRIPT_NPC_119_C2CE1EEB'), { prev = false, next = false })
    end
}
