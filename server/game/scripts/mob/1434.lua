-- mob: 백열장수련도우미

return {
    on_mob_spell_hit = function(me, you, spell)
        if not spell:named('백열장') then
            me:chat(text('SCRIPT_MOB_1434_09D09433'))
            return false
        end

        me:chat(text('SCRIPT_MOB_1434_387691C7'))
        you:chat(text('SCRIPT_MOB_1434_387691C7'))
        you:mp(you:maxmp())
        return false
    end
}
