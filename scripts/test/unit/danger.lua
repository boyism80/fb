local bench  = require("test.bench")
local danger = require("crew.danger")
local field  = require("crew.field")

return {
    { "a tile beside a mob is hit at its next action", function()
        local crew = bench.crew()
        bench.mob(crew, 1, 10, 10, { acted = crew.now - 250 })
        local view = danger.view(crew, "me")
        bench.equal(danger.at(view, 10, 11), crew.now + 500, "beside")
    end },
    { "a mob that already waited a period can act now", function()
        local crew = bench.crew()
        bench.mob(crew, 1, 10, 10, { acted = crew.now - 2000 })
        local view = danger.view(crew, "me")
        bench.equal(danger.at(view, 11, 10), crew.now, "overdue")
    end },
    { "a chasing mob reaches a far tile one period per step", function()
        local crew = bench.crew()
        bench.mob(crew, 1, 10, 10, { acted = crew.now })
        local view = danger.view(crew, "me")
        bench.equal(danger.at(view, 10, 14), crew.now + 750 + 3 * 750, "four tiles away")
    end },
    { "a mob chasing someone else only hits the tiles beside it", function()
        local crew = bench.crew()
        bench.mob(crew, 1, 10, 10, { acted = crew.now, aims = "other" })
        local view = danger.view(crew, "me")
        bench.equal(danger.at(view, 10, 14), math.huge, "far")
        bench.equal(danger.at(view, 10, 11), crew.now + 750, "beside")
    end },
    { "a mob on its way to someone else hits a tile only when standing there leaves it no step", function()
        local function hit(target, shut)
            local crew         = bench.crew()
            crew.members.me    = { name = "me", x = 2, y = 2 }
            crew.members.other = { name = "other", x = target[1], y = target[2] }
            bench.mob(crew, 1, 10, 10, { acted = crew.now, aims = "other" })
            for _, tile in ipairs(shut or {}) do
                crew.taken[tile[2] * crew.field.width + tile[1]] = "mob"
            end
            local view  = danger.view(crew, "me")
            local tiles = {}
            for step, side in ipairs({ "up", "right", "down", "left" }) do
                local x, y = 10 + field.DX[step], 10 + field.DY[step]
                local soon = danger.at(view, x, y) < math.huge
                bench.equal(danger.blows(view, x, y, crew.now, crew.now + 1000), soon and 1 or 0, "blows agree on " .. side)
                tiles[#tiles + 1] = soon and side or nil
            end
            return table.concat(tiles, " ")
        end
        bench.equal(hit({ 13, 13 }), "", "two steps left")
        bench.equal(hit({ 13, 13 }, { { 11, 10 } }), "down", "one of the two is taken")
        bench.equal(hit({ 13, 10 }), "right", "a straight way has one step")
        bench.equal(hit({ 13, 13 }, { { 11, 10 }, { 10, 11 } }), "up right down left", "no step left")
        bench.equal(hit({ 11, 10 }, { { 11, 10 } }), "", "beside its target")
    end },
    { "the tile I stand on counts as the step I would shut", function()
        local crew         = bench.crew()
        crew.members.me    = { name = "me", x = 11, y = 10 }
        crew.members.other = { name = "other", x = 13, y = 10 }
        bench.mob(crew, 1, 10, 10, { acted = crew.now, aims = "other" })
        crew.taken[10 * crew.field.width + 11] = "me"
        local view = danger.view(crew, "me")
        bench.equal(danger.at(view, 11, 10) < math.huge, true, "my own tile")
        bench.equal(danger.at(view, 10, 11), math.huge, "the tile I could leave it for")
    end },
    { "a tile that is hit only if an earlier mob takes the last step costs its chance of the certain hit", function()
        local engine = require("crew.engine")
        local function cost(first, shut, side)
            local crew         = bench.crew()
            crew.members.me    = { name = "me", x = 12, y = 10 }
            crew.members.other = { name = "other", x = 13, y = 13 }
            bench.mob(crew, 1, 10, 10, { acted = crew.now, aims = "other" })
            bench.mob(crew, 2, 9, 11, { acted = crew.now + (first and -100 or 100), aims = "other" })
            crew.taken[10 * crew.field.width + 10] = "mob"
            crew.taken[11 * crew.field.width + 9]  = "mob"
            crew.taken[11 * crew.field.width + 10] = shut
            local view                             = danger.view(crew, "me")
            local found                            = {}
            engine.plan(view.native, crew.field.terrain, crew.taken, 12, 10, crew.now, crew.pace, 0, crew.horizon, crew.brave, 1, function(x, y, _, _, _, hits)
                found[y * crew.field.width + x] = hits
                return 0
            end)
            local x, y = table.unpack(side or { 11, 10 })
            bench.equal(danger.at(view, x, y) < math.huge, shut ~= nil, "only the certain hit has a time")
            return found[y * crew.field.width + x]
        end
        local certain = cost(false, "mate")
        bench.equal(certain > 0, true, "the last step is already taken")
        bench.equal(math.abs(cost(true) - certain / 2) < 1e-9, true, "the earlier mob takes it one time in two")
        bench.equal(cost(false), 0, "a mob that acts later cannot take it in time")
        bench.equal(cost(true, nil, { 10, 9 }), 0, "a tile that leaves the other step open")
    end },
    { "blows counts each mob once inside the window", function()
        local crew = bench.crew()
        bench.mob(crew, 1, 10, 10, { acted = crew.now })
        bench.mob(crew, 2, 10, 12, { acted = crew.now })
        bench.mob(crew, 3, 3, 3, { acted = crew.now, aims = "other" })
        local view = danger.view(crew, "me")
        bench.equal(danger.blows(view, 10, 11, crew.now, crew.now + 1000), 2, "two beside")
        bench.equal(danger.blows(view, 10, 11, crew.now, crew.now + 500), 0, "before they act")
    end },
    { "threat counts the mobs that aim at me within reach", function()
        local crew = bench.crew()
        bench.mob(crew, 1, 10, 10)
        bench.mob(crew, 2, 10, 13)
        bench.mob(crew, 3, 11, 11, { aims = "other" })
        local view = danger.view(crew, "me")
        bench.equal(danger.threat(view, 10, 11, 2), 2, "threat")
    end },
    { "a tile's space counts the tiles within the radius by walking, counted when first asked", function()
        local open  = bench.open(21, 21)
        local walls = {}
        for y = 0, 20 do
            walls[#walls + 1] = { 12, y }
        end
        local split = bench.open(21, 21, walls)
        bench.equal(open.space[10 * 21 + 10], open.most, "the whole diamond in the open")
        bench.equal(open.space[0], 1 + 9 + 45, "a corner reaches a quarter of it")
        bench.equal(split.space[10 * 21 + 12], 0, "a wall has none")
        bench.equal(split.space[10 * 21 + 11] < open.space[10 * 21 + 11], true, "a wall cuts it off")
        bench.equal(open.space[21 * 21], nil, "off the map")
    end },
    { "a post is the open tile of its block farthest from a wall", function()
        local crew  = bench.crew(15, 15)
        local posts = field.posts(crew.field)
        bench.equal(#posts, 1, "one block")
        bench.equal(posts[1].x, 7, "middle column")
        bench.equal(posts[1].y, 7, "middle row")
    end },
    { "a post sees its whole block, even where the roomiest tile would leave a corner of it unseen", function()
        local crew  = bench.crew(30, 30)
        local posts = field.posts(crew.field)
        for _, post in ipairs(posts) do
            local x0, x1, y0, y1 = field.screen(crew.field, post.x, post.y)
            local left, top      = (post.x // field.SCREEN.width) * field.SCREEN.width, (post.y // field.SCREEN.height) * field.SCREEN.height
            local right, bottom  = math.min(left + field.SCREEN.width, 30) - 1, math.min(top + field.SCREEN.height, 30) - 1
            bench.equal(x0 <= left and x1 >= right and y0 <= top and y1 >= bottom, true, "post " .. post.index .. " covers its block")
        end
    end },
}
