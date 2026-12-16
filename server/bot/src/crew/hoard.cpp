#include <algorithm>
#include <cstdlib>
#include <fb/bot/crew/hoard.h>

using namespace fb::bot::crew;

hoard::den* hoard::find(uint32_t id)
{
    auto seated = _seats.find(id);
    if (seated == _seats.end())
        return nullptr;

    auto found = _dens.find(seated->second);
    return found != _dens.end() ? &found->second : nullptr;
}

void hoard::vacate(uint32_t id)
{
    auto seated = _seats.find(id);
    if (seated == _seats.end())
        return;

    auto found = _dens.find(seated->second);
    if (found != _dens.end())
    {
        found->second.present.erase(id);
        if (found->second.present.empty())
            _dens.erase(found);
    }
    _seats.erase(seated);
}

uint32_t hoard::tile(uint16_t x, uint16_t y)
{
    return (static_cast<uint32_t>(y) << 16) | x;
}

std::vector<hoard::pile> hoard::attend(uint32_t id, std::vector<std::string> crew, uint16_t map, int64_t now, int64_t ground, const watch& seen)
{
    std::sort(crew.begin(), crew.end());
    crew.erase(std::unique(crew.begin(), crew.end()), crew.end());

    auto joined = std::string{};
    for (auto& mate : crew)
    {
        joined += mate;
        joined += '\n';
    }

    auto lock   = std::lock_guard(_mutex);
    auto key    = seat{std::move(joined), map};
    auto seated = _seats.find(id);
    if (seated == _seats.end() || seated->second != key)
    {
        vacate(id);
        _seats.insert_or_assign(id, key);
    }

    auto& here = _dens[key];
    here.present.insert(id);

    auto lying = std::unordered_set<uint32_t>(seen.tiles.begin(), seen.tiles.end());
    auto taken = std::unordered_set<uint32_t>{};
    for (auto& found : seen.found)
    {
        auto at            = tile(found.x, found.y);
        auto [kept, fresh] = here.rows.try_emplace(at);
        auto& shown        = kept->second.shown;
        if (fresh)
        {
            shown.oid   = found.oid;
            shown.x     = found.x;
            shown.y     = found.y;
            shown.since = now;
        }
        shown.price = found.price;
        shown.worth = found.worth;
        kept->second.takers.insert_or_assign(seen.name, found.oids);
        kept->second.declined.erase(seen.name);
        taken.insert(at);
    }

    std::erase_if(here.rows, [&](const auto& pair) {
        auto& shown  = pair.second.shown;
        auto  inside = std::abs(static_cast<int>(shown.x) - seen.x) < seen.reach_x && std::abs(static_cast<int>(shown.y) - seen.y) < seen.reach_y;
        return now - shown.since >= ground || (inside && lying.contains(pair.first) == false);
    });

    auto result = std::vector<pile>{};
    for (auto& [at, kept] : here.rows)
    {
        if (lying.contains(at) && taken.contains(at) == false)
        {
            kept.declined.insert(seen.name);
            kept.takers.erase(seen.name);
        }

        if (kept.declined.contains(seen.name) || kept.takers.empty())
            continue;

        auto  mine  = kept.takers.find(seen.name);
        auto& shown = result.emplace_back(kept.shown);
        shown.oids  = mine != kept.takers.end() ? mine->second : kept.takers.begin()->second;
    }
    std::sort(result.begin(), result.end(), [](const pile& a, const pile& b) {
        return a.oid < b.oid;
    });
    return result;
}

void hoard::leave(uint32_t id)
{
    auto lock = std::lock_guard(_mutex);
    vacate(id);
}

void hoard::picked(uint32_t id, uint32_t oid)
{
    auto lock = std::lock_guard(_mutex);
    auto here = find(id);
    if (here != nullptr)
        std::erase_if(here->rows, [oid](const auto& pair) {
            return pair.second.shown.oid == oid;
        });
}
