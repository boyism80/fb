local online = require("crew.online")

local M = {}

function M.run(brain, bot)
    return online.run(brain, bot)
end

return M
