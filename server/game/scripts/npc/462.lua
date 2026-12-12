-- npc: 흉노토벌장군
local WARP_OPTIONS = {
    { 2601, 38, 28 },
    { 2621, 30, 38 },
    { 2641, 30, 38 },
    { 2661, 28, 2 },
    { 2681, 28, 2 },
}

return {
    on_click = function(me, npc)
        ::NPC_462_0000::
        local button = me:dialog(npc, text('SCRIPT_NPC_462_B712335F'),
            { prev = false, next = true })
        if button == DIALOG_RESULT.QUIT then
            return
        end

        ::NPC_462_0001::
        button = me:dialog(npc, text('SCRIPT_NPC_462_188276A8'), { prev = true, next = true })
        if button == DIALOG_RESULT.QUIT then
            return
        end
        if button == DIALOG_RESULT.PREV then
            goto NPC_462_0000
        end

        local sel, list_btn = me:list(npc, text('SCRIPT_NPC_462_46D14ABB'), {
            text('SCRIPT_NPC_462_DEA09024'),
            text('SCRIPT_NPC_462_74099055'),
            text('SCRIPT_NPC_462_375D35E3'),
            text('SCRIPT_NPC_462_39D0D640'),
            text('SCRIPT_NPC_462_5D855935'),
        }, { prev = false })
        if list_btn == DIALOG_RESULT.QUIT or sel < 1 or sel > 5 then
            return
        end

        local opt = WARP_OPTIONS[sel]
        local map = id2map(opt[1])
        if map == nil then
            return
        end
        me:map(map, opt[2], opt[3])
    end
}
