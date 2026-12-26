-- spell: 동료정화

local spell = require('lib.spell')

local CURES = {
    { debuff = '절망', effect = 10, sound = 75 },
    { debuff = '혼마술', effect = 49, sound = 77 },
    { debuff = '저주', effect = 22, sound = 67 },
}

return {
    on_cast = function(me, sp)
        for _, you in pairs(me:nears(OBJECT_TYPE.MOB)) do
            if you:isbuff('절망', '혼마술', '저주') then
                spell.mob_cleanse(you, CURES)
                return
            end
        end
    end,
}
