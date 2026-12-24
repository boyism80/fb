local sheet    = require("crew.sheet")
local supplies = require("crew.data.items")
local teleport = require("crew.data.teleport")

local WEARABLE = { WEAPON = true, ARMOR = true, SHIELD = true, HELMET = true, RING = true, AUXILIARY = true }
local RECOVERY = { "hp", "mp", "hp_ratio", "mp_ratio", "hp_full", "mp_full" }
local SERVICES = { REPAIR = 0x01, DEPOSIT_MONEY = 0x04 }
local WINDOWLESS = { ["미궁카드패판매상"] = true }

local function spawned()
    local placed = {}
    for _, spawns in pairs(sheet.read("npc_spawn")) do
        for _, spawn in ipairs(spawns) do
            placed[spawn.npc] = true
        end
    end
    local npcs = {}
    for _, npc in pairs(sheet.read("npc")) do
        if placed[npc.id] and WINDOWLESS[npc.name] == nil then
            npcs[#npcs + 1] = npc
        end
    end
    return npcs
end

local function stocked(name)
    local effect = supplies[name] or {}
    for _, key in ipairs(RECOVERY) do
        if effect[key] ~= nil then
            return true
        end
    end
    for _, item in ipairs(teleport.items) do
        if item.returns == true and item.name == name then
            return true
        end
    end
    return false
end

local function serves(interaction, service)
    local bit = SERVICES[service]
    if math.type(interaction) == "integer" then
        return interaction & bit == bit
    end
    return type(interaction) == "string" and interaction:find(service, 1, true) ~= nil
end

local function listed(entry, npc)
    for _, name in ipairs(entry.npcs) do
        if name == npc then
            return
        end
    end
    entry.npcs[#entry.npcs + 1] = npc
end

local function sorted(entries)
    for _, entry in pairs(entries) do
        table.sort(entry.npcs)
    end
    return entries
end

local function build()
    local items, sells, buys               = sheet.read("item"), sheet.read("sell"), sheet.read("buy")
    local shops, outfits, buyers, services = {}, {}, {}, { REPAIR = {}, DEPOSIT_MONEY = {} }
    local aisles, stacked                  = {}, {}
    for _, item in pairs(items) do
        stacked[item.name] = (item.capacity or 1) > 1 or nil
    end
    for _, npc in ipairs(spawned()) do
        for aisle, sell in ipairs(npc.sell or {}) do
            for _, entry in ipairs(sells[tostring(sell)] or {}) do
                local item = items[tostring(entry.item)]
                if item ~= nil and #npc.sell > 1 then
                    aisles[npc.name]            = aisles[npc.name] or {}
                    aisles[npc.name][item.name] = aisles[npc.name][item.name] or aisle
                end
                local price = item ~= nil and (entry.price or item.price) or nil
                if item ~= nil and WEARABLE[item.type] then
                    outfits[item.name] = outfits[item.name] or { type = item.type, price = price, npcs = {} }
                    outfits[item.name].price = math.min(outfits[item.name].price, price)
                    listed(outfits[item.name], npc.name)
                elseif item ~= nil and stocked(item.name) then
                    shops[item.name] = shops[item.name] or { price = price, capacity = item.capacity, uses = item.type == "PACKAGE" and (item.durability or 1) or 1, npcs = {} }
                    shops[item.name].price = math.min(shops[item.name].price, price)
                    listed(shops[item.name], npc.name)
                end
            end
        end
        for _, entry in pairs(npc.buy ~= nil and buys[tostring(npc.buy)] or {}) do
            local item = items[tostring(entry.item)]
            if item ~= nil then
                local price = entry.price or item.price // 2
                buyers[item.name] = buyers[item.name] or { price = price, npcs = {} }
                buyers[item.name].price = math.max(buyers[item.name].price, price)
                listed(buyers[item.name], npc.name)
            end
        end
        for service, names in pairs(services) do
            if serves(npc.interaction, service) and names[npc.name] == nil then
                names[npc.name]   = true
                names[#names + 1] = npc.name
            end
        end
    end
    for _, names in pairs(services) do
        table.sort(names)
    end
    return {
        shops   = sorted(shops),
        outfits = sorted(outfits),
        buyers  = sorted(buyers),
        menders = { table.unpack(services.REPAIR) },
        bankers = { table.unpack(services.DEPOSIT_MONEY) },
        aisles  = aisles,
        stacked = stacked,
    }
end

return build()
