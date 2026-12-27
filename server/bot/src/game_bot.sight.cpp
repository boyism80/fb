#include <fb/bot/game_bot.h>

#include <algorithm>
#include <cstdint>
#include <iterator>
#include <mutex>
#include <vector>
#include <string>
#include <string_view>
#include <unordered_map>

using namespace fb::bot;

constexpr size_t EVENT_CAPACITY = 512;
constexpr auto   OMEN_SPAN      = std::chrono::milliseconds(20);

void game_bot::sight::show(uint32_t oid, const point<uint16_t>& position, uint16_t look, uint8_t color, std::string_view name)
{
    auto found     = this->_entries.find(oid);
    auto percent   = found != this->_entries.end() ? found->second.percent : uint8_t{100};
    auto acted     = found != this->_entries.end() ? found->second.acted : std::nullopt;
    auto direction = found != this->_entries.end() ? found->second.direction : std::nullopt;
    auto effects   = found != this->_entries.end() ? found->second.effects : std::map<uint8_t, std::chrono::steady_clock::time_point>{};
    auto chants    = found != this->_entries.end() ? found->second.chants : std::map<uint8_t, std::chrono::steady_clock::time_point>{};
    auto shown     = found != this->_entries.end() ? found->second.shown : std::chrono::steady_clock::now();
    if (look >= ITEM_LOOK || (found != this->_entries.end() && found->second.look >= ITEM_LOOK))
        this->_revision++;

    auto known = std::string(name);
    if (look >= ITEM_LOOK && found != this->_entries.end() && found->second.position == position && found->second.look == look)
    {
        known = found->second.name;
    }
    else if (look >= ITEM_LOOK)
    {
        auto dropped = std::find_if(this->_dropped.begin(), this->_dropped.end(), [&](const auto& item) {
            return item.position == position && item.look == look && item.color == color;
        });
        if (dropped != this->_dropped.end())
        {
            known = std::move(dropped->name);
            this->_dropped.erase(dropped);
        }
    }

    this->_entries.insert_or_assign(oid, entry{oid, position, look, color, std::move(known), percent, acted, direction, std::move(effects), std::move(chants), shown});
    this->_dead.erase(oid);
}

void game_bot::sight::trace(uint32_t oid)
{
    if (this->_omen.has_value() == false || this->_omen->oid == oid)
        return;

    auto omen   = this->_omen.value();
    this->_omen = std::nullopt;

    auto found = this->_entries.find(oid);
    if (found == this->_entries.end() || found->second.name.empty() == false || std::chrono::steady_clock::now() - omen.at > OMEN_SPAN)
        return;

    found->second.chants[omen.effect] = omen.at;
}

void game_bot::sight::move(uint32_t oid, const point<uint16_t>& position)
{
    this->trace(oid);
    auto found = this->_entries.find(oid);
    if (found == this->_entries.end())
        return;

    found->second.position = position;
    found->second.acted    = std::chrono::steady_clock::now();
}

void game_bot::sight::act(uint32_t oid)
{
    this->trace(oid);
    auto found = this->_entries.find(oid);
    if (found == this->_entries.end())
        return;

    found->second.acted = std::chrono::steady_clock::now();
}

void game_bot::sight::affect(uint32_t oid, uint8_t effect)
{
    auto now    = std::chrono::steady_clock::now();
    auto found  = this->_entries.find(oid);
    this->_omen = found == this->_entries.end() || found->second.name.empty() == false ? std::optional(omen{oid, effect, now}) : std::nullopt;
    if (found == this->_entries.end())
        return;

    found->second.effects[effect] = now;
}

void game_bot::sight::face(uint32_t oid, DIRECTION direction)
{
    this->trace(oid);
    auto found = this->_entries.find(oid);
    if (found == this->_entries.end())
        return;

    found->second.direction = direction;
}

void game_bot::sight::hurt(uint32_t oid, uint8_t percent)
{
    auto found = this->_entries.find(oid);
    if (found == this->_entries.end())
        return;

    found->second.percent = percent;
}

void game_bot::sight::hide(uint32_t oid)
{
    auto found = this->_entries.find(oid);
    if (found == this->_entries.end())
        return;

    if (found->second.look >= ITEM_LOOK)
        this->_revision++;

    this->_entries.erase(found);
}

void game_bot::sight::die(uint32_t oid)
{
    auto found = this->_entries.find(oid);
    if (found != this->_entries.end())
    {
        auto tile = (static_cast<uint32_t>(found->second.position.y) << 16) | found->second.position.x;
        this->_fallen.insert_or_assign(tile, found->second);
        this->_entries.erase(found);
        this->_revision++;
    }
    this->_dead.insert(oid);
}

void game_bot::sight::drop(const point<uint16_t>& position, uint16_t look, uint8_t color, std::string_view name)
{
    this->_dropped.push_back({position, look, color, std::string(name)});
}

void game_bot::sight::clear()
{
    this->_dropped.clear();
    this->_entries.clear();
    this->_dead.clear();
    this->_fallen.clear();
    this->_omen = std::nullopt;
    this->_revision++;
}

bool game_bot::sight::dead(uint32_t oid) const
{
    return this->_dead.contains(oid);
}

const game_bot::sight::entry* game_bot::sight::fallen(const point<uint16_t>& position) const
{
    auto found = this->_fallen.find((static_cast<uint32_t>(position.y) << 16) | position.x);
    return found != this->_fallen.end() ? &found->second : nullptr;
}

std::optional<point<uint16_t>> game_bot::sight::landed(const point<uint16_t>& near_by, std::chrono::steady_clock::time_point since) const
{
    auto piles = std::map<std::pair<uint16_t, uint16_t>, int>{};
    for (auto& [_, entry] : this->_entries)
    {
        if (entry.look >= ITEM_LOOK && entry.shown >= since && std::abs(entry.position.x - near_by.x) + std::abs(entry.position.y - near_by.y) <= 1)
            piles[{entry.position.x, entry.position.y}]++;
    }

    auto rank = [&](const auto& pile) {
        auto& [at, count] = pile;
        return std::pair{std::abs(at.first - near_by.x) + std::abs(at.second - near_by.y), -count};
    };
    auto found = std::min_element(piles.begin(), piles.end(), [&](const auto& left, const auto& right) {
        return rank(left) < rank(right);
    });
    if (found == piles.end())
        return std::nullopt;

    return point<uint16_t>{found->first.first, found->first.second};
}

const std::unordered_map<uint32_t, game_bot::sight::entry>& game_bot::sight::entries() const
{
    return this->_entries;
}

uint64_t game_bot::sight::revision() const
{
    return this->_revision;
}

void game_bot::events::push(entry value)
{
    auto lock = std::lock_guard(this->_mutex);
    if (this->_entries.size() >= EVENT_CAPACITY)
        this->_entries.pop_front();

    this->_entries.push_back(std::move(value));
}

std::vector<game_bot::events::entry> game_bot::events::take()
{
    auto lock    = std::lock_guard(this->_mutex);
    auto entries = std::vector<entry>(std::make_move_iterator(this->_entries.begin()), std::make_move_iterator(this->_entries.end()));
    this->_entries.clear();
    return entries;
}
