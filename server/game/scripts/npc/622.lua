-- npc: 요선도인
local enum = require('lib.enum')

return {
    on_click = function(me, npc)
        ::NPC_622_0001::
        local button = me:dialog(npc, text('SCRIPT_NPC_622_A076C8D2', text('MAP_NAME_46000')),
            { prev = false, next = true })
        if button == DIALOG_RESULT.QUIT then
            return
        end
        ::NPC_622_0002::
        button = me:dialog(npc,
            text('SCRIPT_NPC_622_E087D0FB'),
            { prev = true, next = true })
        if button == DIALOG_RESULT.QUIT then
            return
        end
        if button == DIALOG_RESULT.PREV then
            goto NPC_622_0001
        end
        ::NPC_622_0003::
        button = me:dialog(npc, text('SCRIPT_NPC_622_472DDDA1'), { prev = true, next = true })
        if button == DIALOG_RESULT.QUIT then
            return
        end
        if button == DIALOG_RESULT.PREV then
            goto NPC_622_0002
        end

        local STONES = { "일요지석", "월요지석", "화요지석", "수요지석", "목요지석", "금요지석", "토요지석" }
        local STONE_LABELS = {}
        for i, name in ipairs(STONES) do
            STONE_LABELS[i] = name2item(name):name()
        end
        local RECIPES_7 = {
            { main = "일요지석", product = "일광방패", desc = text('SCRIPT_NPC_622_6C0DFB43', id2item(1012):name(), id2item(20170):name()) },
            { main = "월요지석", product = "월광방패", desc = text('SCRIPT_NPC_622_4F5604B7', id2item(1013):name(), id2item(10146):name()) },
            { main = "화요지석", product = "화분천검", desc = text('SCRIPT_NPC_622_5EB9EB20', id2item(192):name(), id2item(10168):name()) },
            { main = "수요지석", product = "수류곡도", desc = text('SCRIPT_NPC_622_FDE624A6', id2item(191):name(), id2item(10132):name()) },
            { main = "목요지석", product = "목근정곤", desc = text('SCRIPT_NPC_622_ADFBDFA0', id2item(189):name(), id2item(20113):name()) },
            { main = "금요지석", product = "금기련봉", desc = text('SCRIPT_NPC_622_C0E501BE', id2item(190):name(), id2item(10041):name()) },
            { main = "토요지석", product = "토선투구", desc = text('SCRIPT_NPC_622_6D636D98', id2item(4082):name(), id2item(10165):name()) },
        }

        ::NPC_622_0004::
        local sel, btn = me:list(npc, text('SCRIPT_NPC_622_30F8567A'), {
            id2item(1012):name(), id2item(1013):name(), id2item(192):name(), id2item(191):name(), id2item(189):name(), id2item(190):name(), id2item(4082):name(), id2item(5065):name(),
            id2item(1006):name(), text('SCRIPT_NPC_622_06FD74DE'),
        }, { prev = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        if btn == DIALOG_RESULT.PREV then
            goto NPC_622_0003
        end

        if sel >= 1 and sel <= 7 then
            local r = RECIPES_7[sel]
            ::NPC_622_0010::
            local d = me:dialog(npc, r.desc, { prev = false, next = true })
            if d == DIALOG_RESULT.QUIT then
                return
            end
            local sub_sel, sub_btn = me:list(npc,
                text('SCRIPT_NPC_622_B96A23F8', name2item(r.product):name(), name2item(r.main):name()), STONE_LABELS,
                { prev = true })
            if sub_btn == DIALOG_RESULT.QUIT then
                return
            end
            if sub_btn == DIALOG_RESULT.PREV then
                goto NPC_622_0010
            end
            local other = STONES[sub_sel]
            if other == r.main then
                me:dialog(npc, text('SCRIPT_NPC_622_E7F9E05D'), { prev = false, next = false })
                return
            end
            d = me:dialog(npc,
                text('SCRIPT_NPC_622_2BC96466', name2item(r.main):name(), name2item(other):name(), name2item(r.product):name()),
                { prev = false, next = true })
            if d == DIALOG_RESULT.QUIT then
                return
            end
            local cost_7 = { [r.main] = 100, [other] = 100 }
            local reward = nil
            if math.random(1, 100) < 30 then
                reward = { ['item'] = { [r.product] = 1 } }
            end
            local code = me:exchange({ ['item'] = cost_7 }, reward)
            if code == enum.exchange_result.LACK_COST then
                if not me:has_items(r.main, 100) then
                    me:dialog(npc, text('SCRIPT_NPC_16_1E1D578B', name2item(r.main):name()), { prev = false, next = false })
                elseif not me:has_items(other, 100) then
                    me:dialog(npc, text('SCRIPT_NPC_16_1E1D578B', name2item(other):name()), { prev = false, next = false })
                else
                    me:dialog(npc, text('SCRIPT_NPC_622_53219B08', name2item(r.main):name(), name2item(other):name()), { prev = false, next = false })
                end
                return
            end
            if code == enum.exchange_result.LACK_CAPACITY then
                me:dialog(npc, text('SCRIPT_NPC_622_4616171E', name2item(r.product):name()), { prev = false, next = false })
                return
            end
            if reward == nil then
                me:dialog(npc, text('SCRIPT_NPC_622_20601C9C', name2item(r.product):name()), { prev = false, next = false })
            else
                me:dialog(npc, text('SCRIPT_NPC_622_E9E4ABD1', name2item(r.product):name()), { prev = false, next = false })
            end
            return
        end

        if sel == 8 then
            ::NPC_622_0020::
            local d = me:dialog(npc,
                text('SCRIPT_NPC_622_26597ACE', id2item(5065):name()),
                { prev = false, next = true })
            if d == DIALOG_RESULT.QUIT then
                return
            end
            local sub_sel, sub_btn = me:list(npc,
                text('SCRIPT_NPC_622_612CB5EE', id2item(5065):name()),
                { text('SCRIPT_NPC_622_3BEF0A94'), text('SCRIPT_NPC_622_6EBDCB16') }, { prev = true })
            if sub_btn == DIALOG_RESULT.QUIT then
                return
            end
            if sub_btn == DIALOG_RESULT.PREV then
                goto NPC_622_0020
            end
            if sub_sel == 2 then
                me:dialog(npc, text('SCRIPT_NPC_622_38BE3280'), { prev = false, next = false })
                return
            end
            local cost_chil = {}
            for _, name in ipairs(STONES) do
                cost_chil[name] = 100
            end
            local reward = nil
            if math.random(1, 100) < 10 then
                reward = { ['item'] = { ["칠요구륜"] = 1 } }
            end
            local code = me:exchange({ ['item'] = cost_chil }, reward)
            if code == enum.exchange_result.LACK_COST then
                for _, name in ipairs(STONES) do
                    if not me:has_items(name, 100) then
                        me:dialog(npc, text('SCRIPT_NPC_622_385A6FC2', name2item(name):name()), { prev = false, next = false })
                        return
                    end
                end
                me:dialog(npc, text('SCRIPT_NPC_622_423703F8'), { prev = false, next = false })
                return
            end
            if code == enum.exchange_result.LACK_CAPACITY then
                me:dialog(npc, text('SCRIPT_NPC_622_67EEB2BD', id2item(5065):name()), { prev = false, next = false })
                return
            end
            if reward == nil then
                me:dialog(npc, text('SCRIPT_NPC_622_F4483609', id2item(5065):name()), { prev = false, next = false })
            else
                me:dialog(npc, text('SCRIPT_NPC_622_FC501C0C', id2item(5065):name()), { prev = false, next = false })
            end
            return
        end

        if sel == 9 then
            ::NPC_622_0030::
            local d = me:dialog(npc,
                text('SCRIPT_NPC_622_5BFE4BF5', id2item(1006):name(), id2item(10167):name()),
                { prev = false, next = true })
            if d == DIALOG_RESULT.QUIT then
                return
            end
            local sub_sel, sub_btn = me:list(npc,
                text('SCRIPT_NPC_622_C9523EA5', id2item(1006):name(), id2item(10167):name()),
                { text('SCRIPT_NPC_622_3BEF0A94'), text('SCRIPT_NPC_622_6EBDCB16') }, { prev = true })
            if sub_btn == DIALOG_RESULT.QUIT then
                return
            end
            if sub_btn == DIALOG_RESULT.PREV then
                goto NPC_622_0030
            end
            if sub_sel == 2 then
                me:dialog(npc, text('SCRIPT_NPC_622_38BE3280'), { prev = false, next = false })
                return
            end
            local cost_pal = { ["팔요지석"] = 100 }
            for _, name in ipairs(STONES) do
                cost_pal[name] = 100
            end
            local reward = nil
            if math.random(1, 100) < 10 then
                reward = { ['item'] = { ["팔세지도"] = 1 } }
            end
            local code = me:exchange({ ['item'] = cost_pal }, reward)
            if code == enum.exchange_result.LACK_COST then
                if not me:has_items("팔요지석", 100) then
                    me:dialog(npc, text('SCRIPT_NPC_622_385A6FC2', id2item(10167):name()), { prev = false, next = false })
                else
                    for _, name in ipairs(STONES) do
                        if not me:has_items(name, 100) then
                            me:dialog(npc, text('SCRIPT_NPC_622_385A6FC2', name2item(name):name()), { prev = false, next = false })
                            return
                        end
                    end
                    me:dialog(npc, text('SCRIPT_NPC_622_423703F8'), { prev = false, next = false })
                end
                return
            end
            if code == enum.exchange_result.LACK_CAPACITY then
                me:dialog(npc, text('SCRIPT_NPC_622_4616171E', id2item(1006):name()), { prev = false, next = false })
                return
            end
            if reward == nil then
                me:dialog(npc, text('SCRIPT_NPC_622_20601C9C', id2item(1006):name()), { prev = false, next = false })
            else
                me:dialog(npc, text('SCRIPT_NPC_622_FC501C0C', id2item(1006):name()), { prev = false, next = false })
            end
            return
        end

        if sel == 10 then
            ::NPC_622_0040::
            local d = me:dialog(npc, text('SCRIPT_NPC_622_8E754BFE'), { prev = false, next = true, wide = true })
            if d == DIALOG_RESULT.QUIT then
                return
            end
            ::NPC_622_0041::
            d = me:dialog(npc,
                text('SCRIPT_NPC_622_4185142A', id2item(1012):name(), id2item(1013):name(), id2item(192):name(), id2item(191):name(), id2item(189):name(), id2item(190):name(),
                    id2item(4082):name(), id2item(5065):name(), id2item(1006):name()),
                { prev = true, next = true, wide = true })
            if d == DIALOG_RESULT.QUIT then
                return
            end
            if d == DIALOG_RESULT.PREV then
                goto NPC_622_0040
            end
            ::NPC_622_0042::
            d = me:dialog(npc,
                text('SCRIPT_NPC_622_C5EAAE20', id2item(2934):name(), id2item(2935):name()),
                { prev = true, next = true, wide = true })
            if d == DIALOG_RESULT.QUIT then
                return
            end
            if d == DIALOG_RESULT.PREV then
                goto NPC_622_0041
            end
            ::NPC_622_0043::
            d = me:dialog(npc, text('SCRIPT_NPC_622_E09213A8'), { prev = true, next = true, wide = true })
            if d == DIALOG_RESULT.QUIT then
                return
            end
            if d == DIALOG_RESULT.PREV then
                goto NPC_622_0042
            end
            ::NPC_622_0044::
            d = me:dialog(npc, text('SCRIPT_NPC_622_C4EEF1BE'),
                { prev = true, next = true, wide = true })
            if d == DIALOG_RESULT.QUIT then
                return
            end
            if d == DIALOG_RESULT.PREV then
                goto NPC_622_0043
            end
            local sub_sel, sub_btn = me:list(npc, text('SCRIPT_NPC_622_A0F40447'),
                { text('SCRIPT_NPC_622_3BEF0A94'), text('SCRIPT_NPC_622_6EBDCB16') }, { prev = true, wide = true })
            if sub_btn == DIALOG_RESULT.QUIT then
                return
            end
            if sub_btn == DIALOG_RESULT.PREV then
                goto NPC_622_0044
            end
            if sub_sel == 2 then
                me:dialog(npc, text('SCRIPT_NPC_622_38BE3280'), { prev = false, next = false })
                return
            end
            local need_nine = { "일광방패", "월광방패", "화분천검", "수류곡도", "목근정곤", "금기련봉", "토선투구", "칠요구륜", "팔세지도" }
            local cost_nine = {}
            for _, name in ipairs(need_nine) do
                cost_nine[name] = 1
            end
            local product = (me:gender() == GENDER.MALE) and "팔요천의기" or "팔요천의향"
            local reward = nil
            if math.random(1, 100) < 10 then
                reward = { ['item'] = { [product] = 1 } }
            end
            local code = me:exchange({ ['item'] = cost_nine }, reward)
            if code == enum.exchange_result.LACK_COST then
                for _, name in ipairs(need_nine) do
                    if not me:has_items(name, 1) then
                        me:dialog(npc, text('SCRIPT_NPC_622_21B65D1D', name2item(name):name()), { prev = false, next = false })
                        return
                    end
                end
                me:dialog(npc, text('SCRIPT_NPC_622_967ADB63'), { prev = false, next = false })
                return
            end
            if code == enum.exchange_result.LACK_CAPACITY then
                me:dialog(npc, text('SCRIPT_NPC_622_4616171E', name2item(product):name()), { prev = false, next = false })
                return
            end
            if reward == nil then
                me:dialog(npc, text('SCRIPT_NPC_622_1656838F'), { prev = false, next = false })
            else
                me:dialog(npc, text('SCRIPT_NPC_622_9A855E25'), { prev = false, next = false })
            end
            return
        end
    end
}
