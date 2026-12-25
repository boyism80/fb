-- npc: 표신궁역사가
local quest = require('lib.quest')
local enum = require('lib.enum')

local function pyosin_story(me, npc)
    local ACHIEVEMENT_PYOSIN = 30
    local story_items = {
        { doc = '표신궁고문서1', diary = '대장군의일기1', money = 10000 },
        { doc = '표신궁고문서2', diary = '대장군의일기2', money = 20000 },
        { doc = '표신궁고문서3', diary = '대장군의일기3', money = 30000 },
        { doc = '표신궁고문서4', diary = '대장군의일기4', money = 40000 },
        { doc = '표신궁고문서5', diary = '대장군의일기5', money = 50000 },
        { doc = '표신궁고문서6', diary = '대장군의일기6', money = 60000 },
    }
    local q = me:quest(quest.QUEST_PYOSIN)
    local btn, sel

    if q == nil then
        ::NPC_250_0002::
        btn = me:dialog(npc, text('SCRIPT_NPC_185_55FD3979'), { prev = false, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        ::NPC_250_0003::
        sel = me:list(npc, text('SCRIPT_NPC_185_53516881'),
            { text('SCRIPT_NPC_185_A0D27DDA'), text('SCRIPT_NPC_185_11110A19') })
        if sel == nil then
            return
        end
        if sel == 2 then
            me:dialog(npc, text('SCRIPT_NPC_185_4B72DAF5'), { prev = false, next = false })
            return
        end
        if sel ~= 1 then
            return
        end
        ::NPC_250_0004::
        btn = me:dialog(npc,
            text('SCRIPT_NPC_185_484CCCA1'),
            { prev = false, next = true, wide = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        ::NPC_250_0005::
        btn = me:dialog(npc, text('SCRIPT_NPC_185_DD7B1D13'),
            { prev = true, next = true, wide = true })
        if btn == DIALOG_RESULT.PREV then
            goto NPC_250_0004
        end
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        ::NPC_250_0006::
        btn = me:dialog(npc,
            text('SCRIPT_NPC_185_069D18D7'),
            { prev = true, next = true, wide = true })
        if btn == DIALOG_RESULT.PREV then
            goto NPC_250_0005
        end
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        ::NPC_250_0007::
        sel = me:list(npc, text('SCRIPT_NPC_185_8605BA13'),
            { text('SCRIPT_NPC_185_DD973512'), text('SCRIPT_NPC_185_ABF07040') }, { wide = true })
        if sel == nil then
            return
        end
        if sel == 2 then
            me:dialog(npc, text('SCRIPT_NPC_185_ED1C7792'), { prev = false, next = false })
            return
        end
        if sel ~= 1 then
            return
        end
        ::NPC_250_0008::
        btn = me:dialog(npc,
            text('SCRIPT_NPC_185_AF2FC76E'),
            { prev = false, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        ::NPC_250_0009::
        btn = me:dialog(npc, text('SCRIPT_NPC_185_78260E7B'),
            { prev = true, next = true })
        if btn == DIALOG_RESULT.PREV then
            goto NPC_250_0008
        end
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        ::NPC_250_0010::
        sel = me:list(npc, text('SCRIPT_NPC_185_B60542CE'),
            { text('SCRIPT_NPC_185_B25E4FC0'), text('SCRIPT_NPC_185_22D39C14') })
        if sel == nil then
            return
        end
        if sel == 2 then
            me:dialog(npc, text('SCRIPT_NPC_185_443AD518'), { prev = false, next = false })
            return
        end
        if sel ~= 1 then
            return
        end
        ::NPC_250_0011::
        btn = me:dialog(npc, text('SCRIPT_NPC_185_22652E20'), { prev = false, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        ::NPC_250_0012::
        btn = me:dialog(npc, text('SCRIPT_NPC_185_AF532065'), { prev = false, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        q = me:start_quest(quest.QUEST_PYOSIN)
        if q == nil then
            me:dialog(npc, text('SCRIPT_LIB_QUEST_C6060FF7'), { prev = false, next = false })
            return
        end
        q:step(1)
        me:push_achievement(ACHIEVEMENT_PYOSIN, text('SCRIPT_NPC_185_EBA6F944', id2item(10195):name()), 7, 1)
        me:exchange({}, { money = 5000 })
        return
    end

    if q:completed() then
        me:dialog(npc, text('SCRIPT_NPC_185_5264D4DB'), { prev = false, next = false })
        return
    end

    local step = q:step()
    if step == 1 then
        ::NPC_250_0013::
        btn = me:dialog(npc, text('SCRIPT_NPC_185_F256EAC8'), { prev = false, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        ::NPC_250_0014::
        sel = me:list(npc, text('SCRIPT_NPC_185_8E8F1A1F'), { text('SCRIPT_NPC_185_C0F5F49F'), text('SCRIPT_NPC_185_EBCE0BC4') })
        if sel == nil then
            return
        end
        if sel == 2 then
            me:dialog(npc, text('SCRIPT_NPC_185_D1AE0B75'), { prev = false, next = false })
            return
        end
        if sel ~= 1 then
            return
        end
        if not me:has_items(story_items[1].doc, 1) then
            me:dialog(npc, text('SCRIPT_NPC_185_A34388E1'), { prev = false, next = false })
            return
        end
        ::NPC_250_0015::
        btn = me:dialog(npc,
            text('SCRIPT_NPC_185_AC6981F4'),
            { prev = false, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        ::NPC_250_0016::
        btn = me:dialog(npc,
            text('SCRIPT_NPC_185_9E4E57A1'),
            { prev = true, next = true })
        if btn == DIALOG_RESULT.PREV then
            goto NPC_250_0015
        end
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        ::NPC_250_0017::
        btn = me:dialog(npc, text('SCRIPT_NPC_185_374B3EAA'), { prev = true, next = true })
        if btn == DIALOG_RESULT.PREV then
            goto NPC_250_0016
        end
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        local code = me:exchange({ ['item'] = { [story_items[1].doc] = 1 } },
            { ['item'] = { [story_items[1].diary] = 1 }, ['money'] = story_items[1].money }
        )
        if code == enum.exchange_result.LACK_COST then
            me:dialog(npc, text('SCRIPT_NPC_185_A34388E1'), { prev = false, next = false })
            return
        end
        if code == enum.exchange_result.LACK_CAPACITY then
            me:dialog(npc, text('SCRIPT_NPC_185_27BC3EB6', id2item(10201):name()), { prev = false, next = false })
            return
        end
        q:step(2)
        ::NPC_250_0018::
        btn = me:dialog(npc,
            text('SCRIPT_NPC_185_AF2F9C94'),
            { prev = false, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        ::NPC_250_0019::
        btn = me:dialog(npc, text('SCRIPT_NPC_185_44B01683'),
            { prev = true, next = true })
        if btn == DIALOG_RESULT.PREV then
            goto NPC_250_0018
        end
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        ::NPC_250_0020::
        btn = me:dialog(npc,
            text('SCRIPT_NPC_185_E6AFC837'),
            { prev = true, next = false })
        if btn == DIALOG_RESULT.PREV then
            goto NPC_250_0019
        end
        return
    end

    if step == 2 then
        ::NPC_250_0021::
        btn = me:dialog(npc, text('SCRIPT_NPC_185_1E7B8EB7'),
            { prev = false, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        ::NPC_250_0022::
        btn = me:dialog(npc, text('SCRIPT_NPC_185_79AEF4E7'),
            { prev = true, next = true })
        if btn == DIALOG_RESULT.PREV then
            goto NPC_250_0021
        end
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        ::NPC_250_0023::
        btn = me:dialog(npc, text('SCRIPT_NPC_185_0A9ECB6B'),
            { prev = true, next = false })
        if btn == DIALOG_RESULT.PREV then
            goto NPC_250_0022
        end
        q:step(3)
        me:push_achievement(ACHIEVEMENT_PYOSIN, text('SCRIPT_NPC_185_FA9CC728', id2item(10196):name()), 7, 1)
        return
    end

    if step == 3 then
        if not me:has_items(story_items[2].doc, 1) then
            me:dialog(npc, text('SCRIPT_NPC_185_79E53FCE'), { prev = false, next = false })
            return
        end
        ::NPC_250_0024::
        btn = me:dialog(npc, text('SCRIPT_NPC_185_D7823D77'), { prev = false, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        ::NPC_250_0025::
        btn = me:dialog(npc, text('SCRIPT_NPC_185_A4CDE900'), { prev = true, next = true })
        if btn == DIALOG_RESULT.PREV then
            goto NPC_250_0024
        end
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        local code = me:exchange({ ['item'] = { [story_items[2].doc] = 1 } },
            { ['item'] = { [story_items[2].diary] = 1 }, ['money'] = story_items[2].money }
        )
        if code == enum.exchange_result.LACK_COST then
            me:dialog(npc, text('SCRIPT_NPC_185_93EEB26B'), { prev = false, next = false })
            return
        end
        if code == enum.exchange_result.LACK_CAPACITY then
            me:dialog(npc, text('SCRIPT_NPC_185_5E49A0C5', id2item(10202):name()), { prev = false, next = false })
            return
        end
        q:step(4)
        btn = me:dialog(npc, text('SCRIPT_NPC_185_3416E13E'),
            { prev = false, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        btn = me:dialog(npc, text('SCRIPT_NPC_185_CD28D4B9'), { prev = false, next = false })
        return
    end

    if step == 4 then
        btn = me:dialog(npc, text('SCRIPT_NPC_185_9F561928'), { prev = false, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        btn = me:dialog(npc, text('SCRIPT_NPC_185_FBA088E6', id2item(10197):name()), { prev = false, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        q:step(5)
        me:push_achievement(ACHIEVEMENT_PYOSIN, text('SCRIPT_NPC_185_EBA6F944', id2item(10197):name()), 7, 1)
        return
    end

    if step == 5 then
        if not me:has_items(story_items[3].doc, 1) then
            me:dialog(npc, text('SCRIPT_NPC_185_E2DE994B', id2item(10197):name()), { prev = false, next = false })
            return
        end
        ::NPC_250_0028::
        btn = me:dialog(npc, text('SCRIPT_NPC_185_7282AD3B'),
            { prev = false, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        ::NPC_250_0029::
        btn = me:dialog(npc, text('SCRIPT_NPC_185_58B7B8B7'), { prev = true, next = true })
        if btn == DIALOG_RESULT.PREV then
            goto NPC_250_0028
        end
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        ::NPC_250_0030::
        btn = me:dialog(npc, text('SCRIPT_NPC_185_C9A5B06F'), { prev = true, next = true })
        if btn == DIALOG_RESULT.PREV then
            goto NPC_250_0029
        end
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        local code = me:exchange({ ['item'] = { [story_items[3].doc] = 1 } },
            { ['item'] = { [story_items[3].diary] = 1 }, ['money'] = story_items[3].money }
        )
        if code == enum.exchange_result.LACK_COST then
            me:dialog(npc, text('SCRIPT_NPC_185_D759E85B'), { prev = false, next = false })
            return
        end
        if code == enum.exchange_result.LACK_CAPACITY then
            me:dialog(npc, text('SCRIPT_NPC_185_27BC3EB6', id2item(10203):name()), { prev = false, next = false })
            return
        end
        q:step(6)
        me:push_achievement(ACHIEVEMENT_PYOSIN, text('SCRIPT_NPC_185_FA9CC728', id2item(10198):name()), 7, 1)
        btn = me:dialog(npc,
            text('SCRIPT_NPC_185_FBD442C4'),
            { prev = false, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        btn = me:dialog(npc, text('SCRIPT_NPC_185_E58E9DCA'), { prev = false, next = false })
        return
    end

    if step == 6 then
        btn = me:dialog(npc, text('SCRIPT_NPC_185_DF911FDF', id2item(10198):name()), { prev = false, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        q:step(7)
        me:push_achievement(ACHIEVEMENT_PYOSIN, text('SCRIPT_NPC_185_FA9CC728', id2item(10198):name()), 7, 1)
        return
    end

    if step == 7 then
        if not me:has_items(story_items[4].doc, 1) then
            me:dialog(npc, text('SCRIPT_NPC_185_FCD4039A', id2item(10198):name()), { prev = false, next = false })
            return
        end
        ::NPC_250_0033::
        btn = me:dialog(npc, text('SCRIPT_NPC_185_A8D87652'),
            { prev = false, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        ::NPC_250_0034::
        btn = me:dialog(npc, text('SCRIPT_NPC_185_549F0D0F'), { prev = true, next = true })
        if btn == DIALOG_RESULT.PREV then
            goto NPC_250_0033
        end
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        local code = me:exchange({ ['item'] = { [story_items[4].doc] = 1 } },
            { ['item'] = { [story_items[4].diary] = 1 }, ['money'] = story_items[4].money }
        )
        if code == enum.exchange_result.LACK_COST then
            me:dialog(npc, text('SCRIPT_NPC_185_BCC1F939'), { prev = false, next = false })
            return
        end
        if code == enum.exchange_result.LACK_CAPACITY then
            me:dialog(npc, text('SCRIPT_NPC_185_5E49A0C5', id2item(10204):name()), { prev = false, next = false })
            return
        end
        q:step(8)
        me:push_achievement(ACHIEVEMENT_PYOSIN, text('SCRIPT_NPC_185_FA9CC728', id2item(10199):name()), 7, 1)
        btn = me:dialog(npc, text('SCRIPT_NPC_185_D6A06A6F'), { prev = false, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        btn = me:dialog(npc, text('SCRIPT_NPC_185_CA06BC9A'), { prev = false, next = false })
        return
    end

    if step == 8 then
        btn = me:dialog(npc, text('SCRIPT_NPC_185_A129A6EC', id2item(10199):name()), { prev = false, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        q:step(9)
        me:push_achievement(ACHIEVEMENT_PYOSIN, text('SCRIPT_NPC_185_FA9CC728', id2item(10199):name()), 7, 1)
        return
    end

    if step == 9 then
        if not me:has_items(story_items[5].doc, 1) then
            me:dialog(npc, text('SCRIPT_NPC_185_066556A3', id2item(10199):name()), { prev = false, next = false })
            return
        end
        ::NPC_250_0037::
        btn = me:dialog(npc, text('SCRIPT_NPC_185_B0E68A5A'),
            { prev = false, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        ::NPC_250_0038::
        btn = me:dialog(npc, text('SCRIPT_NPC_185_65796A70'), { prev = true, next = true })
        if btn == DIALOG_RESULT.PREV then
            goto NPC_250_0037
        end
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        ::NPC_250_0039::
        btn = me:dialog(npc, text('SCRIPT_NPC_185_A8D71879'), { prev = true, next = true })
        if btn == DIALOG_RESULT.PREV then
            goto NPC_250_0038
        end
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        ::NPC_250_0040::
        btn = me:dialog(npc, text('SCRIPT_NPC_185_0D6B895D'), { prev = true, next = true })
        if btn == DIALOG_RESULT.PREV then
            goto NPC_250_0039
        end
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        local code = me:exchange({ ['item'] = { [story_items[5].doc] = 1 } },
            { ['item'] = { [story_items[5].diary] = 1 }, ['money'] = story_items[5].money }
        )
        if code == enum.exchange_result.LACK_COST then
            me:dialog(npc, text('SCRIPT_NPC_185_70590168'), { prev = false, next = false })
            return
        end
        if code == enum.exchange_result.LACK_CAPACITY then
            me:dialog(npc, text('SCRIPT_NPC_185_5E49A0C5', id2item(10205):name()), { prev = false, next = false })
            return
        end
        q:step(10)
        btn = me:dialog(npc, text('SCRIPT_NPC_185_8C9EAD96'),
            { prev = false, next = false })
        return
    end

    if step == 10 then
        ::NPC_250_0042::
        btn = me:dialog(npc,
            text('SCRIPT_NPC_185_5B7EE31D'),
            { prev = false, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        ::NPC_250_0043::
        btn = me:dialog(npc, text('SCRIPT_NPC_185_0B977B2C'), { prev = true, next = true })
        if btn == DIALOG_RESULT.PREV then
            goto NPC_250_0042
        end
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        ::NPC_250_0044::
        btn = me:dialog(npc,
            text('SCRIPT_NPC_185_A1C80DB3'),
            { prev = true, next = true })
        if btn == DIALOG_RESULT.PREV then
            goto NPC_250_0043
        end
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        ::NPC_250_0045::
        btn = me:dialog(npc, text('SCRIPT_NPC_185_79B085B9'),
            { prev = false, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        q:step(11)
        me:push_achievement(ACHIEVEMENT_PYOSIN, text('SCRIPT_NPC_185_EBA6F944', id2item(10200):name()), 7, 1)
        return
    end

    if step == 11 then
        if not me:has_items(story_items[6].doc, 1) then
            me:dialog(npc, text('SCRIPT_NPC_185_71093879'), { prev = false, next = false })
            return
        end
        ::NPC_250_0046::
        btn = me:dialog(npc, text('SCRIPT_NPC_185_FF31E64F'),
            { prev = false, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        ::NPC_250_0047::
        btn = me:dialog(npc, text('SCRIPT_NPC_185_D2537E41'), { prev = true, next = true })
        if btn == DIALOG_RESULT.PREV then
            goto NPC_250_0046
        end
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        ::NPC_250_0048::
        btn = me:dialog(npc, text('SCRIPT_NPC_185_E5E1F76A'), { prev = true, next = true })
        if btn == DIALOG_RESULT.PREV then
            goto NPC_250_0047
        end
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        ::NPC_250_0049::
        btn = me:dialog(npc, text('SCRIPT_NPC_185_963C9C3A'), { prev = true, next = true })
        if btn == DIALOG_RESULT.PREV then
            goto NPC_250_0048
        end
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        local code = me:exchange({ ['item'] = { [story_items[6].doc] = 1 } },
            { ['item'] = { [story_items[6].diary] = 1 }, ['money'] = story_items[6].money }
        )
        if code == enum.exchange_result.LACK_COST then
            me:dialog(npc, text('SCRIPT_NPC_185_4EFFEEEC'), { prev = false, next = false })
            return
        end
        if code == enum.exchange_result.LACK_CAPACITY then
            me:dialog(npc, text('SCRIPT_NPC_185_27BC3EB6', id2item(10206):name()), { prev = false, next = false })
            return
        end
        q:step(12)
        me:push_achievement(ACHIEVEMENT_PYOSIN, text('SCRIPT_NPC_185_07937BBB'), 7, 1)
        ::NPC_250_0050::
        btn = me:dialog(npc, text('SCRIPT_NPC_185_44B3A525'),
            { prev = false, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        ::NPC_250_0051::
        btn = me:dialog(npc, text('SCRIPT_NPC_185_1FBF8CA9'), { prev = true, next = false })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        if btn == DIALOG_RESULT.PREV then
            goto NPC_250_0050
        end
        return
    end

    if step == 12 then
        ::NPC_250_0052::
        btn = me:dialog(npc, text('SCRIPT_NPC_185_31C669DE'), { prev = false, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        ::NPC_250_0053::
        btn = me:dialog(npc,
            text('SCRIPT_NPC_185_A58A337C'),
            { prev = true, next = true })
        if btn == DIALOG_RESULT.PREV then
            goto NPC_250_0052
        end
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        ::NPC_250_0054::
        btn = me:dialog(npc, '......', { prev = true, next = true })
        if btn == DIALOG_RESULT.PREV then
            goto NPC_250_0053
        end
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        ::NPC_250_0055::
        btn = me:dialog(npc, text('SCRIPT_NPC_185_4DC65F09'), { prev = true, next = true })
        if btn == DIALOG_RESULT.PREV then
            goto NPC_250_0054
        end
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        ::NPC_250_0056::
        btn = me:dialog(npc,
            text('SCRIPT_NPC_185_8AD0214E'),
            { prev = true, next = true })
        if btn == DIALOG_RESULT.PREV then
            goto NPC_250_0055
        end
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        if me:mkitem('대장군의일기겉표지', 1) == nil then
            me:dialog(npc, text('SCRIPT_NPC_185_5E49A0C5', id2item(10207):name()), { prev = false, next = false })
            return
        end
        q:step(13)
        me:push_achievement(ACHIEVEMENT_PYOSIN, text('SCRIPT_NPC_185_ECC16A2A'), 7, 1)
        me:dialog(npc, text('SCRIPT_NPC_185_3A151910'), { prev = false, next = false })
        return
    end

    if step == 13 then
        if not me:has_items('대장군의일기통합본', 1) then
            if not me:has_items('대장군의일기겉표지', 1) then
                if me:mkitem('대장군의일기겉표지', 1) == nil then
                    me:dialog(npc, text('SCRIPT_NPC_185_5E49A0C5', id2item(10207):name()), { prev = false, next = false })
                    return
                end
                me:dialog(npc, text('SCRIPT_NPC_185_3A151910'), { prev = false, next = false })
                return
            end
            me:dialog(npc, text('SCRIPT_NPC_185_761D0E57'), { prev = false, next = false })
            return
        end
        ::NPC_250_0058::
        btn = me:dialog(npc, text('SCRIPT_NPC_185_C2DF9065'), { prev = false, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        ::NPC_250_0059::
        btn = me:dialog(npc, text('SCRIPT_NPC_185_75B3668B'), { prev = true, next = true })
        if btn == DIALOG_RESULT.PREV then
            goto NPC_250_0058
        end
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        ::NPC_250_0060::
        btn = me:dialog(npc, text('SCRIPT_NPC_185_6D7D050F'), { prev = true, next = true })
        if btn == DIALOG_RESULT.PREV then
            goto NPC_250_0059
        end
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        ::NPC_250_0061::
        sel = me:list(npc, text('SCRIPT_NPC_185_F6170BAB'), { text('SCRIPT_NPC_185_F804FAC8') })
        if sel == nil or sel ~= 1 then
            return
        end
        ::NPC_250_0062::
        btn = me:dialog(npc,
            text('SCRIPT_NPC_185_728AE0D7'),
            { prev = false, next = true, wide = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        ::NPC_250_0063::
        btn = me:dialog(npc,
            text('SCRIPT_NPC_185_91083AC7'),
            { prev = true, next = true, wide = true })
        if btn == DIALOG_RESULT.PREV then
            goto NPC_250_0062
        end
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        ::NPC_250_0064::
        btn = me:dialog(npc, text('SCRIPT_NPC_185_999F1C09'),
            { prev = false, next = true, wide = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        if me:mkitem('금강석조각', 1) == nil then
            me:dialog(npc, text('SCRIPT_NPC_185_27BC3EB6', id2item(20091):name()), { prev = false, next = false, wide = true })
            return
        end

        q:complete()
        me:push_achievement(ACHIEVEMENT_PYOSIN, text('SCRIPT_NPC_185_F76E2EAA', id2npc(185):name()), 6, 1)
        me:exchange({}, { money = 100000 })
        return
    end
end

local function pyosin_sell_docs(me, npc)
    local sell_items = {
        { name = '표신궁고문서1', price = 10000 },
        { name = '표신궁고문서2', price = 20000 },
        { name = '표신궁고문서3', price = 30000 },
        { name = '표신궁고문서4', price = 40000 },
        { name = '표신궁고문서5', price = 50000 },
        { name = '표신궁고문서6', price = 60000 },
    }
    local list_names = {}
    for i = 1, #sell_items do list_names[i] = name2item(sell_items[i].name):name() end
    local btn, sel

    ::NPC_250_0065::
    btn = me:dialog(npc, text('SCRIPT_NPC_185_0DA2E304'), { prev = false, next = true })
    if btn == DIALOG_RESULT.QUIT then
        return
    end
    ::NPC_250_0066::
    btn = me:dialog(npc, text('SCRIPT_NPC_185_42AEC764'), { prev = true, next = true })
    if btn == DIALOG_RESULT.PREV then
        goto NPC_250_0065
    end
    if btn == DIALOG_RESULT.QUIT then
        return
    end
    sel = me:list(npc, text('SCRIPT_NPC_185_C69BD9DB'), list_names)
    if sel == nil or sel < 1 or sel > 6 then
        return
    end
    local item = sell_items[sel]
    local doc = item.name
    local price = item.price
    if not me:has_items(doc, 1) then
        me:dialog(npc, text('SCRIPT_NPC_185_2C0F5665', name2item(doc):name()), { prev = false, next = false })
        return
    end
    local confirm = me:list(npc, text('SCRIPT_NPC_185_5CEBA33D', name2item(doc):name(), price),
        { text('SCRIPT_NPC_185_F9DFC65C'), text('SCRIPT_NPC_185_5B81A3D0') })
    if confirm == nil then
        return
    end
    if confirm ~= 1 then
        return
    end
    local code = me:exchange({ ['item'] = { [doc] = 1 } },
        { ['money'] = price }
    )
    if code == enum.exchange_result.LACK_COST then
        me:dialog(npc, text('SCRIPT_NPC_185_2C0F5665', name2item(doc):name()), { prev = false, next = false })
        return
    end
    if code == enum.exchange_result.LACK_CAPACITY then
        me:dialog(npc, text('SCRIPT_NPC_159_6629806A'), { prev = false, next = false })
        return
    end
    me:dialog(npc, text('SCRIPT_NPC_185_68FADF3F'), { prev = false, next = false })
end

return {
    on_click = function(me, npc)
        if me:promotion() < 1 then
            me:dialog(npc, text('SCRIPT_NPC_185_D3694B7A'), { prev = false, next = false })
            return
        end
        local sel = me:list(npc, '......', { text('SCRIPT_NPC_185_6CB264E6'), text('SCRIPT_NPC_185_58023162') })
        if sel == nil then
            return
        end
        if sel == 1 then
            pyosin_story(me, npc)
            return
        end
        if sel == 2 then
            pyosin_sell_docs(me, npc)
        end
    end
}
