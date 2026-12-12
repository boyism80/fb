-- npc: 요선도인
local enum = require('lib.enum')

return {
    on_click = function(me, npc)
        ::NPC_622_0001::
        local button = me:dialog(npc, text('SCRIPT_NPC_622_345D9721'),
            { prev = false, next = true })
        if button == DIALOG_RESULT.QUIT then
            return
        end
        ::NPC_622_0002::
        button = me:dialog(npc,
            "하지만 최근들어 정령들이 암흑의 기운으로 폭주하고 난 뒤로... 사람들을 가차없이 공격하기에, 나는 그들이 기거하는 동굴의 앞에서 이렇게 정령들을 관찰하고 있소.",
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
        local RECIPES_7 = {
            { main = "일요지석", product = "일광방패", desc = "일광방패는 해의 기운이 담긴 극양의 방패로서, 체력을 보강해주는 강력한 방패라고 말 할 수 있소.\n\n또한 일요의 기운이 담겨있으므로 [일요지석] 100개와, 이를 보강해줄 다른 지석 100개가 필요하오." },
            { main = "월요지석", product = "월광방패", desc = "월광방패는 달의 기운이 담긴 극음의 방패로서, 마력을 보강해주는 강력한 방패라고 말 할 수 있소.\n\n또한 월요의 기운이 담겨있으므로 [월요지석] 100개와, 이를 보강해줄 다른 지석 100개가 필요하오." },
            { main = "화요지석", product = "화분천검", desc = "화분천검은 불의 기운이 담긴 검으로써, 전사를 위한 무기라고 말 할 수 있소.\n\n또한 화요의 기운이 담겨있으므로 [화요지석] 100개와, 이를 보강해줄 다른 지석 100개가 필요하오." },
            { main = "수요지석", product = "수류곡도", desc = "수류곡도는 물의 기운이 담긴 도이므로, 도적을 위한 무기라고 말 할 수 있소.\n\n또한 수요의 기운이 담겨있으므로 [수요지석] 100개와, 이를 보강해줄 다른 지석 100개가 필요하오." },
            { main = "목요지석", product = "목근정곤", desc = "목근정곤은 나무의 기운이 담긴 곤봉으로써, 도사를 위한 무기라고 말 할 수 있소.\n\n또한 목요의 기운이 담겨있으므로 [목요지석] 100개와, 이를 보강해줄 다른 지석 100개가 필요하오." },
            { main = "금요지석", product = "금기련봉", desc = "금기련봉은 쇠의 기운이 담긴 봉으로써, 주술사를 위한 무기라고 말 할 수 있소.\n\n또한 금요의 기운이 담겨있으므로 [금요지석] 100개와, 이를 보강해줄 다른 지석 100개가 필요하오." },
            { main = "토요지석", product = "토선투구", desc = "토선투구는 흙의 기운이 담긴 투구으로써, 모든 직업을 위한 투구라고 말 할 수 있소.\n\n또한 토요의 기운이 담겨있으므로 [토요지석] 100개와, 이를 보강해줄 다른 지석 100개가 필요하오." },
        }

        ::NPC_622_0004::
        local sel, btn = me:list(npc, text('SCRIPT_NPC_622_30F8567A'), {
            "일광방패", "월광방패", "화분천검", "수류곡도", "목근정곤", "금기련봉", "토선투구", "칠요구륜", "팔세지도", "팔요천의옷",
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
                "[" .. r.product .. "]를 만들기 위해서는 [" .. r.main .. "] 100개와, 다른 지석 100개가 필요하오. 무엇을 주시겠소?", STONES,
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
                "그렇군... [" .. r.main .. "]과 [" .. other .. "]으로 [" .. r.product .. "]를 만들어 보겠소. 다만 성공 확률은 삼할이 채 되지 않으니 실패하더라도 양해해 주시오...",
                { prev = false, next = false })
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
                    me:dialog(npc, text('SCRIPT_NPC_16_1E1D578B', r.main), { prev = false, next = false })
                elseif not me:has_items(other, 100) then
                    me:dialog(npc, text('SCRIPT_NPC_16_1E1D578B', other), { prev = false, next = false })
                else
                    me:dialog(npc, text('SCRIPT_NPC_622_53219B08', r.main, other), { prev = false, next = false })
                end
                return
            end
            if code == enum.exchange_result.LACK_CAPACITY then
                me:dialog(npc, text('SCRIPT_NPC_622_4616171E', r.product), { prev = false, next = false })
                return
            end
            if reward == nil then
                me:dialog(npc, text('SCRIPT_NPC_622_20601C9C', r.product), { prev = false, next = false })
            else
                me:dialog(npc, text('SCRIPT_NPC_622_E9E4ABD1', r.product), { prev = false, next = false })
            end
            return
        end

        if sel == 8 then
            ::NPC_622_0020::
            local d = me:dialog(npc,
                text('SCRIPT_NPC_622_2629A16A'),
                { prev = false, next = true })
            if d == DIALOG_RESULT.QUIT then
                return
            end
            local sub_sel, sub_btn = me:list(npc,
                text('SCRIPT_NPC_622_03222280'),
                { "만들겠습니다.", "아니오... 다시 생각해볼게요." }, { prev = true })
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
                        me:dialog(npc, text('SCRIPT_NPC_622_385A6FC2', name), { prev = false, next = false })
                        return
                    end
                end
                me:dialog(npc, text('SCRIPT_NPC_622_423703F8'), { prev = false, next = false })
                return
            end
            if code == enum.exchange_result.LACK_CAPACITY then
                me:dialog(npc, text('SCRIPT_NPC_622_87ACFC88'), { prev = false, next = false })
                return
            end
            if reward == nil then
                me:dialog(npc, text('SCRIPT_NPC_622_942DAC17'), { prev = false, next = false })
            else
                me:dialog(npc, text('SCRIPT_NPC_622_74B5174D'), { prev = false, next = false })
            end
            return
        end

        if sel == 9 then
            ::NPC_622_0030::
            local d = me:dialog(npc,
                text('SCRIPT_NPC_622_7898DD96'),
                { prev = false, next = true })
            if d == DIALOG_RESULT.QUIT then
                return
            end
            local sub_sel, sub_btn = me:list(npc,
                text('SCRIPT_NPC_622_2D62FFAE'),
                { "만들겠습니다.", "아니오... 다시 생각해볼게요." }, { prev = true })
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
                    me:dialog(npc, text('SCRIPT_NPC_622_1FB19B86'), { prev = false, next = false })
                else
                    for _, name in ipairs(STONES) do
                        if not me:has_items(name, 100) then
                            me:dialog(npc, text('SCRIPT_NPC_622_385A6FC2', name), { prev = false, next = false })
                            return
                        end
                    end
                    me:dialog(npc, text('SCRIPT_NPC_622_423703F8'), { prev = false, next = false })
                end
                return
            end
            if code == enum.exchange_result.LACK_CAPACITY then
                me:dialog(npc, text('SCRIPT_NPC_622_425426AA'), { prev = false, next = false })
                return
            end
            if reward == nil then
                me:dialog(npc, text('SCRIPT_NPC_622_DC185D78'), { prev = false, next = false })
            else
                me:dialog(npc, text('SCRIPT_NPC_622_8EC84B1E'), { prev = false, next = false })
            end
            return
        end

        if sel == 10 then
            ::NPC_622_0040::
            local d = me:dialog(npc, text('SCRIPT_NPC_622_8E754BFE'), { prev = false, next = true })
            if d == DIALOG_RESULT.QUIT then
                return
            end
            ::NPC_622_0041::
            d = me:dialog(npc,
                text('SCRIPT_NPC_622_DB525380'),
                { prev = true, next = true })
            if d == DIALOG_RESULT.QUIT then
                return
            end
            if d == DIALOG_RESULT.PREV then
                goto NPC_622_0040
            end
            ::NPC_622_0042::
            d = me:dialog(npc,
                text('SCRIPT_NPC_622_948C8549'),
                { prev = true, next = true })
            if d == DIALOG_RESULT.QUIT then
                return
            end
            if d == DIALOG_RESULT.PREV then
                goto NPC_622_0041
            end
            ::NPC_622_0043::
            d = me:dialog(npc, text('SCRIPT_NPC_622_E09213A8'), { prev = true, next = true })
            if d == DIALOG_RESULT.QUIT then
                return
            end
            if d == DIALOG_RESULT.PREV then
                goto NPC_622_0042
            end
            ::NPC_622_0044::
            d = me:dialog(npc, text('SCRIPT_NPC_622_C4EEF1BE'),
                { prev = true, next = true })
            if d == DIALOG_RESULT.QUIT then
                return
            end
            if d == DIALOG_RESULT.PREV then
                goto NPC_622_0043
            end
            local sub_sel, sub_btn = me:list(npc, text('SCRIPT_NPC_622_A0F40447'),
                { "만들겠습니다.", "아니오... 다시 생각해볼게요." }, { prev = true })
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
                        me:dialog(npc, text('SCRIPT_NPC_622_21B65D1D', name), { prev = false, next = false })
                        return
                    end
                end
                me:dialog(npc, text('SCRIPT_NPC_622_967ADB63'), { prev = false, next = false })
                return
            end
            if code == enum.exchange_result.LACK_CAPACITY then
                me:dialog(npc, text('SCRIPT_NPC_622_4616171E', product), { prev = false, next = false })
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
