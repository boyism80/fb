-- npc: 금원왕
local quest = require('lib.quest')
local enum = require('lib.enum')
local function do_sub8_start(me, npc)
    ::NPC_470_0008::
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
    ::NPC_470_0009::
    sel, btn = me:list(npc, text('SCRIPT_NPC_463_85F5CE11'), { text('SCRIPT_NPC_463_0CB4F10A'), text('SCRIPT_NPC_463_14FE532B') }, { prev = true })
    if btn == DIALOG_RESULT.PREV then
        goto NPC_470_0008
    end
    if btn == DIALOG_RESULT.QUIT then
        return true
    end
    if sel ~= 1 then
        me:dialog(npc, text('SCRIPT_NPC_463_2A58BA5B'), { prev = false, next = false })
        return true
    end
    ::NPC_470_0010::
    local b = me:dialog(npc, text('SCRIPT_NPC_470_236F813D'), { prev = true, next = true })
    if b == DIALOG_RESULT.QUIT then
        return false
    end
    if b == DIALOG_RESULT.PREV then
        goto NPC_470_0009
    end
    ::NPC_470_0011::
    b = me:dialog(npc, text('SCRIPT_NPC_470_5295B0B6'), { prev = true, next = true })
    if b == DIALOG_RESULT.QUIT then
        return false
    end
    if b == DIALOG_RESULT.PREV then
        goto NPC_470_0010
    end
    b = me:dialog(npc, text('SCRIPT_NPC_470_B9FC3460'), { prev = false, next = true })
    if b == DIALOG_RESULT.QUIT then
        return false
    end
    local q8 = me:quest(quest.QUEST_SKULL_NECKLACE_8)
    if q8 == nil then
        q8 = me:start_quest(quest.QUEST_SKULL_NECKLACE_8)
        if q8 == nil then
            return true
        end
    end
    if q8 then
        q8:step(1)
    end
    return true
end

local function do_sub8_turnin(me, npc)
    if not me:has_items("두목의증표", 1) then
        me:dialog(npc, text('SCRIPT_NPC_470_C873B135'), { prev = false, next = false })
        return true
    end
    ::NPC_470_0020::
    local b = me:dialog(npc, text('SCRIPT_NPC_470_5B0EDBBC'), { prev = false, next = true })
    if b == DIALOG_RESULT.QUIT then
        return false
    end
    b = me:dialog(npc, text('SCRIPT_NPC_470_59743995'), { prev = false, next = true })
    if b == DIALOG_RESULT.QUIT then
        return false
    end
    local code = me:exchange({ ['item'] = { ["두목의증표"] = 1 } },
        { ['item'] = { ["사각방패"] = 1 } }
    )
    if code == enum.exchange_result.LACK_COST then
        me:dialog(npc, text('SCRIPT_NPC_463_11DE086F'), { prev = false, next = false })
        return true
    elseif code == enum.exchange_result.LACK_CAPACITY then
        me:dialog(npc, text('SCRIPT_NPC_470_51EBE817', id2item(1019):name()), { prev = false, next = false })
        return true
    end
    local q8 = me:quest(quest.QUEST_SKULL_NECKLACE_8)
    if q8 then
        q8:step(2)
    end
    return true
end

return {
    on_click = function(me, npc)
        local q8 = me:quest(quest.QUEST_SKULL_NECKLACE_8)

        if q8 == nil or q8:step() == 0 then
            if do_sub8_start(me, npc) then
                return
            end
            return
        end

        if q8:step() == 1 then
            if do_sub8_turnin(me, npc) then
                return
            end
            return
        end

        local main_q = me:quest(quest.QUEST_SKULL_NECKLACE)
        if main_q then
            local s = main_q:step()
            if s == 16 then
                ::NPC_470_0030::
                local b = me:dialog(npc, text('SCRIPT_NPC_470_621042D4', id2npc(474):name()), { prev = false, next = true })
                if b == DIALOG_RESULT.QUIT then
                    return
                end
                ::NPC_470_0031::
                b = me:dialog(npc, text('SCRIPT_NPC_470_D249DD98'),
                    { prev = true, next = true })
                if b == DIALOG_RESULT.QUIT then
                    return
                end
                if b == DIALOG_RESULT.PREV then
                    goto NPC_470_0030
                end
                b = me:dialog(npc, text('SCRIPT_NPC_470_4C030026'),
                    { prev = false, next = true })
                if b == DIALOG_RESULT.QUIT then
                    return
                end
                main_q:step(17)
                return
            end
            if s == 17 then
                me:dialog(npc, text('SCRIPT_NPC_470_E156A5E7', id2npc(474):name()), { prev = false, next = false })
                return
            end
            if s == 18 then
                if not me:has_items("철도", 3) or not me:has_items("사각방패", 3) then
                    me:dialog(npc, text('SCRIPT_NPC_470_2A7F8944', id2item(1019):name()), { prev = false, next = false })
                    return
                end
                ::NPC_470_0040::
                local b = me:dialog(npc, text('SCRIPT_NPC_470_FD5CABB4'),
                    { prev = false, next = true })
                if b == DIALOG_RESULT.QUIT then
                    return
                end
                b = me:dialog(npc, text('SCRIPT_NPC_470_787CFD09', id2npc(474):name()),
                    { prev = false, next = true })
                if b == DIALOG_RESULT.QUIT then
                    return
                end
                if not me:rmitem({ ["철도"] = 3, ["사각방패"] = 3 }, ITEM_DELETE_TYPE.GIVE) then
                    me:dialog(npc, text('SCRIPT_NPC_463_11DE086F'), { prev = false, next = false })
                    return
                end
                main_q:step(19)
                return
            end
            if s == 19 then
                me:dialog(npc, text('SCRIPT_NPC_470_B0C86673', id2npc(474):name()), { prev = false, next = false })
                return
            end
            if s == 31 then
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
                main_q:step(32)
                return
            end
        end

        me:dialog(npc, text('SCRIPT_NPC_119_C2CE1EEB'), { prev = false, next = false })
    end
}
