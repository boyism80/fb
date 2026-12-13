-- npc: 토원왕
local quest = require('lib.quest')
local enum = require('lib.enum')
local function do_sub2_receive_letter(me, npc)
    if not me:has_items("원숭이편지", 1) then
        return false
    end
    local b = me:dialog(npc, text('SCRIPT_NPC_465_BBAB9994', id2npc(464):name()), { prev = false, next = true })
    if b == DIALOG_RESULT.QUIT then
        return false
    end
    b = me:dialog(npc, text('SCRIPT_NPC_465_241A762C'), { prev = true, next = true })
    if b == DIALOG_RESULT.PREV or b == DIALOG_RESULT.QUIT then
        return false
    end
    b = me:dialog(npc, text('SCRIPT_NPC_465_2C9F1F29', id2npc(464):name()), { prev = true, next = true })
    if b == DIALOG_RESULT.PREV or b == DIALOG_RESULT.QUIT then
        return false
    end
    if not me:rmitem("원숭이편지", 1, ITEM_DELETE_TYPE.GIVE) then
        me:dialog(npc, text('SCRIPT_NPC_463_11DE086F'), { prev = false, next = false })
        return true
    end
    local q2 = me:quest(quest.QUEST_SKULL_NECKLACE_2)
    if q2 then
        q2:step(2)
    end
    return true
end

local function do_sub3_start(me, npc)
    local sel, btn = me:list(npc, text('SCRIPT_NPC_465_716AC855'), { text('SCRIPT_NPC_465_1BA26DF1') }, { prev = false })
    if btn == DIALOG_RESULT.QUIT or sel ~= 1 then
        return false
    end
    local b = me:dialog(npc, text('SCRIPT_NPC_465_17D09B79'), { prev = true, next = true })
    if b == DIALOG_RESULT.PREV or b == DIALOG_RESULT.QUIT then
        return false
    end
    b = me:dialog(npc, text('SCRIPT_NPC_465_D0087C08'), { prev = true, next = true })
    if b == DIALOG_RESULT.PREV or b == DIALOG_RESULT.QUIT then
        return false
    end
    b = me:dialog(npc, text('SCRIPT_NPC_465_63D3C17E'), { prev = true, next = true })
    if b == DIALOG_RESULT.PREV or b == DIALOG_RESULT.QUIT then
        return false
    end
    local q3 = me:quest(quest.QUEST_SKULL_NECKLACE_3)
    if q3 == nil then
        q3 = me:start_quest(quest.QUEST_SKULL_NECKLACE_3)
        if q3 == nil then
            return true
        end
    end
    if q3 then
        q3:step(1)
    end
    return true
end

local function do_sub3_turnin(me, npc)
    if not me:has_items("좌황활력환", 1) then
        me:dialog(npc, text('SCRIPT_NPC_465_1A1AC00D'), { prev = false, next = false })
        return true
    end
    local b = me:dialog(npc, text('SCRIPT_NPC_465_0B416F34'), { prev = false, next = true })
    if b == DIALOG_RESULT.QUIT then
        return false
    end
    b = me:dialog(npc, text('SCRIPT_NPC_465_B383878B'), { prev = true, next = true })
    if b == DIALOG_RESULT.PREV or b == DIALOG_RESULT.QUIT then
        return false
    end
    local code = me:exchange({ ['item'] = { ["좌황활력환"] = 1 } },
        { ['item'] = { ["과일나라"] = 1 } }
    )
    if code == enum.exchange_result.LACK_COST then
        me:dialog(npc, text('SCRIPT_NPC_463_11DE086F'), { prev = false, next = false })
        return true
    elseif code == enum.exchange_result.LACK_CAPACITY then
        me:dialog(npc, text('SCRIPT_NPC_465_51EBE817', id2item(10029):name()), { prev = false, next = false })
        return true
    end
    local q3 = me:quest(quest.QUEST_SKULL_NECKLACE_3)
    if q3 then
        q3:step(3)
    end
    return true
end

return {
    on_click = function(me, npc)
        local q2 = me:quest(quest.QUEST_SKULL_NECKLACE_2)
        local q3 = me:quest(quest.QUEST_SKULL_NECKLACE_3)

        if q2 and q2:step() == 1 then
            if do_sub2_receive_letter(me, npc) then
                return
            end
        end

        if q3 == nil or q3:step() == 0 then
            if do_sub3_start(me, npc) then
                return
            end
            return
        end

        if q3:step() == 1 then
            me:dialog(npc, text('SCRIPT_NPC_465_62FB3109'), { prev = false, next = false })
            return
        end

        if q3:step() == 2 then
            if do_sub3_turnin(me, npc) then
                return
            end
            return
        end

        local main_q = me:quest(quest.QUEST_SKULL_NECKLACE)
        if main_q then
            local s = main_q:step()
            if s == 2 then
                ::NPC_465_0001::
                local b = me:dialog(npc, text('SCRIPT_NPC_465_0536F421', id2npc(474):name()),
                    { prev = false, next = true })
                if b == DIALOG_RESULT.QUIT then
                    return
                end
                ::NPC_465_0002::
                b = me:dialog(npc, text('SCRIPT_NPC_465_6F1D9381', id2item(12092):name()), { prev = true, next = true })
                if b == DIALOG_RESULT.QUIT then
                    return
                end
                if b == DIALOG_RESULT.PREV then
                    goto NPC_465_0001
                end
                main_q:step(3)
                return
            end
            if s == 3 then
                me:dialog(npc, text('SCRIPT_NPC_465_5C6D926F', id2npc(474):name()), { prev = false, next = false })
                return
            end
            if s == 28 then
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
                main_q:step(29)
                return
            end
        end

        me:dialog(npc, text('SCRIPT_NPC_119_C2CE1EEB'), { prev = false, next = false })
    end
}
