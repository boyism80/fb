local trip = require("crew.trip")

local M = {}

function M.run(brain, bot)
    return trip.run(brain, bot)
end

return M
