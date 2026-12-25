-- spell: 성황령
-- 성황령 캐스팅

return {
    on_cast = function(me, spell, message)
        local map = me:map()
        if map == nil then
            return
        end

        if me:state() ~= STATE.GHOST then
            me:message(text('SCRIPT_SPELL_2_85A11AE7'))
            return
        end

        local root = map:model():root()
        local revive = root:revive();
        if revive == nil then
            return
        end

        local answer = string.lower(message or '')
        local input = nil
        if answer == '좌' or answer == 'left' then
            input = CARDINAL_DIRECTION.WEST
        elseif answer == '우' or answer == 'right' then
            input = CARDINAL_DIRECTION.EAST
        else
            return
        end

        if revive[input] == nil then
            return
        end

        me:map(revive[input])
    end,

    -- on_buff = function(me, sp)
    -- end,

    -- on_unbuff = function(me, sp)
    -- end,

    -- on_concast = function(me, sp)
    -- end
}
