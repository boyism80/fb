-- npc: 박영나한
local BAEKYEOL_PRICE = 100000
local SEONPUNG_PRICE = 200000

local function has_spell(me, spell_name)
    for _, spell in pairs(me:spells() or {}) do
        if spell:model():named(spell_name) then
            return true
        end
    end
    return false
end

return {
    on_click = function(me, npc)
        ::NPC_384_0001::
        local whirlwind_kick_name = id2spell(119):name()
        local btn = me:dialog(npc, text('SCRIPT_NPC_384_13D4F098', whirlwind_kick_name), { prev = false, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        ::NPC_384_0002::
        btn = me:dialog(npc, text('SCRIPT_NPC_384_94BC8D88', text('MAP_NAME_12187')), { prev = true, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        if btn == DIALOG_RESULT.PREV then
            goto NPC_384_0001
        end
        ::NPC_384_0003::
        btn = me:dialog(npc, text('SCRIPT_NPC_384_5700D9B2', id2npc(154):name()),
            { prev = true, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        if btn == DIALOG_RESULT.PREV then
            goto NPC_384_0002
        end
        ::NPC_384_0004::
        btn = me:dialog(npc, text('SCRIPT_NPC_384_3165C13E', id2npc(154):name(), text('MAP_NAME_12187')),
            { prev = true, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        if btn == DIALOG_RESULT.PREV then
            goto NPC_384_0003
        end

        ::NPC_384_0005::
        local sel, list_btn = me:list(npc, text('SCRIPT_NPC_384_59D83A1C'), { text('SCRIPT_NPC_384_1A9B0474'), text('SCRIPT_NPC_384_7494D63E', whirlwind_kick_name) },
            { prev = true })
        if list_btn == DIALOG_RESULT.QUIT then
            return
        end
        if list_btn == DIALOG_RESULT.PREV then
            goto NPC_384_0004
        end

        if sel == 1 then
            ::NPC_384_0006::
            btn = me:dialog(npc, text('SCRIPT_NPC_384_51D4CFC9'),
                { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            ::NPC_384_0007::
            local sel2, list_btn2 = me:list(npc, text('SCRIPT_NPC_384_5E7C485B'), { text('SCRIPT_NPC_384_CE59194B'), text('SCRIPT_NPC_384_E967DC4E') }, { prev = true })
            if list_btn2 == DIALOG_RESULT.QUIT then
                return
            end
            if list_btn2 == DIALOG_RESULT.PREV then
                goto NPC_384_0006
            end
            if sel2 == 1 then
                if has_spell(me, "백열장") == false then
                    me:dialog(npc, text('SCRIPT_NPC_384_0B46FB90'), { prev = false, next = false })
                    return
                end
                if me:consume({ money = BAEKYEOL_PRICE }) ~= true then
                    me:dialog(npc, text('SCRIPT_NPC_384_AE92ECAC'), { prev = false, next = false })
                    return
                end
                me:rmspell("백열장")
                btn = me:dialog(npc, text('SCRIPT_NPC_384_A48736D3'), { prev = false, next = true })
                if btn == DIALOG_RESULT.QUIT then
                    return
                end
                me:dialog(npc, text('SCRIPT_NPC_384_C36A38B1', id2npc(154):name()), { prev = false, next = false })
            end
            return
        end

        if sel == 2 then
            ::NPC_384_0008::
            btn = me:dialog(npc, text('SCRIPT_NPC_384_9FE23708', whirlwind_kick_name, whirlwind_kick_name),
                { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            ::NPC_384_0009::
            local sel2, list_btn2 = me:list(npc, text('SCRIPT_NPC_384_5E7C485B'), { text('SCRIPT_NPC_384_CE59194B'), text('SCRIPT_NPC_384_E967DC4E') }, { prev = true })
            if list_btn2 == DIALOG_RESULT.QUIT then
                return
            end
            if list_btn2 == DIALOG_RESULT.PREV then
                goto NPC_384_0008
            end
            if sel2 == 1 then
                if has_spell(me, "선풍각") == false then
                    me:dialog(npc, text('SCRIPT_NPC_384_5BB80511', whirlwind_kick_name), { prev = false, next = false })
                    return
                end
                if me:consume({ money = SEONPUNG_PRICE }) ~= true then
                    me:dialog(npc, text('SCRIPT_NPC_384_AE92ECAC'), { prev = false, next = false })
                    return
                end
                me:rmspell("선풍각")
                btn = me:dialog(npc, text('SCRIPT_NPC_384_CF67D5B0', whirlwind_kick_name), { prev = false, next = true })
                if btn == DIALOG_RESULT.QUIT then
                    return
                end
                me:dialog(npc, text('SCRIPT_NPC_384_C36A38B1', id2npc(154):name()), { prev = false, next = false })
            end
            return
        end
    end
}
