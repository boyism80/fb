-- item: 대장군의일기2

return {
    on_activated = function(me, item)
        local model = item:model()
        local button = nil
        ::ON_ACTIVATED_10202_001::
        button = me:dialog(model,
            '-궐기한지 27일째\n천황이 나의 반역 사실을 눈치채고 대비하기 전에\n최대한 빨리 다른 영지를 무력화시킨다는 작전은 주효했다.\n대부분의 영지는 무력화시키거나 우리 편으로 만들었고, 남은 영지들은 뿔뿔이 흩어져 있어 천황이 남은 영지를 규합하여 우리 군에 대항하기도 힘들 것이다.',
            { prev = false, next = true })
        if button == DIALOG_RESULT.QUIT then
            return
        end
        ::ON_ACTIVATED_10202_002::
        button = me:dialog(model, text('SCRIPT_ITEM_10202_B21E7CB6'),
            { prev = true, next = false })
        if button == DIALOG_RESULT.PREV then
            goto ON_ACTIVATED_10202_001
        end
    end,

    -- on_deactivated = function(me, item)
    -- end,

    -- on_concast = function(me, item)
    -- end,

    -- on_attack = function(me, item)
    -- end
}
