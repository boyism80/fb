#include <algorithm>
#include <fb/bot/crew/herd.h>

using namespace fb::bot::crew;

herd::pen* herd::find(uint32_t id)
{
    auto seated = _seats.find(id);
    if (seated == _seats.end())
        return nullptr;

    auto found = _pens.find(seated->second);
    return found != _pens.end() ? &found->second : nullptr;
}

void herd::vacate(uint32_t id)
{
    auto seated = _seats.find(id);
    if (seated == _seats.end())
        return;

    auto found = _pens.find(seated->second);
    if (found != _pens.end())
    {
        found->second.present.erase(id);
        for (auto& [oid, kept] : found->second.mobs)
            kept.watchers.erase(id);

        if (found->second.present.empty())
            _pens.erase(found);
    }
    _seats.erase(seated);
}

herd::view herd::attend(uint32_t id, std::vector<std::string> crew, uint16_t map, int64_t now, int64_t stale, const std::vector<sighting>& sights)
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

    auto& here = _pens[key];
    auto& told = here.present.try_emplace(id, size_t{0}).first->second;
    for (auto& [oid, kept] : here.mobs)
        kept.watchers.erase(id);

    for (auto& sight : sights)
    {
        if (buried(here, sight.oid, sight.shown))
            continue;

        auto [found, fresh] = here.mobs.try_emplace(sight.oid);
        auto& kept          = found->second;
        if (fresh)
        {
            kept.acted = sight.acted.value_or(now - sight.speed);
        }
        else if (sight.acted.has_value() && sight.acted.value() != kept.acted)
        {
            auto gap   = sight.acted.value() - kept.acted;
            auto known = _cadence.find(sight.kind);
            if (gap >= sight.speed && gap < (known != _cadence.end() ? known->second : 2 * sight.speed))
                _cadence.insert_or_assign(sight.kind, gap);

            auto pace = _cadence.find(sight.kind);
            if (pace != _cadence.end() && gap >= pace->second && gap < 2 * pace->second)
            {
                auto& late  = _lateness[sight.kind];
                late.total += gap - pace->second;
                late.count++;
            }

            kept.acted = sight.acted.value();
        }

        auto effects = std::move(kept.seen.effects);
        kept.seen    = sight;
        for (auto& [effect, at] : effects)
        {
            auto [shown, added] = kept.seen.effects.try_emplace(effect, at);
            if (added == false)
                shown->second = std::max(shown->second, at);
        }
        for (auto& [effect, at] : sight.chants)
        {
            auto [sung, added] = kept.chants.try_emplace(effect, chant{at, std::nullopt});
            if (added == false && at - sung->second.at >= sight.speed)
                sung->second = chant{at, sung->second.at};
        }
        kept.watchers.insert(id);
    }

    auto result = view{};
    result.fallen.assign(here.fallen.begin() + told, here.fallen.end());
    told = here.fallen.size();
    for (auto& [oid, kept] : here.mobs)
    {
        std::erase_if(kept.hexes, [now, stale](const auto& pair) {
            return pair.second.laid ? pair.second.ends <= now : pair.second.at <= stale;
        });

        if (kept.watchers.empty())
        {
            result.unseen.push_back(oid);
            continue;
        }

        auto known  = _cadence.find(kept.seen.kind);
        kept.period = known != _cadence.end() ? known->second : kept.seen.speed;
        auto late   = _lateness.find(kept.seen.kind);
        kept.lag    = late != _lateness.end() ? late->second.total / late->second.count : 0;
        result.watched.push_back(kept);
    }
    return result;
}

bool herd::buried(const pen& here, uint32_t oid, int64_t shown)
{
    auto found = here.buried.find(oid);
    return found != here.buried.end() && shown <= found->second;
}

void herd::leave(uint32_t id)
{
    auto lock = std::lock_guard(_mutex);
    vacate(id);
}

void herd::casting(uint32_t id, uint32_t oid, const std::string& spell, int64_t at)
{
    auto lock = std::lock_guard(_mutex);
    auto here = find(id);
    if (here == nullptr)
        return;

    auto kept = here->mobs.find(oid);
    if (kept == here->mobs.end())
        return;

    auto found = kept->second.hexes.find(spell);
    if (found == kept->second.hexes.end() || found->second.laid == false || found->second.ends <= at)
        kept->second.hexes.insert_or_assign(spell, hex{false, at, 0});
}

void herd::laid(uint32_t id, uint32_t oid, const std::string& spell, int64_t ends)
{
    auto lock = std::lock_guard(_mutex);
    auto here = find(id);
    if (here == nullptr)
        return;

    auto kept = here->mobs.find(oid);
    if (kept == here->mobs.end())
        return;

    auto& known = kept->second.hexes[spell];
    if (ends > known.at)
        known = hex{true, known.at, ends};
}

void herd::dealt(uint32_t id, uint32_t by, const std::unordered_map<uint32_t, int64_t>& amounts)
{
    auto lock = std::lock_guard(_mutex);
    auto here = find(id);
    if (here == nullptr)
        return;

    for (auto& [oid, amount] : amounts)
    {
        auto found = here->mobs.find(oid);
        if (found == here->mobs.end())
            continue;

        if (amount > 0)
            found->second.dealt.insert_or_assign(by, amount);
        else
            found->second.dealt.erase(by);
    }
}

void herd::felled(uint32_t id, uint32_t oid, int64_t shown, int64_t at)
{
    auto lock = std::lock_guard(_mutex);
    auto here = find(id);
    if (here == nullptr || buried(*here, oid, shown))
        return;

    auto kept = here->mobs.find(oid);
    if (kept == here->mobs.end())
        return;

    here->buried.insert_or_assign(oid, at);
    here->fallen.push_back(loss{oid, kept->second.seen.kind, at});
    here->mobs.erase(kept);
}

void herd::littered(uint32_t id, uint32_t oid, litter item)
{
    auto lock = std::lock_guard(_mutex);
    auto here = find(id);
    if (here != nullptr)
        here->litters.insert_or_assign(oid, std::move(item));
}

std::string herd::litter_name(uint32_t id, uint32_t oid, uint16_t x, uint16_t y, uint16_t look, uint8_t color)
{
    auto lock = std::lock_guard(_mutex);
    auto here = find(id);
    if (here == nullptr)
        return {};

    auto found = here->litters.find(oid);
    if (found == here->litters.end())
        return {};

    auto& item = found->second;
    auto  same = item.x == x && item.y == y && item.look == look && item.color == color;
    return same ? item.name : std::string{};
}
