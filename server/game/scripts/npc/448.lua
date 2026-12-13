-- npc: 직도
local MAP_ID_CLASS_HUB = 11004
local MAP_ID_WARRIOR = 11005
local MAP_ID_ROGUE = 11006
local MAP_ID_MAGE = 11007
local MAP_ID_TAOIST = 11008

local WARP_BY_NATION = {
    [NATION.GOGURYEO] = {
        { 22, 49, 37 },
        { 22, 22, 187 },
        { 22, 169, 62 },
        { 22, 185, 182 },
    },
    [NATION.BUYEO] = {
        { 14, 27, 26 },
        { 14, 22, 89 },
        { 14, 127, 36 },
        { 14, 97, 101 },
    },
}

local function do_warp(me, nation, class_index)
    local data = WARP_BY_NATION[nation] or WARP_BY_NATION[NATION.BUYEO]
    local t = data[class_index]
    if not t then
        return
    end
    local map = id2map(t[1])
    if map then
        me:map(map, t[2], t[3])
    end
end

return {
    on_click = function(me, npc)
        local m = me:map()
        if m == nil then
            return
        end
        local map_id = m:model() and m:model():id() or 0

        if map_id == MAP_ID_CLASS_HUB then
            local btn = me:dialog(npc, text('SCRIPT_NPC_448_315BFF40', me:name()),
                { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            btn = me:dialog(npc, text('SCRIPT_NPC_448_7EC5AB23', text('MAP_NAME_11004')),
                { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            btn = me:dialog(npc, text('SCRIPT_NPC_448_75F8CE4A'), { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            btn = me:dialog(npc, text('SCRIPT_NPC_448_F8CF7FC9'),
                { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            btn = me:dialog(npc, text('SCRIPT_NPC_448_A261BCFE'),
                { prev = false, next = false })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            return
        end

        if map_id == MAP_ID_WARRIOR then
            local btn = me:dialog(npc, text('SCRIPT_NPC_448_C0B5CA4D'), { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            btn = me:dialog(npc, text('SCRIPT_NPC_448_F0F2714C'), { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            btn = me:dialog(npc, text('SCRIPT_NPC_448_D542B24A'), { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            btn = me:dialog(npc, text('SCRIPT_NPC_448_B70759C5'),
                { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            local sel, list_btn = me:list(npc, text('SCRIPT_NPC_448_6113D6E8', text('MAP_NAME_32')),
                { text('SCRIPT_NPC_448_39D0D9CB', text('MAP_NAME_32')), text('SCRIPT_NPC_448_A9543963') }, { prev = false })
            if list_btn == DIALOG_RESULT.QUIT then
                return
            end
            if sel == 1 then
                do_warp(me, me:nation(), 1)
            else
                me:dialog(npc, text('SCRIPT_NPC_448_1C6E56D9'), { prev = false, next = false })
            end
            return
        end

        if map_id == MAP_ID_ROGUE then
            local btn = me:dialog(npc, text('SCRIPT_NPC_448_7BDFD8F4'), { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            btn = me:dialog(npc, text('SCRIPT_NPC_448_EA0E0745'), { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            btn = me:dialog(npc, text('SCRIPT_NPC_448_D5C4C756'),
                { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            btn = me:dialog(npc, text('SCRIPT_NPC_448_C6EFAE17'),
                { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            local sel, list_btn = me:list(npc, text('SCRIPT_NPC_448_6113D6E8', text('MAP_NAME_34')),
                { text('SCRIPT_NPC_448_39D0D9CB', text('MAP_NAME_34')), text('SCRIPT_NPC_448_A9543963') }, { prev = false })
            if list_btn == DIALOG_RESULT.QUIT then
                return
            end
            if sel == 1 then
                do_warp(me, me:nation(), 2)
            else
                me:dialog(npc, text('SCRIPT_NPC_448_1C6E56D9'), { prev = false, next = false })
            end
            return
        end

        if map_id == MAP_ID_MAGE then
            local btn = me:dialog(npc, text('SCRIPT_NPC_448_E16030BC'), { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            btn = me:dialog(npc, text('SCRIPT_NPC_448_A83AE28B'), { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            btn = me:dialog(npc, text('SCRIPT_NPC_448_7CFF3A52', id2spell(3043):name()),
                { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            btn = me:dialog(npc, text('SCRIPT_NPC_448_0ACBCA44'), { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            btn = me:dialog(npc, text('SCRIPT_NPC_448_7F91FE20'),
                { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            local sel, list_btn = me:list(npc, text('SCRIPT_NPC_448_3B6928E7'),
                { text('SCRIPT_NPC_448_B9282C03'), text('SCRIPT_NPC_448_A9543963') }, { prev = false })
            if list_btn == DIALOG_RESULT.QUIT then
                return
            end
            if sel == 1 then
                do_warp(me, me:nation(), 3)
            else
                me:dialog(npc, text('SCRIPT_NPC_448_1C6E56D9'), { prev = false, next = false })
            end
            return
        end

        if map_id == MAP_ID_TAOIST then
            local btn = me:dialog(npc, text('SCRIPT_NPC_448_7F71DA2F'), { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            btn = me:dialog(npc, text('SCRIPT_NPC_448_E34D9C72'),
                { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            btn = me:dialog(npc, text('SCRIPT_NPC_448_73AB0C3A', id2spell(4009):name()), { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            btn = me:dialog(npc, text('SCRIPT_NPC_448_F0DD163B'),
                { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            btn = me:dialog(npc, text('SCRIPT_NPC_448_7E3A81A6'), { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            btn = me:dialog(npc, text('SCRIPT_NPC_448_AFAAA6BF'), { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            local sel, list_btn = me:list(npc, text('SCRIPT_NPC_448_6113D6E8', text('MAP_NAME_38')),
                { text('SCRIPT_NPC_448_39D0D9CB', text('MAP_NAME_38')), text('SCRIPT_NPC_448_A9543963') }, { prev = false })
            if list_btn == DIALOG_RESULT.QUIT then
                return
            end
            if sel == 1 then
                do_warp(me, me:nation(), 4)
            else
                me:dialog(npc, text('SCRIPT_NPC_448_1C6E56D9'), { prev = false, next = false })
            end
            return
        end

        me:dialog(npc, text('SCRIPT_NPC_119_C2CE1EEB'), { prev = false, next = false })
    end
}
