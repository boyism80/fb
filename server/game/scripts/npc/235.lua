-- npc: 복건성태자
local quest = require('lib.quest')
local enum = require('lib.enum')

local function bokgeon_sell_doll(me, npc)
    local q = me:quest(quest.QUEST_SELL_DOLL)

    if q == nil then
        if not me:has_items('청자다람쥐인형', 1) then
            me:dialog(npc, text('SCRIPT_NPC_235_AB160EF1'), { prev = false, next = false })
            return
        end
        ::NPC_235_0008::
        local btn = me:dialog(npc, text('SCRIPT_NPC_235_F27AB834'), { prev = false, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        ::NPC_235_0009::
        local sel, btn = me:list(npc, text('SCRIPT_NPC_235_963BBD6E'), { text('SCRIPT_NPC_235_04B11FF2'), text('SCRIPT_NPC_235_D31E5385') }, { prev = true })
        if btn == DIALOG_RESULT.PREV then
            goto NPC_235_0008
        end
        if sel == nil or sel ~= 1 then
            return
        end
        ::NPC_235_0010::
        btn = me:dialog(npc, text('SCRIPT_NPC_235_32F2F2B1'), { prev = true, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        if btn == DIALOG_RESULT.PREV then
            goto NPC_235_0009
        end
        btn = me:dialog(npc, text('SCRIPT_NPC_235_85E6CA72'), { prev = false, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        local code = me:exchange({ ['item'] = { ['청자다람쥐인형'] = 1 } },
            { ['money'] = 100000 }
        )
        if code == enum.exchange_result.LACK_COST then
            me:dialog(npc, text('SCRIPT_NPC_235_CD858F46'), { prev = false, next = false })
            return
        end
        if code == enum.exchange_result.LACK_CAPACITY then
            me:dialog(npc, text('SCRIPT_NPC_159_6629806A'), { prev = false, next = false })
            return
        end
        q = me:start_quest(quest.QUEST_SELL_DOLL)
        if q == nil then
            me:dialog(npc, text('SCRIPT_LIB_QUEST_C6060FF7'), { prev = false, next = false })
            return
        end
        q:complete()
        return
    end

    me:dialog(npc, text('SCRIPT_NPC_235_85E6CA72'), { prev = false, next = false })
end

local function bokgeon_find_toys(me, npc)
    local q = me:quest(quest.QUEST_FIND_TOYS)

    if q == nil then
        ::NPC_235_0020::
        local btn = me:dialog(npc, text('SCRIPT_NPC_235_2AE332F9'), { prev = false, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        local sel, btn = me:list(npc, text('SCRIPT_NPC_235_D1D74E35'), { text('SCRIPT_NPC_235_85596162'), text('SCRIPT_NPC_235_EB08220C') },
            { prev = true })
        if btn == DIALOG_RESULT.PREV then
            goto NPC_235_0020
        end
        if sel == nil or sel ~= 1 then
            return
        end
        ::NPC_235_0018::
        btn = me:dialog(npc, text('SCRIPT_NPC_235_5EAB1FEA'), { prev = false, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        ::NPC_235_0019::
        sel, btn = me:list(npc, text('SCRIPT_NPC_235_E70561E4'),
            { '장난감은 내가 찾아 줄 테니 여기서 기다리렴.', '그래, 열심히 찾으렴' }, { prev = true })
        if btn == DIALOG_RESULT.PREV then
            goto NPC_235_0018
        end
        if sel == nil or sel ~= 1 then
            return
        end
        ::NPC_235_0021::
        btn = me:dialog(npc, text('SCRIPT_NPC_235_E54CE630'),
            { prev = true, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        if btn == DIALOG_RESULT.PREV then
            goto NPC_235_0019
        end
        ::NPC_235_0022::
        btn = me:dialog(npc, text('SCRIPT_NPC_235_3D9EAF64'),
            { prev = true, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        if btn == DIALOG_RESULT.PREV then
            goto NPC_235_0021
        end
        btn = me:dialog(npc, text('SCRIPT_NPC_235_85AB7D0B'), { prev = false, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        q = me:start_quest(quest.QUEST_FIND_TOYS)
        if q == nil then
            me:dialog(npc, text('SCRIPT_LIB_QUEST_C6060FF7'), { prev = false, next = false })
            return
        end
        me:push_achievement(37, text('SCRIPT_NPC_235_CCAB0A72'), 7, 1)
        return
    end

    if q:completed() then
        me:dialog(npc, text('SCRIPT_NPC_235_56AB1CE0'), { prev = false, next = false })
        return
    end

    local materials = { ['상아주사위'] = 1, ['오색폭죽'] = 1, ['청옥팽이'] = 1 }
    if me:has_items(materials) then
        ::NPC_235_0030::
        local btn = me:dialog(npc, text('SCRIPT_NPC_235_0BBD5671'), { prev = false, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        btn = me:dialog(npc, text('SCRIPT_NPC_235_CB20DE6D'),
            { prev = false, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        local code = me:exchange({ ['item'] = materials },
            { ['item'] = { ['팔과탕'] = 10 } }
        )
        if code == enum.exchange_result.LACK_COST then
            me:dialog(npc, text('SCRIPT_NPC_235_0EC3EDDE'), { prev = false, next = false })
            return
        end
        if code == enum.exchange_result.LACK_CAPACITY then
            me:dialog(npc, text('SCRIPT_NPC_235_86292ADD'), { prev = false, next = false })
            return
        end
        q:complete()
        me:erase_achievement(37)
        return
    else
        me:dialog(npc, text('SCRIPT_NPC_235_79D104E3'), { prev = false, next = false })
    end
end

return {
    on_click = function(me, npc)
        local q = me:quest(quest.QUEST_PAMASPIRI)
        if q and q:step() == 3 and not q:completed() and not me:has_items("꿀사탕", 1) then
            if me:mkitem("꿀사탕", 1) == nil then
                me:dialog(npc, text('SCRIPT_NPC_235_E44C598C'), { prev = false, next = false })
                return
            end
            me:dialog(npc, text('SCRIPT_NPC_235_8F0CB3ED'), { prev = false, next = false })
            return
        end
        if q and q:step() == 2 and not q:completed() then
            ::NPC_235_0001::
            local sel, btn = me:list(npc, text('SCRIPT_NPC_235_6D5E53C9'), { text('SCRIPT_NPC_235_6069FEAA'), text('SCRIPT_NPC_235_82C2E96E') },
                { prev = false })
            if btn == DIALOG_RESULT.QUIT or sel ~= 1 then
                return
            end

            ::NPC_235_0002::
            local button = me:dialog(npc, text('SCRIPT_NPC_235_A9BDCAE3'), { prev = true, next = true })
            if button == DIALOG_RESULT.QUIT then
                return
            end
            if button == DIALOG_RESULT.PREV then
                goto NPC_235_0001
            end

            if me:mkitem("꿀사탕", 1) == nil then
                me:dialog(npc, text('SCRIPT_NPC_235_E44C598C'), { prev = false, next = false })
                return
            end
            q:step(3)
            me:push_achievement(48, text('SCRIPT_NPC_235_5DF9B96E'), 7, 1)
            me:dialog(npc, text('SCRIPT_NPC_235_610A4059'), { prev = false, next = false })
            return
        end

        local sel = me:list(npc, text('SCRIPT_NPC_235_BE93897A'), {
            text('SCRIPT_NPC_235_FA98225B'),
            text('SCRIPT_NPC_235_62E7F5B3')
        })
        if sel == nil then
            return
        end
        if sel == 1 then
            bokgeon_sell_doll(me, npc)
            return
        end
        if sel == 2 then
            bokgeon_find_toys(me, npc)
            return
        end
    end
}
