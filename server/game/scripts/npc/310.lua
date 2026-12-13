-- npc: 오엑스도우미
local npc = require('lib.npc')
local enum = require('lib.enum')

local function run_ox_admin(me, ch)
    if not me:has_items('아무나OX주최토큰', 1) then
        return me:dialog(ch, text('SCRIPT_NPC_310_6FFB080F', id2item(12374):name()), { prev = false, next = false })
    end

    local sub_sel, sub_btn = me:list(ch, text('SCRIPT_NPC_310_05CA9BC1'), {
        text('SCRIPT_NPC_310_E60BE87B'),
        text('SCRIPT_NPC_310_AAD244DD'),
        text('SCRIPT_NPC_310_FA5CFC58'),
    }, { prev = false })
    if sub_btn == DIALOG_RESULT.QUIT then
        return DIALOG_RESULT.NEXT
    end

    if sub_sel == 1 then
        local m = me:map()
        m:block(7, 13, false)
        m:block(21, 13, false)
        return me:dialog(ch, text('SCRIPT_NPC_310_DDDE37F1'), { prev = false, next = false })
    elseif sub_sel == 2 then
        local m = me:map()
        m:block(7, 13, true)
        m:block(21, 13, true)
        return me:dialog(ch, text('SCRIPT_NPC_310_8690DC08'), { prev = false, next = false })
    end

    local raw = me:input(ch, text('SCRIPT_NPC_310_47703DB1'),
        { top = text('SCRIPT_NPC_310_4AB1F873'), bottom = text('SCRIPT_LIB_NPC_D6951045'), maxlen = 6, prev = false })
    if raw == DIALOG_RESULT.QUIT then
        return nil
    end
    if raw == nil or raw == '' then
        return me:dialog(ch, text('SCRIPT_NPC_310_E28B48E4'), { prev = false, next = false })
    end

    local target = name2ch(raw, me)
    if target == nil then
        return me:dialog(ch, text('SCRIPT_NPC_310_F53893CF'), { prev = false, next = false })
    end
    if me:map() ~= target:map() then
        return me:dialog(ch, text('SCRIPT_NPC_310_E50A5275'), { prev = false, next = false })
    end

    local btn = me:dialog(ch, text('SCRIPT_NPC_310_CE01C044', raw), { prev = false, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return nil
    end

    local exit_map = id2map(14)
    if exit_map then
        target:map(exit_map, 75, 140)
    end
    return DIALOG_RESULT.NEXT
end

return {
    on_click = function(me, npc_obj)
        npc.shop(me, npc_obj, {
            greeting = text('SCRIPT_NPC_310_FF3AFDB8'),
            menu = {
                { npc.label_buy(), function(me, ch)
                    return npc.show_sell_menu(me, ch)
                end },
                { text('SCRIPT_NPC_310_744620AF'), function(me, ch)
                    return run_ox_admin(me, ch)
                end },
                { text('SCRIPT_NPC_310_6C7DBA6F'), function(me, ch)
                    local code = me:exchange({ ['item'] = { ['도깨비방망이'] = 1 } },
                        { ['item'] = { ['아무나OX주최토큰'] = 1 } }
                    )
                    if code == enum.exchange_result.LACK_COST then
                        return me:dialog(ch, text('SCRIPT_NPC_310_8A752F1E', id2item(37):name()), { prev = false, next = false })
                    end
                    if code == enum.exchange_result.LACK_CAPACITY then
                        return me:dialog(ch, text('SCRIPT_NPC_310_27BC3EB6', id2item(12374):name()), { prev = false, next = false })
                    end
                    return me:dialog(ch, text('SCRIPT_NPC_310_0BB6C27E', id2item(37):name(), id2item(12374):name()), { prev = false, next = false })
                end },
            },
        })
    end
}
