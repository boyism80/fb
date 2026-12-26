local bench = require("test.bench")
local seek  = require("crew.seek")

local function member(name, class, level, promotion, hp, mp)
    return { name = name, class = class, level = level, promotion = promotion or 0, max_hp = hp or 1000, max_mp = mp or 1000 }
end

local function advert(name, members, near, revision)
    return { name = name, members = members, near = near ~= false, revision = revision or 1 }
end

return {
    { "an advert carries only the brief of each member, the poster first", function()
        local mine  = { self = { name = "me", class = "WARRIOR", level = 50, promotion = 1, max_hp = 900, max_mp = 100, money = 7 }, spells = { "x" } }
        local mate  = { self = { name = "mate", class = "POET", level = 52, max_hp = 500, max_mp = 800 } }
        local found = seek.advert(mine, { mate })
        bench.equal(#found, 2, "members")
        bench.equal(found[1].name, "me", "poster first")
        bench.equal(found[1].money, nil, "no money")
        bench.equal(found[2].promotion, 0, "missing promotion is zero")
    end },
    { "an advert carries what a ground estimate reads, and a profile rebuilt from it reads the same", function()
        local mine = {
            self   = { name = "me", class = "WARRIOR", level = 50, promotion = 1, max_hp = 900, max_mp = 100, defense = -20, hit = 7, dam = 9, int = 3, sip = 0.5, passes = true, money = 7 },
            spells = { { name = "strike", slot = 2, cooldown = 9 } },
            buffs  = { "ward" },
            gear   = { { type = "ARMOR", names = { "coat" } }, { type = "WEAPON", names = { "blade", "spare" } } },
            world  = { map = 5, x = 3, y = 4 },
        }
        local sent = seek.advert(mine, {})[1]
        bench.equal(sent.weapon, "blade", "the weapon in hand")
        bench.equal(sent.spells[1].cooldown, nil, "a spell goes as name and slot")
        local found = seek.profile(sent)
        bench.equal(found.self.defense, -20, "defense")
        bench.equal(found.self.sip, 0.5, "sip")
        bench.equal(found.self.passes, true, "a road by talk it may take")
        bench.equal(found.spells[1].name .. found.spells[1].slot, "strike2", "spell")
        bench.equal(found.buffs[1], "ward", "buff")
        bench.equal(found.gear[1].names[1], "blade", "weapon")
        bench.equal(found.world.map * 100 + found.world.x * 10 + found.world.y, 534, "place")
        bench.equal(seek.profile(seek.advert({ self = { name = "bare", class = "POET", level = 5 } }, {})[1]).gear, nil, "unknown gear stays unknown")
    end },
    { "two crews never merge and a full crew takes nobody", function()
        local a = { member("a", "WARRIOR", 50), member("b", "POET", 50) }
        local c = { member("c", "WARRIOR", 50), member("d", "POET", 50) }
        bench.equal(seek.fits(a, c), false, "crew and crew")
        bench.equal(seek.fits(a, { member("e", "MAGE", 50) }), true, "crew and one")
        local full = {}
        for index = 1, 8 do
            full[index] = member("m" .. index, "WARRIOR", 50)
        end
        bench.equal(seek.fits(full, { member("e", "MAGE", 50) }), false, "full crew")
    end },
    { "every member of both sides must be a peer", function()
        local crew = { member("a", "WARRIOR", 50), member("b", "POET", 44) }
        bench.equal(seek.fits(crew, { member("e", "MAGE", 49) }), true, "within five of both")
        bench.equal(seek.fits(crew, { member("e", "MAGE", 51) }), false, "seven above the poet")
        bench.equal(seek.fits(crew, { member("e", "MAGE", 49, 1) }), true, "another tier joins too")
    end },
    { "candidates are near, not barred, and ordered by level closeness then name", function()
        local mine    = { member("me", "WARRIOR", 50) }
        local adverts = {
            advert("far", { member("far", "POET", 50) }, false),
            advert("c", { member("c", "POET", 53) }),
            advert("b", { member("b", "POET", 51) }),
            advert("a", { member("a", "POET", 51) }),
            advert("shut", { member("shut", "POET", 50) }),
            advert("old", { member("old", "POET", 70) }),
        }
        local found   = seek.candidates(mine, adverts, function(entry)
            return entry.name == "shut"
        end)
        bench.equal(#found, 4, "count")
        bench.equal(found[1].name, "far", "one on another agent counts the same")
        bench.equal(found[2].name, "a", "second")
        bench.equal(found[3].name, "b", "third")
        bench.equal(found[4].name, "c", "fourth")
    end },
}
