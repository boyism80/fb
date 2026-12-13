-- npc: 열쇠교환상

local enum = require('lib.enum')

local EXCHANGES = {
    { key = '보물열쇠1', item = '현철장갑' },
    { key = '보물열쇠2', item = '속삭임팔찌' },
    { key = '보물열쇠3', item = '진마반지' },
    { key = '보물열쇠4', item = '선류' },
}

return {
    on_click = function(me, npc)
        ::NPC_214_0001::
        local sel = me:list(npc, text('SCRIPT_NPC_214_F5BF133B'), { text('SCRIPT_NPC_214_0F4E918B'), text('SCRIPT_NPC_214_772B870A') },
            { prev = false })
        if sel == nil then
            return
        end

        if sel == 2 then
            me:dialog(npc, text('SCRIPT_NPC_214_4C6AA474'), { prev = false, next = false })
            return
        end

        if sel ~= 1 then
            return
        end

        local btn = me:dialog(npc, text('SCRIPT_NPC_214_1DF4A2F2'), { prev = false, next = false })
        if btn == DIALOG_RESULT.QUIT then
            return
        end

        local key_options = {}
        for i = 1, 4 do
            key_options[i] = text('SCRIPT_NPC_209_8AA4FD58', name2item(EXCHANGES[i].key):name())
        end
        local key_opt = me:list(npc, text('SCRIPT_NPC_214_E2086CA8'), key_options, { prev = false })
        if key_opt == nil then
            return
        end

        local ex = EXCHANGES[key_opt]
        local code = me:exchange({ ['item'] = { [ex.key] = 1 } },
            { ['item'] = { [ex.item] = 1 } }
        )
        if code == enum.exchange_result.LACK_COST then
            me:dialog(npc, text('SCRIPT_NPC_214_83D7FCF8', name2item(ex.key):name()), { prev = false, next = false })
            return
        end
        if code == enum.exchange_result.LACK_CAPACITY then
            me:dialog(npc, text('SCRIPT_LIB_NPC_27BC3EB6', name2item(ex.item):name()), { prev = false, next = false })
            return
        end
        me:dialog(npc,
            text('SCRIPT_NPC_214_452F34B7', name2item(ex.key):name(), name2item(ex.item):name()),
            { prev = false, next = false })
    end
}
