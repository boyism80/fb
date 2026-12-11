-- spell: 무형술
-- 무형술 캐스팅
-- 무형술 버프 효과

-- 무형술 버프 해제 효과

return {
    -- on_cast = function(me, you, sp)
    -- end,

    on_buff = function(me, spell)
        me:buff_defense(me:buff_defense() + 40)
    end,

    on_unbuff = function(me, spell)
        me:buff_defense(me:buff_defense() - 40)
    end,

    -- on_concast = function(me, sp)
    -- end
}
