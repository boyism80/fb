-- npc: 철수나한
local enum = require('lib.enum')

return {
    on_click = function(me, npc)
        local has_spell = (me:spell("금강퇴") ~= nil)

        local function run_welcome_and_list()
            local msg
            if has_spell then
                msg = "잘왔소. 금강퇴는 바로 앞의 적에게 강력한 완력으로 치명타를 입히는 무공이오.\n\n단 금강퇴를 전수받기 위해서는 소림사에 십만전을 시주해야 하오. 돈은 소림사의 발전을 위해 쓰여진다오."
            else
                msg = "소림사에 오신걸 환영하오. 난 소림십팔나한중의 한명인 철수나한이오. 소림사의 무공중에서도 십팔나한의 무공은 최고라 할 수 있소.\n\n그중에 나의 특기인 금강퇴는 완력을 사용하는 무공으로는 최고라오"
            end
            local button = me:dialog(npc, msg, { prev = false, next = true })
            if button == DIALOG_RESULT.QUIT then
                return nil, true
            end
            local sel, btn = me:list(npc, text('SCRIPT_NPC_251_620A8FDD'), {
                text('SCRIPT_NPC_251_3A271C3D'),
                text('SCRIPT_NPC_251_3D7AC787'),
                text('SCRIPT_NPC_251_88E7E6E9'),
            }, { prev = false })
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
                local d = me:dialog(npc, text('SCRIPT_NPC_251_8CCB28E0'),
                    { prev = false, next = false })
                if d == DIALOG_RESULT.QUIT then
                    return
                end
                return
            end
            local sel2, btn2 = me:list(npc, text('SCRIPT_NPC_251_8D2379C8'), {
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
            me:dialog(npc, text('SCRIPT_NPC_251_48BCF79B'),
                { prev = false, next = false })
            return
        end

        if sel == 2 then
            if not has_spell then
                me:dialog(npc, text('SCRIPT_NPC_251_1EFBFC11'), { prev = false, next = false })
                return
            end
            local btn = me:dialog(npc, text('SCRIPT_NPC_251_C4417FED'),
                { prev = false, next = true })
            if btn == DIALOG_RESULT.QUIT then
                return
            end
            local d = me:dialog(npc, text('SCRIPT_NPC_251_8D603073'), { prev = false, next = false })
            if d == DIALOG_RESULT.QUIT then
                return
            end
            return
        end

        if sel == 3 then
            local info = {
                text('SCRIPT_NPC_251_9883FD12'),
                text('SCRIPT_NPC_251_F84E0A58'),
                text('SCRIPT_NPC_251_E89624BE'),
                text('SCRIPT_NPC_251_A2B2BF73'),
                text('SCRIPT_NPC_251_45867954'),
                text('SCRIPT_NPC_251_EAEE2D95'),
                text('SCRIPT_NPC_251_1E0D2411'),
            }
            local i = 1
            while i >= 1 and i <= #info do
                local prev = (i > 1)
                local next = (i < #info)
                local button = me:dialog(npc, info[i], { prev = prev, next = next })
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
