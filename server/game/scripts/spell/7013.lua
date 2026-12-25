-- spell: 청룡마령참
-- 청룡마령참 캐스팅

local spell = require('lib.spell')

return {
    on_cast = function(me, you, sp)
        me:chat(text('SCRIPT_MOB_1033_50CF9671', id2item(20169):name()))
        sleep(1000)

        if not spell.mob_acts(me) then
            return
        end
        me:chat(text('SCRIPT_MOB_1033_407D509D'))
        sleep(1000)

        if not spell.mob_acts(me) then
            return
        end
        me:chat(text('SCRIPT_MOB_1033_C2F8B8F9', id2mob(1095):name()))
        sleep(1000)

        if not spell.mob_acts(me) then
            return
        end
        me:chat(text('SCRIPT_MOB_1033_2159BAB4'))
        if assert_alive(you) and me:near(you) then
            spell.mob_attack(me, you, sp, {
                action = 3,
                damage = 100000000,
                effect = 137,
                sound  = 8,
                delay  = 15,
            })
        end
        sleep(1000)

        if not spell.mob_acts(me) then
            return
        end
        me:chat(text('SCRIPT_MOB_1033_9DAFC797', sp:name()), 0x03)
        sleep(1000)
    end,
}
