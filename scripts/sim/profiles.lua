local sheet  = require("crew.sheet")
local online = require("integration.scenarios.brain.state.profiles")

local RANKS = {
    WARRIOR = { "전사", "검객", "검제", "검황", "검성" },
    MAGE = { "주술사", "술사", "현사", "현인", "현자" },
    ROGUE = { "도적", "자객", "진검", "귀검", "태성" },
    POET = { "도사", "도인", "명인", "진인", "진선" }
}

local classes = {}
for class, names in pairs(RANKS) do
    for rank, name in ipairs(names) do
        classes[name] = { class = class, promotion = rank - 1 }
    end
end

local items = {}
for _, item in pairs(sheet.read("item")) do
    items[item.name] = item
end

local function dressed(source)
    local rank    = assert(classes[source.class], "unknown class " .. source.class)
    local profile = {
        class = rank.class,
        promotion = rank.promotion,
        level = source.level,
        hp = source.hp,
        mp = source.mp,
        str = source.str,
        int = source.int,
        dex = source.dex,
        defense = 0,
        hit = 0,
        dam = 0,
        regen = 0,
        spells = source.spells
    }
    local hp, mp  = 0, 0
    for slot, name in pairs(source.gear or {}) do
        local item      = assert(items[name], "unknown item " .. name)
        profile.hp      = profile.hp + (item.base_hp or 0)
        profile.mp      = profile.mp + (item.base_mp or 0)
        profile.str     = profile.str + (item.strength or 0)
        profile.int     = profile.int + (item.intelligence or 0)
        profile.dex     = profile.dex + (item.dexterity or 0)
        profile.defense = profile.defense - (item.defense or 0)
        profile.hit     = profile.hit + (item.hit or 0)
        profile.dam     = profile.dam + (item.damage or 0)
        profile.regen   = profile.regen + (item.healing_cycle or 0)
        hp, mp          = hp + (item.hp_percentage or 0), mp + (item.mp_percentage or 0)
        if slot == "WEAPON" then
            profile.weapon = { id = item.id, name = item.name, dress = item.dress, sound = item.sound, small = item.damage_small, large = item.damage_large }
        end
    end
    profile.hp = math.floor(profile.hp * (100 + hp) / 100)
    profile.mp = math.floor(profile.mp * (100 + mp) / 100)
    return profile
end

local profiles = {}
for _, source in ipairs(online) do
    profiles[source.name] = dressed(source)
end

return profiles
