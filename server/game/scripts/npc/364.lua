-- npc: 혜방스님
local enum = require('lib.enum')
local function yeondeung_list()
    local opts = {}
    -- sel=1: 연등 -> 연등1; sel=2..31: 연등(n) -> 연등(n+1); sel=32: cancel
    opts[1] = "연등 2개를 연등1로 교환 해 주세요."
    for i = 1, 30 do
        opts[i + 1] = text('SCRIPT_NPC_364_806AAF28', i, i + 1)
    end
    opts[32] = "아뇨 됐습니다..."
    return opts
end

return {
    on_click = function(me, npc)
        ::NPC_364_0001::
        local btn = me:dialog(npc, text('SCRIPT_NPC_364_8D97F2CA'), { prev = false, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end

        local opts = yeondeung_list()
        ::NPC_364_0002::
        local sel, list_btn = me:list(npc, text('SCRIPT_NPC_364_A828FDDB'), opts, { prev = true })
        if list_btn == DIALOG_RESULT.QUIT then
            return
        end
        if list_btn == DIALOG_RESULT.PREV then
            goto NPC_364_0001
        end
        if sel == nil then
            return
        end

        if sel == 32 then
            me:dialog(npc, text('SCRIPT_NPC_364_0E8CCC46'), { prev = false, next = false })
            return
        end

        local source_name, target_name
        if sel == 1 then
            source_name = "연등"
            target_name = "연등1"
        else
            source_name = "연등" .. (sel - 1)
            target_name = "연등" .. sel
        end

        local code = me:exchange({ ['item'] = { [source_name] = 2 } },
            { ['item'] = { [target_name] = 1 } }
        )
        if code == enum.exchange_result.LACK_COST then
            me:dialog(npc, text('SCRIPT_NPC_364_B3D635B0'), { prev = false, next = false })
            return
        end
        if code == enum.exchange_result.LACK_CAPACITY then
            me:dialog(npc, text('SCRIPT_NPC_364_BD7C8F46'), { prev = false, next = false })
            return
        end
        me:dialog(npc, text('SCRIPT_NPC_364_0F7F502C'), { prev = false, next = false })
    end
}
