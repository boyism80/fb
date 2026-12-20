local jar = require('lib.butterfly_jar')

return {
    on_init = function(model)
        model:damaged('on_mob_damaged')
    end,

    on_mob_damaged = function(me, you)
        jar.try_catch(you, me)
    end,
}
