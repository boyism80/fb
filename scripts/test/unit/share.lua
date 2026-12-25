local bench = require("test.bench")
local share = require("crew.share")

local function member(name, max_mp, bottles, corpse, spells)
    return {
        self    = { name = name, max_mp = max_mp },
        spells  = spells or {},
        bottles = bottles,
        corpse  = corpse,
        world   = { map = 1 },
    }
end

local CHARGE = { { name = "공력증강" } }
local FELL   = { map = 7, x = 3, y = 4, fell = 1 }

return {
    { "only bottles that give mana and no health count, by their plain name", function()
        local found = share.bottles({ { name = "동동주 [200]" }, { name = "홍주 [37]" }, { name = "동치미" }, { name = "노란비서 [3]" } })
        bench.equal(#found, 2, "bottles")
        bench.equal(found[1], "동동주", "first")
        bench.equal(found[2], "홍주", "second")
    end },
    { "a charge holder needs the mana of its charge, anyone else its whole mana", function()
        bench.equal(share.need(member("a", 5000, {}, nil, CHARGE)), 30, "charge")
        bench.equal(share.need(member("b", 1200, {}, nil)), 1200, "whole")
    end },
    { "the first living member by name that lost nothing buys one bottle for each mate that lost its own", function()
        local team = { member("b", 5000, { "동동주" }, nil, CHARGE), member("a", 1200, {}, FELL), member("c", 900, { "홍주" }) }
        local buys = share.buys("b", team, 0)
        bench.equal(#buys, 1, "one mate")
        bench.equal(buys[1], 1200, "its need")
        bench.equal(#share.buys("c", team, 0), 0, "not the buyer")
        bench.equal(#share.buys("b", team, 1), 0, "a spare bottle is already carried")
        bench.equal(#share.buys("a", team, 0), 0, "the one that lost it buys nothing")
        team[1].shared = { a = share.where(team[2]) }
        bench.equal(#share.buys("b", team, 0), 0, "a mate already handed a bottle for that fall is not bought for again")
        team[2].corpse = { map = team[2].corpse.map, x = team[2].corpse.x, y = team[2].corpse.y, fell = 2 }
        bench.equal(#share.buys("b", team, 0), 1, "a later fall is a new need")
        team[2].bottles = { "홍주" }
        bench.equal(#share.buys("b", team, 0), 0, "a mate with a bottle lost nothing")
    end },
    { "a member with a spare bottle hands the one that suits the mate and keeps another", function()
        local poet  = member("p", 5000, { "동동주", "홍주" }, nil, CHARGE)
        local deals = share.plan({ poet, member("w", 1200, {}, FELL) })
        bench.equal(#deals, 1, "one deal")
        bench.equal(deals[1].from, "p", "giver")
        bench.equal(deals[1].to, "w", "taker")
        bench.equal(deals[1].item, "홍주", "the larger sip for the one that uses it")
        bench.equal(deals[1].spot.map, 1, "where the taker stands")
        local back = share.plan({ member("w", 1200, { "동동주", "홍주" }), member("p", 5000, {}, FELL, CHARGE) })
        bench.equal(back[1].item, "동동주", "a charge wastes anything larger")
        bench.equal(share.due(deals, "w").from, "p", "the taker is part of it")
        bench.equal(share.due(deals, "x"), nil, "nobody else")
    end },
    { "nothing is handed over by a member with one bottle, to a mate that has one, or twice for the same fall", function()
        bench.equal(#share.plan({ member("p", 5000, { "동동주" }, nil, CHARGE), member("w", 1200, {}, FELL) }), 0, "one bottle is kept")
        bench.equal(#share.plan({ member("p", 5000, { "동동주", "홍주" }, nil, CHARGE), member("w", 1200, { "홍주" }, FELL) }), 0, "the mate has one")
        bench.equal(#share.plan({ member("p", 5000, { "동동주", "홍주" }, nil, CHARGE), member("w", 1200, {}) }), 0, "the mate did not fall")
        local tried  = member("p", 5000, { "동동주", "홍주" }, nil, CHARGE)
        tried.shared = { w = "7:3:4:1" }
        bench.equal(#share.plan({ tried, member("w", 1200, {}, FELL) }), 0, "tried once for this fall")
        tried.shared = { w = "7:3:4:0" }
        bench.equal(#share.plan({ tried, member("w", 1200, {}, FELL) }), 1, "another fall is another try")
    end },
    { "two mates that fell are served by two givers, one bottle each", function()
        local deals = share.plan({
            member("a", 1200, {}, FELL),
            member("b", 900, {}, FELL),
            member("c", 5000, { "동동주", "홍주" }, nil, CHARGE),
            member("d", 5000, { "동동주", "홍주", "홍주" }, nil, CHARGE),
        })
        bench.equal(#deals, 2, "deals")
        bench.equal(deals[1].from .. deals[1].to, "ca", "first")
        bench.equal(deals[2].from .. deals[2].to, "db", "second")
    end },
}
