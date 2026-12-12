-- item: 낙랑의두루마리6

local enum = require('lib.enum')

local function quiz_wrong_and_exit(me, model, wrong_msg)

    me:dialog(model, wrong_msg, { prev = false, next = true })

    me:dialog(model, text('SCRIPT_ITEM_6_0A809849'), { prev = false, next = true })

end

return {
    on_activated = function(me, item)
        local model = item:model()
        local btn

        if me:level() < 3 then
            me:dialog(model, text('SCRIPT_ITEM_6_CFD67919'), { prev = false, next = true })
            return
        end

        ::ON_ACTIVATED_6_0000::
        btn = me:dialog(model,
            '<임무>\n 잠깐 퀴즈~!!\n\n<내용>\n 레벨을 올리시느라 힘드셨죠? 그럼 잠시\n쉬어가는 의미에서.. 퀴즈를 풀어보는 것이\n어떨까요?\n\n<보상>\n 초심자의반지, 경험치 400 (레벨5미만)',
            { prev = false, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        ::ON_ACTIVATED_6_0001::
        btn = me:dialog(model, text('SCRIPT_ITEM_6_506463C1'), { prev = true, next = true })
        if btn == DIALOG_RESULT.QUIT then
            return
        end
        if btn == DIALOG_RESULT.PREV then
            goto ON_ACTIVATED_6_0000
        end

        local sel1, list_btn = me:list(model, text('SCRIPT_ITEM_6_4B33DFBF'), { '1) i', '2) o', '3) b' },
            { prev = false })
        if list_btn == DIALOG_RESULT.QUIT then
            return
        end
        if sel1 ~= 3 then
            quiz_wrong_and_exit(me, model, '틀렸습니다!! \'i\'는\n소지품창의 단축키, \'o\'는\n문을 열 때의 단축키 입니다.')
            return
        end
        me:dialog(model, text('SCRIPT_ITEM_6_1BF5A774'),
            { prev = false, next = true })

        local sel2, list_btn2 = me:list(model, text('SCRIPT_ITEM_6_5AB45C30'),
            { '1) 주몽', '2) 주몽지엠', '3) 주몽GM' }, { prev = false })
        if list_btn2 == DIALOG_RESULT.QUIT then
            return
        end
        if sel2 ~= 3 then
            quiz_wrong_and_exit(me, model, '틀렸습니다!! 바람의나라\n운영자는 아이디 뒤에 영문자\n\'GM\'이 붙습니다.')
            return
        end
        me:dialog(model, text('SCRIPT_ITEM_6_F4B4B813'), { prev = false, next = true })

        local sel3, list_btn3 = me:list(model, text('SCRIPT_ITEM_6_706E833F'),
            { '1) 친절하게 알려준다', '2) 반만 알려준다', '3) 알려주지 않는다' }, { prev = false })
        if list_btn3 == DIALOG_RESULT.QUIT then
            return
        end
        if sel3 ~= 3 then
            quiz_wrong_and_exit(me, model, '틀렸습니다!! 바람의나라\n운영자는 절대로 비밀번호를\n묻지 않습니다. 따라서\n절대로 알려주면 안됩니다.')
            return
        end
        me:dialog(model, text('SCRIPT_ITEM_6_923CF315'), { prev = false, next = true })

        local sel4, list_btn4 = me:list(model, text('SCRIPT_ITEM_6_7E26DFC2'),
            { '1) F1', '2) F2', '3) F10' }, { prev = false })
        if list_btn4 == DIALOG_RESULT.QUIT then
            return
        end
        if sel4 ~= 1 then
            quiz_wrong_and_exit(me, model, '틀렸습니다!! F2는\n순위리스트, F10은 설정의\n단축키입니다.')
            return
        end

        me:dialog(model, text('SCRIPT_ITEM_6_BCE1EE68'), { prev = false, next = true })
        me:dialog(model, text('SCRIPT_ITEM_6_DB2D6BCA'), { prev = false, next = true })

        local give_exp = (me:level() < 5)
        local code = me:exchange({ ['item'] = { ['낙랑의두루마리6'] = 1 } },
            { ['item'] = { ['낙랑의두루마리7'] = 1, ['초심자의반지'] = 1 }, ['exp'] = give_exp and 400 or 0 }
        )
        if code == enum.exchange_result.LACK_CAPACITY then
            me:dialog(model, text('SCRIPT_ITEM_1_3CB4E680'), { prev = false, next = false })
            return
        end
        if code ~= enum.exchange_result.OK then
            return
        end
        if give_exp then
            me:dialog(model, text('SCRIPT_ITEM_6_850ADC30'), { prev = false, next = true })
        else
            me:dialog(model, text('SCRIPT_ITEM_6_1F9A53B8'), { prev = false, next = true })
        end
    end,

    -- on_deactivated = function(me, item)
    -- end,

    -- on_concast = function(me, item)
    -- end,

    -- on_attack = function(me, item)
    -- end
}
