-- spell: 바다의빛
-- 바다의빛 캐스팅
local spell = require('lib.spell')

return {
    on_cast = function(me, you, sp)
        local mp = 30
        local effect = nil
        local sound = 19
        if not spell.cast(me, you, sp, { mp = mp, sound = sound, effect = effect }) then
            return
        end

        if you:is(OBJECT_TYPE.CHARACTER) then
            local title = you:title()
            if title ~= '' then
                title = string.format('%s\n', title)
            end

            local message = text('SCRIPT_SPELL_2001_403537A8', class2name(you:class(), you:promotion()), you:name(), you:level(), title, you:str(), you:dex(), you:int())
            local item_names = {}
            for _, item in pairs(you:items()) do
                table.insert(item_names, item:name())
            end

            if #item_names > 0 then
                message = text('SCRIPT_SPELL_2005_91B60F7A', message, table.concat(item_names, ', '))
            end

            me:message(message, MESSAGE_TYPE.POPUP)
        elseif you:is(OBJECT_TYPE.MOB) then
            local message = you:name()
            local item_names = {}
            if you:owner() == nil then
                for _, item in pairs(you:model():drop()) do
                    table.insert(item_names, item:name())
                end
            end

            for _, item in pairs(you:items()) do
                table.insert(item_names, item:name())
            end

            if #item_names > 0 then
                message = text('SCRIPT_SPELL_2005_91B60F7A', message, table.concat(item_names, ', '))
            end
            me:message(message, MESSAGE_TYPE.POPUP)
        else
            me:message(you:name(), MESSAGE_TYPE.POPUP)
        end
    end,

    -- on_buff = function(me, sp)
    -- end,

    -- on_unbuff = function(me, sp)
    -- end,

    -- on_concast = function(me, sp)
    -- end
}
