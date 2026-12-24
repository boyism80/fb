-- npc: 철수나한
local enum = require('lib.enum')

return {
    on_click = function(me, npc)
        local has_spell = (me:spell("금강퇴") ~= nil)

        local function run_welcome_and_list()
            local msg
            if has_spell then
                msg = text('SCRIPT_NPC_251_43899058', id2spell(113):name(), id2spell(113):name(), text('MAP_NAME_12187'), text('MAP_NAME_12187'))
            else
                msg = text('SCRIPT_NPC_251_8D508BE1', text('MAP_NAME_12187'), text('MAP_NAME_12187'), id2spell(113):name())
            end
            local button = me:dialog(npc, msg, { prev = false, next = true, wide = true })
            if button == DIALOG_RESULT.QUIT then
                return nil, true
            end
            local sel, btn = me:list(npc, text('SCRIPT_NPC_251_620A8FDD'), {
                text('SCRIPT_NPC_251_3D1E94A8', id2spell(113):name()),
                text('SCRIPT_NPC_251_116F1A5B', id2spell(113):name()),
                text('SCRIPT_NPC_251_7390F0AD', id2spell(113):name()),
            }, { prev = false, wide = true })
            if btn == DIALOG_RESULT.QUIT then
                return nil, true
            end
            return sel, false
        end

        local sel, quit = run_welcome_and_list()
        if quit then
            return
        end

        if sel == 1 then
            if has_spell then
                local d = me:dialog(npc, text('SCRIPT_NPC_251_3C347733', id2spell(113):name(), id2spell(113):name()),
                    { prev = false, next = false })
                if d == DIALOG_RESULT.QUIT then
                    return
                end
                return
            end
            local sel2, btn2 = me:list(npc, text('SCRIPT_NPC_251_5547BBFF', id2spell(113):name()), {
                text('SCRIPT_NPC_251_FDECBBD0'),
                text('SCRIPT_NPC_251_537A8E96'),
            }, { prev = false })
            if btn2 == DIALOG_RESULT.QUIT then
                return
            end
            if sel2 == 2 then
                me:dialog(npc, text('SCRIPT_NPC_251_7B69B41B'), { prev = false, next = false })
                return
            end
            local d = me:dialog(npc, text('SCRIPT_NPC_251_3EE51837'), { prev = false, next = true })
            if d == DIALOG_RESULT.QUIT then
                return
            end
            local code = me:exchange({ ['money'] = 50000 }, { ['spell'] = { "금강퇴" } })
            if code == enum.exchange_result.LACK_CAPACITY then
                me:dialog(npc, text('SCRIPT_LIB_CASTLE_NPC_0171BD4A'), { prev = false, next = false })
                return
            elseif code == enum.exchange_result.LACK_COST then
                me:dialog(npc, text('SCRIPT_NPC_251_546AB069'), { prev = false, next = false })
                return
            end
            d = me:dialog(npc, text('SCRIPT_NPC_251_1D4625D8'), { prev = false, next = true })
            if d == DIALOG_RESULT.QUIT then
                return
            end
            me:dialog(npc, text('SCRIPT_NPC_251_EA734261', id2spell(113):name(), id2spell(113):name()),
                { prev = false, next = false })
            return
        end

        if sel == 2 then
            if not has_spell then
                me:dialog(npc, text('SCRIPT_NPC_251_C2FFF6AD', id2spell(113):name()), { prev = false, next = false })
                return
            end
            local btn = me:dialog(npc, text('SCRIPT_NPC_251_D70169DB', id2spell(113):name()),
                { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            local d = me:dialog(npc, text('SCRIPT_NPC_251_8443D631', id2spell(113):name()), { prev = false, next = false })
            if d == DIALOG_RESULT.QUIT then
                return
            end
            return
        end

        if sel == 3 then
            local info = {
                text('SCRIPT_NPC_251_5920274D', id2spell(113):name()),
                text('SCRIPT_NPC_251_F84E0A58'),
                text('SCRIPT_NPC_251_C2F91C41', id2spell(113):name(), id2spell(113):name()),
                text('SCRIPT_NPC_251_0A15CB3A', id2spell(113):name()),
                text('SCRIPT_NPC_251_B46AC0A0', id2spell(113):name()),
                text('SCRIPT_NPC_251_50A31CAA', id2spell(113):name()),
                text('SCRIPT_NPC_251_1E0D2411'),
            }
            local i = 1
            while i >= 1 and i <= #info do
                local prev = (i > 1)
                local next = (i < #info)
                local button = me:dialog(npc, info[i], { prev = prev, next = next, wide = true })
                if button == DIALOG_RESULT.QUIT then
                    return
                end
                if button == DIALOG_RESULT.PREV and i > 1 then
                    i = i - 1
                else
                    i = i + 1
                end
            end
            return
        end
    end
}
