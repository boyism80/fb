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
