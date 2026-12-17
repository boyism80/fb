#include <fb/bot/brain/atlas.h>

#include <fb/config.h>
#include <fb/logger.h>

#include <algorithm>
#include <array>
#include <cstdlib>
#include <chrono>
#include <deque>
#include <filesystem>
#include <format>
#include <fstream>
#include <iterator>
#include <limits>
#include <mutex>
#include <queue>
#include <random>
#include <system_error>
#include <tuple>
#include <utility>

using namespace fb::bot;
using namespace fb::model;
using namespace fb::model::enum_value;

bool atlas::grid::movable(const position& at) const
{
    if (at.x >= this->width || at.y >= this->height)
        return false;

    return this->blocked[at.y * this->width + at.x] == false;
}

bool atlas::grid::passable(const position& from, DIRECTION direction) const
{
    auto to    = atlas::forward(from, direction);
    auto leave = uint8_t{0};
    auto enter = uint8_t{0};
    switch (direction)
    {
    case DIRECTION::LEFT:
        leave = fb::sobj_tbl_file::WEST;
        enter = fb::sobj_tbl_file::EAST;
        break;

    case DIRECTION::TOP:
        leave = fb::sobj_tbl_file::NORTH;
        enter = fb::sobj_tbl_file::SOUTH;
        break;

    case DIRECTION::RIGHT:
        leave = fb::sobj_tbl_file::EAST;
        enter = fb::sobj_tbl_file::WEST;
        break;

    case DIRECTION::BOTTOM:
        leave = fb::sobj_tbl_file::SOUTH;
        enter = fb::sobj_tbl_file::NORTH;
        break;
    }

    if (from.x >= this->width || from.y >= this->height || this->movable(to) == false)
        return false;

    if ((this->collisions[from.y * this->width + from.x] & leave) != 0)
        return false;

    return (this->collisions[to.y * this->width + to.x] & enter) == 0;
}

uint32_t atlas::grid::region(const position& at) const
{
    if (at.x >= this->width || at.y >= this->height || this->regions.empty())
        return 0;

    return this->regions[at.y * this->width + at.x];
}

atlas::grid::footing atlas::grid::standing(const position& at) const
{
    auto found = footing{};
    auto own   = this->region(at);
    if (own != 0)
    {
        found.regions[found.count++] = own;
    }
    else if (this->movable(at))
    {
        for (auto direction : {DIRECTION::LEFT, DIRECTION::TOP, DIRECTION::RIGHT, DIRECTION::BOTTOM})
        {
            auto beside = this->region(atlas::forward(at, direction));
            auto last   = found.regions.begin() + found.count;
            if (beside != 0 && std::find(found.regions.begin(), last, beside) == last && this->passable(at, direction))
                found.regions[found.count++] = beside;
        }
    }

    if (found.count == 0)
        found.regions[found.count++] = ANYWHERE;
    return found;
}

atlas::atlas(const std::string& maps_path, const fb::sobj_tbl_file& sobj) :
    _maps_path(maps_path),
    _sobj(sobj)
{
    auto warps  = table::warp;
    auto worlds = table::world;
    for (auto& [id, entries] : warps)
    {
        auto size = this->extent(static_cast<uint16_t>(id));
        for (auto& entry : entries)
        {
            if (size.has_value() && (entry.before.x >= size->x || entry.before.y >= size->y))
                continue;

            this->_warp_tiles[static_cast<uint16_t>(id)].insert((entry.before.y << 16) | entry.before.x);

            auto base = warp{static_cast<uint16_t>(id), entry.before, 0, {}};
            for (auto& condition : entry.condition)
            {
                if (condition.header != DSL::level)
                    continue;

                auto level     = fb::model::dsl::level(condition.params);
                base.min_level = std::max(base.min_level, level.min.value_or(0));
                base.max_level = std::min(base.max_level, level.max.value_or(0xFF));
            }

            if (entry.dest.header == DSL::map)
            {
                auto params = fb::model::dsl::map(entry.dest.params);
                auto hop    = base;
                hop.dest    = static_cast<uint16_t>(params.id);
                hop.after   = position(params.x, params.y);
                this->_warps[static_cast<uint16_t>(id)].push_back(hop);
            }
            else if (entry.dest.header == DSL::world)
            {
                auto params = fb::model::dsl::world(entry.dest.params);
                auto nodes  = worlds->find(params.id);
                auto from   = nodes != nullptr ? nodes->find(params.index) : nullptr;
                if (from == nullptr)
                    continue;

                for (auto& [link, to] : *nodes)
                {
                    if (link == params.index || to.group != from->group)
                        continue;

                    auto hop       = base;
                    hop.dest       = static_cast<uint16_t>(to.map);
                    hop.after      = to.position;
                    hop.world      = params.id;
                    hop.world_from = params.index;
                    hop.world_to   = link;
                    this->_warps[static_cast<uint16_t>(id)].push_back(hop);
                }
            }
        }
    }

    auto incoming = std::unordered_map<uint16_t, uint32_t>{};
    auto reverse  = std::unordered_map<uint16_t, std::vector<uint16_t>>{};
    for (auto& [map, hops] : this->_warps)
    {
        for (auto& hop : hops)
        {
            incoming[hop.dest]++;
            reverse[hop.dest].push_back(map);
        }
    }

    auto hub = std::max_element(incoming.begin(), incoming.end(), [](const auto& lhs, const auto& rhs) {
        return lhs.second < rhs.second;
    });
    if (hub != incoming.end())
    {
        auto reach = [](uint16_t start, const auto& next) {
            auto visited = std::unordered_set<uint16_t>{start};
            auto queue   = std::queue<uint16_t>{};
            queue.push(start);
            while (queue.empty() == false)
            {
                auto current = queue.front();
                queue.pop();
                for (auto neighbor : next(current))
                {
                    if (visited.insert(neighbor).second)
                        queue.push(neighbor);
                }
            }
            return visited;
        };

        auto forward  = reach(hub->first, [this](uint16_t map) {
            auto dests = std::vector<uint16_t>{};
            auto found = this->_warps.find(map);
            if (found != this->_warps.end())
            {
                for (auto& hop : found->second)
                {
                    dests.push_back(hop.dest);
                }
            }
            return dests;
        });
        auto backward = reach(hub->first, [&reverse](uint16_t map) {
            auto found = reverse.find(map);
            return found != reverse.end() ? found->second : std::vector<uint16_t>{};
        });

        for (auto& [map, hops] : this->_warps)
        {
            if (forward.contains(map) == false || backward.contains(map) == false)
                continue;

            std::erase_if(hops, [&forward, &backward](const warp& hop) {
                return forward.contains(hop.dest) == false || backward.contains(hop.dest) == false;
            });
        }
    }

    auto spawns = table::mob_spawn;
    for (auto& [id, entries] : spawns)
    {
        for (auto& entry : entries)
        {
            this->_spawns[static_cast<uint16_t>(id)].push_back(
                spawn{entry.mob, entry.begin, entry.end, entry.count, static_cast<uint64_t>(static_cast<std::chrono::milliseconds>(entry.rezen).count())});
        }
    }

    auto mobs  = table::mob;
    auto drops = table::drop;
    for (auto& [id, model] : mobs)
    {
        if (drops->contains(model.drop) == false)
            continue;

        for (auto& dsl : drops[model.drop].dsl)
        {
            if (dsl.header == fb::model::enum_value::DSL::item)
                this->_drops[id].insert(fb::model::dsl::item(dsl.params).id);
        }
    }

    for (auto& [map, entries] : this->_spawns)
    {
        this->_ranks.insert({map, this->_ranks.size()});
        auto seen = std::unordered_set<std::string>{};
        for (auto& entry : entries)
        {
            auto model = mobs->find(entry.mob);
            if (model != nullptr && seen.insert(fb::model::text(model->name)).second)
                this->_habitats[fb::model::text(model->name)].push_back(map);
        }
    }

    auto npcs     = table::npc;
    auto dwelling = table::npc_spawn;
    auto order    = size_t{0};
    for (auto& [map, entries] : dwelling)
    {
        for (auto& entry : entries)
        {
            auto model = npcs->find(entry.npc);
            if (model != nullptr)
            {
                this->_dwellers[fb::model::text(model->name)].push_back(dweller{
                    order,
                    static_cast<uint16_t>(map),
                    position{entry.position.x, entry.position.y},
                    fb::model::text(model->name)
                });
            }
            order++;
        }
    }

    fb::logger::info("brain atlas: warp_maps={} spawn_maps={}", this->_warps.size(), this->_spawns.size());
}

std::vector<uint16_t> atlas::habitats(const std::unordered_set<std::string>& names) const
{
    auto result = std::vector<uint16_t>{};
    auto added  = std::unordered_set<uint16_t>{};
    for (auto& name : names)
    {
        auto found = this->_habitats.find(name);
        if (found == this->_habitats.end())
            continue;

        for (auto map : found->second)
        {
            if (added.insert(map).second)
                result.push_back(map);
        }
    }
    std::sort(result.begin(), result.end(), [this](uint16_t left, uint16_t right) {
        return this->_ranks.at(left) < this->_ranks.at(right);
    });
    return result;
}

std::vector<atlas::dweller> atlas::dwellers(const std::unordered_set<std::string>& names) const
{
    auto result = std::vector<dweller>{};
    for (auto& name : names)
    {
        auto found = this->_dwellers.find(name);
        if (found != this->_dwellers.end())
            result.insert(result.end(), found->second.begin(), found->second.end());
    }
    std::sort(result.begin(), result.end(), [](const dweller& left, const dweller& right) {
        return left.order < right.order;
    });
    return result;
}

const atlas& atlas::get()
{
    static auto once     = std::once_flag{};
    static auto instance = std::unique_ptr<atlas>{};
    std::call_once(once, [] {
        auto sobj = fb::sobj_tbl_file{};
        sobj.load(fb::config<std::string>("brain:sobj", "../game/SObj.tbl"));
        instance = std::unique_ptr<atlas>(new atlas(fb::config<std::string>("brain:maps", "../game/maps"), sobj));
    });
    return *instance;
}

uint64_t atlas::gate(uint16_t map, const position& at)
{
    return (static_cast<uint64_t>(map) << 32) | (static_cast<uint64_t>(at.y) << 16) | at.x;
}

atlas::position atlas::forward(const position& from, DIRECTION direction)
{
    auto to = from;
    switch (direction)
    {
    case DIRECTION::LEFT:
        to.x = static_cast<uint16_t>(from.x - 1);
        break;

    case DIRECTION::TOP:
        to.y = static_cast<uint16_t>(from.y - 1);
        break;

    case DIRECTION::RIGHT:
        to.x = static_cast<uint16_t>(from.x + 1);
        break;

    case DIRECTION::BOTTOM:
        to.y = static_cast<uint16_t>(from.y + 1);
        break;
    }
    return to;
}

std::optional<atlas::position> atlas::extent(uint16_t map) const
{
    auto file   = std::ifstream(std::format("{}/{:06}.map", this->_maps_path, map), std::ios::binary);
    auto header = std::array<uint8_t, 4>{};
    if (file.is_open() == false || file.read(reinterpret_cast<char*>(header.data()), header.size()).good() == false)
        return std::nullopt;

    auto size = position(static_cast<uint16_t>((header[0] << 8) | header[1]), static_cast<uint16_t>((header[2] << 8) | header[3]));
    if (size.x == 0 || size.y == 0)
        return std::nullopt;

    return size;
}

const atlas::grid* atlas::find_grid(uint16_t map) const
{
    auto lock  = std::lock_guard(this->_mutex);
    auto found = this->_grids.find(map);
    if (found != this->_grids.end())
        return found->second.get();

    auto& slot  = this->_grids[map];
    auto  file  = std::ifstream(std::format("{}/{:06}.map", this->_maps_path, map), std::ios::binary);
    auto  bytes = file.is_open() ? std::vector<uint8_t>(std::istreambuf_iterator<char>(file), {}) : std::vector<uint8_t>{};
    if (bytes.size() < 4)
        return nullptr;

    auto loaded    = std::make_unique<grid>();
    loaded->width  = static_cast<uint16_t>((bytes[0] << 8) | bytes[1]);
    loaded->height = static_cast<uint16_t>((bytes[2] << 8) | bytes[3]);
    auto size      = static_cast<size_t>(loaded->width) * loaded->height;
    if (size == 0 || bytes.size() < 4 + size * 4)
        return nullptr;

    loaded->blocked    = std::vector<bool>(size, false);
    loaded->collisions = std::vector<uint8_t>(size, 0);
    for (size_t i = 0; i < size; i++)
    {
        auto offset           = 4 + i * 4;
        auto tile             = static_cast<uint16_t>((bytes[offset] << 8) | bytes[offset + 1]);
        auto object           = static_cast<uint16_t>((bytes[offset + 2] << 8) | bytes[offset + 3]);
        loaded->blocked[i]    = tile == 0 || this->_sobj.fully_blocked(object);
        loaded->collisions[i] = this->_sobj.collision(object);
    }

    auto block = std::ifstream(std::format("{}/{:06}.block", this->_maps_path, map), std::ios::binary);
    if (block.is_open())
    {
        auto blocks = std::vector<uint8_t>(std::istreambuf_iterator<char>(block), {});
        auto count  = blocks.size() >= 4 ? blocks[0] | (blocks[1] << 8) | (blocks[2] << 16) | (blocks[3] << 24) : 0u;
        for (size_t i = 0; i < count && 4 + i * 4 + 3 < blocks.size(); i++)
        {
            auto offset = 4 + i * 4;
            auto x      = static_cast<uint16_t>(blocks[offset] | (blocks[offset + 1] << 8));
            auto y      = static_cast<uint16_t>(blocks[offset + 2] | (blocks[offset + 3] << 8));
            if (x < loaded->width && y < loaded->height)
                loaded->blocked[y * loaded->width + x] = true;
        }
    }

    static constexpr auto sides = std::array<std::pair<DIRECTION, DIRECTION>, 4>{
        std::pair{DIRECTION::LEFT,   DIRECTION::RIGHT },
        std::pair{DIRECTION::TOP,    DIRECTION::BOTTOM},
        std::pair{DIRECTION::RIGHT,  DIRECTION::LEFT  },
        std::pair{DIRECTION::BOTTOM, DIRECTION::TOP   },
    };
    auto& grid = *loaded;
    grid.regions.assign(size, 0);
    auto label = uint32_t{0};
    for (auto y = uint16_t{0}; y < grid.height; y++)
    {
        for (auto x = uint16_t{0}; x < grid.width; x++)
        {
            auto seed = position(x, y);
            if (grid.regions[y * grid.width + x] != 0 || grid.movable(seed) == false || this->warp_at(map, seed))
                continue;

            label++;
            grid.regions[y * grid.width + x] = label;
            auto pending                     = std::vector<position>{seed};
            while (pending.empty() == false)
            {
                auto at = pending.back();
                pending.pop_back();
                for (auto& [direction, back] : sides)
                {
                    auto next = atlas::forward(at, direction);
                    if (grid.movable(next) == false || this->warp_at(map, next) || grid.regions[next.y * grid.width + next.x] != 0)
                        continue;

                    if (grid.passable(at, direction) == false && grid.passable(next, back) == false)
                        continue;

                    grid.regions[next.y * grid.width + next.x] = label;
                    pending.push_back(next);
                }
            }
        }
    }

    slot = std::move(loaded);
    return slot.get();
}

const std::vector<atlas::warp>& atlas::warps(uint16_t map) const
{
    static const auto empty = std::vector<warp>{};
    auto              found = this->_warps.find(map);
    return found != this->_warps.end() ? found->second : empty;
}

const std::vector<atlas::spawn>& atlas::spawns(uint16_t map) const
{
    static const auto empty = std::vector<spawn>{};
    auto              found = this->_spawns.find(map);
    return found != this->_spawns.end() ? found->second : empty;
}

const std::unordered_map<uint16_t, std::vector<atlas::spawn>>& atlas::spawns() const
{
    return this->_spawns;
}

std::optional<uint32_t> atlas::mob(uint16_t map, uint16_t look, uint8_t color) const
{
    auto mobs = table::mob;
    for (auto& spawn : this->spawns(map))
    {
        auto model = mobs->find(spawn.mob);
        if (model != nullptr && model->look == look && model->color == color)
            return spawn.mob;
    }

    for (auto& [id, model] : mobs)
    {
        if (model.look == look && model.color == color)
            return id;
    }
    return std::nullopt;
}

std::unordered_set<uint32_t> atlas::drops(uint16_t map) const
{
    auto found = std::unordered_set<uint32_t>{};
    for (auto& spawn : this->spawns(map))
    {
        auto items = this->_drops.find(spawn.mob);
        if (items != this->_drops.end())
            found.insert(items->second.begin(), items->second.end());
    }
    return found;
}

std::unordered_set<uint32_t> atlas::drops(uint16_t map, uint16_t look, uint8_t color) const
{
    auto found = std::unordered_set<uint32_t>{};
    auto mobs  = table::mob;
    for (auto& spawn : this->spawns(map))
    {
        auto model = mobs->find(spawn.mob);
        auto items = this->_drops.find(spawn.mob);
        if (model != nullptr && model->look == look && model->color == color && items != this->_drops.end())
            found.insert(items->second.begin(), items->second.end());
    }
    return found;
}

bool atlas::warp_at(uint16_t map, const position& at) const
{
    auto found = this->_warp_tiles.find(map);
    return found != this->_warp_tiles.end() && found->second.contains((at.y << 16) | at.x);
}

uint64_t atlas::place(uint16_t map, uint32_t region)
{
    return (static_cast<uint64_t>(map) << 32) | region;
}

bool atlas::link::admits(uint32_t region) const
{
    if (this->open || region == grid::ANYWHERE)
        return true;

    auto last = this->gates.begin() + this->count;
    return std::find(this->gates.begin(), last, region) != last;
}

uint64_t atlas::fingerprint() const
{
    auto hash = uint64_t{14695981039346656037ull};
    auto mix  = [&hash](uint64_t value) {
        for (auto shift = 0; shift < 64; shift += 8)
        {
            hash = (hash ^ ((value >> shift) & 0xFF)) * 1099511628211ull;
        }
    };

    auto failed = std::error_code{};
    auto files  = std::vector<std::tuple<std::string, uint64_t, int64_t>>{};
    for (auto& entry : std::filesystem::directory_iterator(this->_maps_path, failed))
    {
        files.emplace_back(entry.path().filename().string(), entry.file_size(failed), entry.last_write_time(failed).time_since_epoch().count());
    }
    std::sort(files.begin(), files.end());
    for (auto& [name, size, written] : files)
    {
        for (auto letter : name)
        {
            mix(static_cast<uint8_t>(letter));
        }
        mix(size);
        mix(static_cast<uint64_t>(written));
    }

    for (auto object = uint32_t{0}; object <= 0xFFFF; object++)
    {
        mix(this->_sobj.collision(static_cast<uint16_t>(object)));
        mix(this->_sobj.fully_blocked(static_cast<uint16_t>(object)));
    }

    auto maps = std::vector<uint16_t>{};
    for (auto& [map, hops] : this->_warps)
    {
        maps.push_back(map);
    }
    std::sort(maps.begin(), maps.end());
    for (auto map : maps)
    {
        mix(map);
        for (auto& hop : this->_warps.at(map))
        {
            mix(hop.before.x);
            mix(hop.before.y);
            mix(hop.dest);
            mix(hop.after.x);
            mix(hop.after.y);
        }
    }

    for (auto& [map, tiles] : this->_warp_tiles)
    {
        auto sum = uint64_t{0};
        for (auto tile : tiles)
        {
            sum += static_cast<uint64_t>(tile) * 0x9E3779B97F4A7C15ull;
        }
        hash ^= (sum + map) * 1099511628211ull;
    }
    return hash;
}

bool atlas::load_links(const std::string& path, uint64_t fingerprint) const
{
    auto file  = std::ifstream(path, std::ios::binary);
    auto bytes = file.is_open() ? std::vector<uint8_t>(std::istreambuf_iterator<char>(file), {}) : std::vector<uint8_t>{};
    auto at    = size_t{0};
    auto take  = [&bytes, &at](size_t width) {
        auto value = uint64_t{0};
        for (auto i = size_t{0}; i < width; i++)
        {
            value |= static_cast<uint64_t>(at < bytes.size() ? bytes[at] : 0) << (i * 8);
            at++;
        }
        return value;
    };

    if (take(8) != fingerprint)
        return false;

    auto loaded = std::unordered_map<uint16_t, std::vector<link>>{};
    auto maps   = take(4);
    for (auto i = uint64_t{0}; i < maps && at < bytes.size(); i++)
    {
        auto  map   = static_cast<uint16_t>(take(2));
        auto  count = take(4);
        auto& built = loaded[map];
        for (auto index = uint64_t{0}; index < count && at < bytes.size(); index++)
        {
            auto& made       = built.emplace_back();
            made.count       = static_cast<uint8_t>(std::min<uint64_t>(take(1), made.gates.size()));
            made.open        = take(1) != 0;
            made.after.count = static_cast<uint8_t>(std::min<uint64_t>(take(1), made.after.regions.size()));
            for (auto& gate : made.gates)
            {
                gate = static_cast<uint32_t>(take(4));
            }
            for (auto& region : made.after.regions)
            {
                region = static_cast<uint32_t>(take(4));
            }
        }
    }

    auto whole = at == bytes.size() && loaded.size() == this->_warps.size() && std::all_of(this->_warps.begin(), this->_warps.end(), [&loaded](const auto& pair) {
                     auto found = loaded.find(pair.first);
                     return found != loaded.end() && found->second.size() == pair.second.size();
                 });
    if (whole)
        this->_links = std::move(loaded);

    return whole;
}

void atlas::build_links() const
{
    auto exits = std::array{DIRECTION::LEFT, DIRECTION::TOP, DIRECTION::RIGHT, DIRECTION::BOTTOM};
    for (auto& [map, hops] : this->_warps)
    {
        auto  around = this->find_grid(map);
        auto& built  = this->_links[map];
        for (auto& hop : hops)
        {
            auto& made   = built.emplace_back();
            auto  gate   = hop.before;
            auto  beside = std::array<std::pair<position, DIRECTION>, 4>{
                std::pair{position(gate.x + 1, gate.y),     DIRECTION::LEFT  },
                std::pair{position(gate.x,     gate.y + 1), DIRECTION::TOP   },
                std::pair{position(gate.x - 1, gate.y),     DIRECTION::RIGHT },
                std::pair{position(gate.x,     gate.y - 1), DIRECTION::BOTTOM},
            };
            made.open = around == nullptr;
            if (around != nullptr && around->region(gate) != grid::ANYWHERE)
                made.gates[made.count++] = around->region(gate);

            for (auto& [spot, toward] : beside)
            {
                auto region = around != nullptr ? around->region(spot) : grid::ANYWHERE;
                auto last   = made.gates.begin() + made.count;
                if (region != grid::ANYWHERE && around->passable(spot, toward) && std::find(made.gates.begin(), last, region) == last)
                    made.gates[made.count++] = region;
            }

            auto landing = this->find_grid(hop.dest);
            auto leaves  = landing != nullptr && std::any_of(exits.begin(), exits.end(), [&](auto direction) {
                              return landing->passable(hop.after, direction);
                          });
            if (leaves)
                made.after = landing->standing(hop.after);
        }
    }
}

void atlas::save_links(const std::string& path, uint64_t fingerprint) const
{
    auto bytes = std::vector<char>{};
    auto put   = [&bytes](uint64_t value, size_t width) {
        for (auto i = size_t{0}; i < width; i++)
        {
            bytes.push_back(static_cast<char>((value >> (i * 8)) & 0xFF));
        }
    };

    put(fingerprint, 8);
    put(this->_links.size(), 4);
    for (auto& [map, built] : this->_links)
    {
        put(map, 2);
        put(built.size(), 4);
        for (auto& made : built)
        {
            put(made.count, 1);
            put(made.open, 1);
            put(made.after.count, 1);
            for (auto gate : made.gates)
            {
                put(gate, 4);
            }
            for (auto region : made.after.regions)
            {
                put(region, 4);
            }
        }
    }

    auto failed = std::error_code{};
    auto target = std::filesystem::path(path);
    auto draft  = std::filesystem::path(std::format("{}.{}", path, std::random_device{}()));
    std::filesystem::create_directories(target.parent_path(), failed);
    {
        auto file = std::ofstream(draft, std::ios::binary);
        file.write(bytes.data(), static_cast<std::streamsize>(bytes.size()));
        if (file.good() == false)
        {
            file.close();
            std::filesystem::remove(draft, failed);
            return;
        }
    }
    std::filesystem::rename(draft, target, failed);
    if (failed)
        std::filesystem::remove(draft, failed);
}

const std::vector<atlas::link>& atlas::links(uint16_t map) const
{
    std::call_once(this->_links_once, [this] {
        auto began  = std::chrono::steady_clock::now();
        auto path   = fb::config<std::string>("brain:links", "cache/atlas.links");
        auto print  = this->fingerprint();
        auto loaded = this->load_links(path, print);
        if (loaded == false)
        {
            this->_links.clear();
            this->build_links();
            this->save_links(path, print);
        }
        fb::logger::info("brain atlas: links maps={} loaded={} ms={}", this->_links.size(), loaded, std::chrono::duration_cast<std::chrono::milliseconds>(std::chrono::steady_clock::now() - began).count());
    });

    static const auto empty = std::vector<link>{};
    auto              found = this->_links.find(map);
    return found != this->_links.end() ? found->second : empty;
}

const std::vector<bool>& atlas::lanes(uint16_t map) const
{
    {
        auto lock  = std::lock_guard(this->_lanes_mutex);
        auto found = this->_lanes.find(map);
        if (found != this->_lanes.end())
            return *found->second;
    }

    auto built = std::make_unique<std::vector<bool>>();
    auto grid  = this->find_grid(map);
    if (grid != nullptr)
    {
        auto width = static_cast<uint32_t>(grid->width);
        auto size  = width * grid->height;
        auto sides = std::array{DIRECTION::LEFT, DIRECTION::TOP, DIRECTION::RIGHT, DIRECTION::BOTTOM};
        auto backs = std::array{DIRECTION::RIGHT, DIRECTION::BOTTOM, DIRECTION::LEFT, DIRECTION::TOP};
        auto spot  = [width](uint32_t index) {
            return position(static_cast<uint16_t>(index % width), static_cast<uint16_t>(index / width));
        };
        auto node = [this, grid, map](const position& at) {
            return grid->movable(at) && this->warp_at(map, at) == false;
        };
        auto linked = [grid, &sides, &backs](const position& from, const position& to, size_t side) {
            return grid->passable(from, sides[side]) || grid->passable(to, backs[side]);
        };

        built->assign(size, false);
        auto order  = std::vector<int32_t>(size, -1);
        auto low    = std::vector<int32_t>(size, 0);
        auto parent = std::vector<int32_t>(size, -1);
        auto next   = std::vector<uint8_t>(size, 0);
        auto count  = int32_t{0};
        auto stack  = std::vector<uint32_t>{};
        for (auto root = uint32_t{0}; root < size; root++)
        {
            if (order[root] != -1 || node(spot(root)) == false)
                continue;

            auto children = 0;
            order[root]   = count;
            low[root]     = count;
            count++;
            stack.push_back(root);
            while (stack.empty() == false)
            {
                auto current = stack.back();
                if (next[current] < sides.size())
                {
                    auto side = next[current]++;
                    auto from = spot(current);
                    auto to   = atlas::forward(from, sides[side]);
                    if (to.x >= grid->width || to.y >= grid->height || node(to) == false || linked(from, to, side) == false)
                        continue;

                    auto index = static_cast<uint32_t>(to.y) * width + to.x;
                    if (order[index] == -1)
                    {
                        parent[index] = static_cast<int32_t>(current);
                        order[index]  = count;
                        low[index]    = count;
                        count++;
                        stack.push_back(index);
                        if (current == root)
                            children++;
                    }
                    else if (static_cast<int32_t>(index) != parent[current])
                    {
                        low[current] = std::min(low[current], order[index]);
                    }
                }
                else
                {
                    stack.pop_back();
                    auto above = parent[current];
                    if (above != -1)
                    {
                        low[above] = std::min(low[above], low[current]);
                        if (above != static_cast<int32_t>(root) && low[current] >= order[above])
                            (*built)[above] = true;
                    }
                }
            }
            if (children > 1)
                (*built)[root] = true;
        }

        for (auto& hop : this->warps(map))
        {
            for (auto side = size_t{0}; side < sides.size(); side++)
            {
                auto beside = atlas::forward(hop.before, sides[side]);
                if (beside.x < grid->width && beside.y < grid->height && node(beside))
                    (*built)[static_cast<uint32_t>(beside.y) * width + beside.x] = true;
            }
        }
    }

    auto lock = std::lock_guard(this->_lanes_mutex);
    return *this->_lanes.try_emplace(map, std::move(built)).first->second;
}

bool atlas::lane(uint16_t map, const position& at) const
{
    auto& found = this->lanes(map);
    auto  grid  = this->find_grid(map);
    if (grid == nullptr || at.x >= grid->width || at.y >= grid->height)
        return false;

    return found[static_cast<uint32_t>(at.y) * grid->width + at.x];
}

std::optional<atlas::plan> atlas::route(uint16_t                            from,
                                        const position&                     at,
                                        const std::unordered_set<uint16_t>& targets,
                                        uint8_t                             level,
                                        const std::unordered_set<uint64_t>& closed,
                                        const std::unordered_set<uint32_t>& perilous,
                                        const std::unordered_set<uint16_t>& shunned) const
{
    auto fatal  = std::unordered_map<uint16_t, bool>{};
    auto deadly = [this, &perilous, &targets, &fatal](uint16_t map) {
        auto known = fatal.find(map);
        if (known != fatal.end())
            return known->second;

        auto& spawns = this->spawns(map);
        auto  found  = targets.contains(map) == false && std::any_of(spawns.begin(), spawns.end(), [&perilous](const spawn& spawn) {
                         return perilous.contains(spawn.mob);
                     });
        fatal.emplace(map, found);
        return found;
    };

    struct visit
    {
        uint32_t    cost;
        uint16_t    map;
        uint32_t    region;
        position    at;
        const warp* via;
        uint64_t    prior;
    };

    using node  = std::pair<uint32_t, uint64_t>;
    auto visits = std::unordered_map<uint64_t, visit>{};
    auto open   = std::priority_queue<node, std::vector<node>, std::greater<node>>{};
    auto ground = this->find_grid(from);
    auto begin  = ground != nullptr ? ground->standing(at) : grid::footing{{grid::ANYWHERE}, 1};
    for (auto i = uint8_t{0}; i < begin.count; i++)
    {
        auto spot = atlas::place(from, begin.regions[i]);
        visits.insert_or_assign(spot, visit{0, from, begin.regions[i], at, nullptr, spot});
        open.push({0, spot});
    }

    auto reached = std::optional<uint64_t>{};
    while (open.empty() == false)
    {
        auto [cost, current] = open.top();
        open.pop();

        auto here = visits.at(current);
        if (cost > here.cost)
            continue;

        if (targets.contains(here.map) && shunned.contains(here.map) == false)
        {
            reached = current;
            break;
        }

        auto& hops  = this->warps(here.map);
        auto& lands = this->links(here.map);
        for (auto index = size_t{0}; index < hops.size(); index++)
        {
            auto& hop   = hops[index];
            auto& after = lands[index].after;
            if (after.count == 0 || level < hop.min_level || level > hop.max_level || closed.contains(atlas::gate(here.map, hop.before)) ||
                (deadly(hop.dest) || shunned.contains(hop.dest) && targets.contains(hop.dest) == false) || lands[index].admits(here.region) == false)
                continue;

            auto steps = static_cast<uint32_t>(std::abs(hop.before.x - here.at.x) + std::abs(hop.before.y - here.at.y));
            auto next  = cost + steps + 1;
            for (auto i = uint8_t{0}; i < after.count; i++)
            {
                auto spot  = atlas::place(hop.dest, after.regions[i]);
                auto known = visits.find(spot);
                if (known != visits.end() && known->second.cost <= next)
                    continue;

                visits.insert_or_assign(spot, visit{next, hop.dest, after.regions[i], hop.after, &hop, current});
                open.push({next, spot});
            }
        }
    }

    if (reached.has_value() == false)
        return std::nullopt;

    auto& last   = visits.at(reached.value());
    auto  result = plan{last.map, {}, last.cost, last.at};
    for (auto step = &last; step->via != nullptr; step = &visits.at(step->prior))
    {
        result.hops.push_back(*step->via);
    }
    std::reverse(result.hops.begin(), result.hops.end());
    return result;
}

std::unordered_set<uint16_t> atlas::reach(uint16_t                            from,
                                          const position&                     at,
                                          uint8_t                             level,
                                          const std::unordered_set<uint64_t>& closed,
                                          const std::unordered_set<uint32_t>& perilous,
                                          const std::unordered_set<uint16_t>& shunned) const
{
    auto fatal  = std::unordered_map<uint16_t, bool>{};
    auto deadly = [this, &perilous, &fatal](uint16_t map) {
        auto known = fatal.find(map);
        if (known != fatal.end())
            return known->second;

        auto& spawns = this->spawns(map);
        auto  found  = std::any_of(spawns.begin(), spawns.end(), [&perilous](const spawn& spawn) {
            return perilous.contains(spawn.mob);
        });
        fatal.emplace(map, found);
        return found;
    };

    auto seen   = std::unordered_set<uint64_t>{};
    auto open   = std::vector<std::pair<uint16_t, uint32_t>>{};
    auto result = std::unordered_set<uint16_t>{};
    auto ground = this->find_grid(from);
    auto begin  = ground != nullptr ? ground->standing(at) : grid::footing{{grid::ANYWHERE}, 1};
    for (auto i = uint8_t{0}; i < begin.count; i++)
    {
        seen.insert(atlas::place(from, begin.regions[i]));
        open.push_back({from, begin.regions[i]});
    }

    while (open.empty() == false)
    {
        auto [current, region] = open.back();
        open.pop_back();

        if (shunned.contains(current) == false)
            result.insert(current);

        auto& hops  = this->warps(current);
        auto& lands = this->links(current);
        for (auto index = size_t{0}; index < hops.size(); index++)
        {
            auto& hop   = hops[index];
            auto& after = lands[index].after;
            if (after.count == 0 || level < hop.min_level || level > hop.max_level || closed.contains(atlas::gate(current, hop.before)) || shunned.contains(hop.dest) ||
                lands[index].admits(region) == false)
                continue;

            if (deadly(hop.dest))
            {
                result.insert(hop.dest);
                continue;
            }

            for (auto i = uint8_t{0}; i < after.count; i++)
            {
                if (seen.insert(atlas::place(hop.dest, after.regions[i])).second)
                    open.push_back({hop.dest, after.regions[i]});
            }
        }
    }
    return result;
}

std::unordered_map<uint16_t, uint32_t> atlas::distances(uint16_t                                    from,
                                                        const position&                             at,
                                                        uint8_t                                     level,
                                                        const std::unordered_set<uint64_t>&         closed,
                                                        const std::unordered_set<uint32_t>&         perilous,
                                                        const std::unordered_set<uint16_t>&         shunned,
                                                        const std::vector<teleport>&                teleports,
                                                        const std::unordered_map<uint32_t, double>& tolls) const
{
    auto rates = std::unordered_map<uint16_t, double>{};
    auto rate  = [this, &tolls, &rates](uint16_t map) {
        auto known = rates.find(map);
        if (known != rates.end())
            return known->second;

        auto ground = this->find_grid(map);
        auto area   = ground != nullptr ? static_cast<double>(ground->width) * ground->height : 0.0;
        auto found  = 0.0;
        for (auto& spawn : this->spawns(map))
        {
            auto toll = tolls.find(spawn.mob);
            if (toll != tolls.end() && area > 0)
                found += spawn.count * toll->second / area;
        }
        rates.emplace(map, found);
        return found;
    };
    auto fatal  = std::unordered_map<uint16_t, bool>{};
    auto deadly = [this, &perilous, &fatal](uint16_t map) {
        auto known = fatal.find(map);
        if (known != fatal.end())
            return known->second;

        auto& spawns = this->spawns(map);
        auto  found  = std::any_of(spawns.begin(), spawns.end(), [&perilous](const spawn& spawn) {
            return perilous.contains(spawn.mob);
        });
        fatal.emplace(map, found);
        return found;
    };

    struct visit
    {
        uint32_t cost;
        uint16_t map;
        uint32_t region;
        position at;
    };

    using node  = std::pair<uint32_t, uint64_t>;
    auto visits = std::unordered_map<uint64_t, visit>{};
    auto open   = std::priority_queue<node, std::vector<node>, std::greater<node>>{};
    auto start  = [this, &visits, &open](uint16_t map, const position& spot, uint32_t cost) {
        auto ground = this->find_grid(map);
        auto begin  = ground != nullptr ? ground->standing(spot) : grid::footing{{grid::ANYWHERE}, 1};
        for (auto i = uint8_t{0}; i < begin.count; i++)
        {
            auto key   = atlas::place(map, begin.regions[i]);
            auto known = visits.find(key);
            if (known != visits.end() && known->second.cost <= cost)
                continue;

            visits.insert_or_assign(key, visit{cost, map, begin.regions[i], spot});
            open.push({cost, key});
        }
    };

    start(from, at, 0);
    auto maps  = fb::model::table::map;
    auto model = maps->find(from);
    auto root  = model != nullptr ? maps->find(model->root) : nullptr;
    for (auto& teleport : teleports)
    {
        if (teleport.via == VIA::CARDINAL && root != nullptr)
        {
            for (auto& [side, dsl] : root->cardinal)
            {
                if (dsl.header != DSL::map)
                    continue;

                auto params = fb::model::dsl::map(dsl.params);
                auto right  = std::max<uint16_t>(params.right, params.x);
                auto bottom = std::max<uint16_t>(params.bottom, params.y);
                start(static_cast<uint16_t>(params.id), position((params.x + right) / 2, (params.y + bottom) / 2), teleport.cost);
            }
        }
        else if (teleport.via == VIA::REVIVE && root != nullptr)
        {
            for (auto& [side, map] : root->revive)
            {
                start(static_cast<uint16_t>(map), atlas::landing(static_cast<uint16_t>(map)), teleport.cost);
            }
        }
        else if (teleport.via != VIA::CARDINAL && teleport.via != VIA::REVIVE)
        {
            for (auto dest : teleport.to)
            {
                start(dest, atlas::landing(dest), teleport.cost);
            }
        }
    }

    auto result = std::unordered_map<uint16_t, uint32_t>{};
    while (open.empty() == false)
    {
        auto [cost, current] = open.top();
        open.pop();

        auto here = visits.at(current);
        if (cost > here.cost)
            continue;

        if (shunned.contains(here.map) == false)
            result.try_emplace(here.map, cost);

        if (here.map != from && deadly(here.map))
            continue;

        auto& hops  = this->warps(here.map);
        auto& lands = this->links(here.map);
        for (auto index = size_t{0}; index < hops.size(); index++)
        {
            auto& hop   = hops[index];
            auto& after = lands[index].after;
            if (after.count == 0 || level < hop.min_level || level > hop.max_level || closed.contains(atlas::gate(here.map, hop.before)) || shunned.contains(hop.dest) ||
                lands[index].admits(here.region) == false)
                continue;

            auto steps = static_cast<uint32_t>(std::abs(hop.before.x - here.at.x) + std::abs(hop.before.y - here.at.y));
            auto next  = cost + steps + 1 + static_cast<uint32_t>(steps * rate(here.map));
            for (auto i = uint8_t{0}; i < after.count; i++)
            {
                auto spot  = atlas::place(hop.dest, after.regions[i]);
                auto known = visits.find(spot);
                if (known != visits.end() && known->second.cost <= next)
                    continue;

                visits.insert_or_assign(spot, visit{next, hop.dest, after.regions[i], hop.after});
                open.push({next, spot});
            }
        }
    }
    return result;
}

atlas::position atlas::landing(uint16_t map)
{
    auto model = fb::model::table::map->find(map);
    if (model == nullptr || model->teleport.empty())
        return position(0, 0);

    auto& first = model->teleport.front();
    if (first.header == DSL::area)
    {
        auto params = fb::model::dsl::area(first.params);
        return position((params.left + params.right) / 2, (params.top + params.bottom) / 2);
    }
    else if (first.header == DSL::point)
    {
        auto params = fb::model::dsl::point(first.params);
        return position(params.x, params.y);
    }
    else
    {
        return position(0, 0);
    }
}

atlas::leap_options atlas::leaps(uint16_t                            from,
                                 const position&                     at,
                                 const std::unordered_set<uint16_t>& targets,
                                 const std::optional<position>&      goal,
                                 uint8_t                             level,
                                 const std::unordered_set<uint64_t>& closed,
                                 const std::unordered_set<uint32_t>& perilous,
                                 const std::unordered_set<uint16_t>& shunned,
                                 const std::vector<teleport>&        teleports) const
{
    auto total = [&](uint16_t map, const position& start) -> std::optional<uint32_t> {
        auto plan = this->route(map, start, targets, level, closed, perilous, shunned);
        if (plan.has_value() == false)
            return std::nullopt;

        auto rest = goal.has_value() ? static_cast<uint32_t>(std::abs(plan->arrival.x - goal->x) + std::abs(plan->arrival.y - goal->y)) : 0u;
        return plan->cost + rest;
    };

    auto found = leap_options{total(from, at), {}};
    auto least = std::optional<uint32_t>{};
    for (auto& teleport : teleports)
    {
        least = std::min(least.value_or(teleport.cost), teleport.cost);
    }
    if (least.has_value() == false || (found.walk.has_value() && found.walk.value() <= least.value()))
        return found;

    auto scope = std::string{};
    if (closed.empty())
    {
        auto sorted = std::vector<uint32_t>(targets.begin(), targets.end());
        std::sort(sorted.begin(), sorted.end());
        scope = std::to_string(level) + "|" + (goal.has_value() ? std::to_string(goal->x) + "," + std::to_string(goal->y) : "") + "|";
        for (auto target : sorted)
        {
            scope += std::to_string(target) + ",";
        }
        sorted.assign(perilous.begin(), perilous.end());
        std::sort(sorted.begin(), sorted.end());
        scope += "|";
        for (auto mob : sorted)
        {
            scope += std::to_string(mob) + ",";
        }
        sorted.assign(shunned.begin(), shunned.end());
        std::sort(sorted.begin(), sorted.end());
        scope += "|";
        for (auto map : sorted)
        {
            scope += std::to_string(map) + ",";
        }
    }
    auto arrival = [&](uint16_t map, const position& start) -> std::optional<uint32_t> {
        if (scope.empty())
            return total(map, start);

        auto key = scope + "|" + std::to_string(map) + "," + std::to_string(start.x) + "," + std::to_string(start.y);
        {
            auto lock  = std::lock_guard(this->_arrivals_mutex);
            auto known = this->_arrivals.find(key);
            if (known != this->_arrivals.end())
                return known->second;
        }
        auto cost = total(map, start);
        auto lock = std::lock_guard(this->_arrivals_mutex);
        if (this->_arrivals.size() >= ARRIVAL_CACHE_LIMIT)
            this->_arrivals.clear();
        this->_arrivals[key] = cost;
        return cost;
    };

    auto maps  = fb::model::table::map;
    auto model = maps->find(from);
    auto root  = model != nullptr ? maps->find(model->root) : nullptr;
    auto offer = [&](size_t index, CARDINAL side, uint16_t dest, const position& landing, std::optional<uint32_t> after) {
        if (after.has_value() == false)
            return;

        found.options.push_back(leap{index, side, dest, teleports[index].cost + after.value(), landing});
    };

    for (auto index = size_t{0}; index < teleports.size(); index++)
    {
        auto& teleport = teleports[index];
        if (teleport.via == VIA::CARDINAL)
        {
            if (root == nullptr)
                continue;

            for (auto& [side, dsl] : root->cardinal)
            {
                if (dsl.header != DSL::map)
                    continue;

                auto params = fb::model::dsl::map(dsl.params);
                auto right  = std::max<uint16_t>(params.right, params.x);
                auto bottom = std::max<uint16_t>(params.bottom, params.y);
                auto dest   = static_cast<uint16_t>(params.id);
                auto middle = position((params.x + right) / 2, (params.y + bottom) / 2);
                offer(index, side, dest, middle, arrival(dest, middle));
            }
        }
        else if (teleport.via == VIA::REVIVE)
        {
            if (root == nullptr)
                continue;

            for (auto& [side, map] : root->revive)
            {
                auto dest = static_cast<uint16_t>(map);
                offer(index, side, dest, atlas::landing(dest), arrival(dest, atlas::landing(dest)));
            }
        }
        else if (teleport.via == VIA::FIXED)
        {
            for (auto dest : teleport.to)
            {
                offer(index, CARDINAL::EAST, dest, atlas::landing(dest), arrival(dest, atlas::landing(dest)));
            }
        }
        else
        {
            if (teleport.to.empty())
                continue;

            auto total_cost = uint64_t{0};
            auto reachable  = uint64_t{0};
            for (auto dest : teleport.to)
            {
                auto after = arrival(dest, atlas::landing(dest));
                if (after.has_value())
                {
                    total_cost += after.value();
                    reachable++;
                }
            }
            if (reachable == teleport.to.size())
                offer(index, CARDINAL::EAST, teleport.to.front(), atlas::landing(teleport.to.front()), static_cast<uint32_t>(total_cost / reachable));
        }
    }
    return found;
}

std::optional<std::vector<atlas::DIRECTION>> atlas::path(uint16_t map, const position& from, const position& to, uint16_t range, const blocked_func& blocked, const toll_func& toll) const
{
    auto grid = this->find_grid(map);
    if (grid == nullptr || from.x >= grid->width || from.y >= grid->height)
        return std::nullopt;

    auto distance = [&to](const position& at) {
        return static_cast<uint32_t>(std::abs(at.x - to.x) + std::abs(at.y - to.y));
    };

    using node = std::pair<double, uint32_t>;
    auto width = static_cast<uint32_t>(grid->width);
    auto start = from.y * width + from.x;
    auto cost  = std::unordered_map<uint32_t, double>{
        {start, 0.0}
    };
    auto depth = std::unordered_map<uint32_t, uint32_t>{
        {start, 0}
    };
    auto previous = std::unordered_map<uint32_t, std::pair<uint32_t, DIRECTION>>{};
    auto open     = std::priority_queue<node, std::vector<node>, std::greater<node>>{};
    open.push({static_cast<double>(distance(from)), start});

    auto goal     = std::optional<uint32_t>{};
    auto searched = uint32_t{0};
    auto limit    = static_cast<uint32_t>(grid->width) * grid->height * 2;
    while (open.empty() == false && searched++ < limit)
    {
        auto [_, index] = open.top();
        open.pop();

        auto at = position(index % width, index / width);
        if (distance(at) <= range)
        {
            goal = index;
            break;
        }

        for (auto direction : {DIRECTION::LEFT, DIRECTION::TOP, DIRECTION::RIGHT, DIRECTION::BOTTOM})
        {
            auto next = atlas::forward(at, direction);
            if (grid->passable(at, direction) == false)
                continue;

            if (next != to && blocked(next))
                continue;

            if (next != to && this->warp_at(map, next))
                continue;

            auto next_index = next.y * width + next.x;
            auto steps      = depth.at(index) + 1;
            auto next_cost  = cost.at(index) + 1.0 + (toll != nullptr ? toll(next, steps) : 0.0);
            auto found      = cost.find(next_index);
            if (found != cost.end() && found->second <= next_cost)
                continue;

            cost.insert_or_assign(next_index, next_cost);
            depth.insert_or_assign(next_index, steps);
            previous.insert_or_assign(next_index, std::pair{index, direction});
            open.push({next_cost + distance(next), next_index});
        }
    }

    if (goal.has_value() == false)
        return std::nullopt;

    auto directions = std::vector<DIRECTION>{};
    for (auto index = goal.value(); index != start; index = previous.at(index).first)
    {
        directions.push_back(previous.at(index).second);
    }
    std::reverse(directions.begin(), directions.end());
    return directions;
}

std::optional<std::vector<std::vector<atlas::position>>>
atlas::untangle(uint16_t map, const std::vector<mover>& requested, const std::unordered_set<uint32_t>& blocked, uint32_t limit) const
{
    auto grid = this->find_grid(map);
    if (grid == nullptr || requested.empty())
        return std::nullopt;

    auto width = static_cast<uint32_t>(grid->width);
    auto sides = std::array{DIRECTION::LEFT, DIRECTION::TOP, DIRECTION::RIGHT, DIRECTION::BOTTOM};
    auto backs = std::array{DIRECTION::RIGHT, DIRECTION::BOTTOM, DIRECTION::LEFT, DIRECTION::TOP};
    auto far   = std::numeric_limits<uint32_t>::max();
    auto key   = [](const position& at) {
        return (static_cast<uint32_t>(at.y) << 16) | at.x;
    };
    auto inside = [grid](const position& at) {
        return at.x < grid->width && at.y < grid->height;
    };
    auto solve = [&](const std::vector<mover>& movers) -> std::optional<std::vector<std::vector<position>>> {
        auto open = [&](const position& at, size_t index) {
            if (inside(at) == false || grid->movable(at) == false || blocked.contains(key(at)))
                return false;

            if (this->warp_at(map, at))
                return movers[index].goal.has_value() && movers[index].goal.value() == at;

            return true;
        };

        auto settled = std::unordered_set<uint32_t>{};
        for (const auto& mover : movers)
        {
            if (mover.goal.has_value() && mover.range == 0 && this->warp_at(map, mover.goal.value()) == false)
                settled.insert(key(mover.goal.value()));
        }

        auto distances = std::vector<std::vector<uint32_t>>(movers.size());
        auto fill      = [&](size_t index, bool aside) {
            auto& goal  = movers[index].goal.value();
            auto& found = distances[index];
            found.assign(width * grid->height, far);
            found[goal.y * width + goal.x] = 0;
            auto queue                     = std::deque<position>{goal};
            while (queue.empty() == false)
            {
                auto at   = queue.front();
                auto cost = found[at.y * width + at.x];
                queue.pop_front();
                for (auto side = size_t{0}; side < sides.size(); side++)
                {
                    auto next = atlas::forward(at, sides[side]);
                    if (inside(next) == false || grid->movable(next) == false || blocked.contains(key(next)) || this->warp_at(map, next) || found[next.y * width + next.x] != far ||
                        (grid->passable(next, backs[side]) == false && grid->passable(at, sides[side]) == false))
                        continue;

                    auto held = aside && settled.contains(key(next));
                    if (held && next != movers[index].start)
                        continue;

                    found[next.y * width + next.x] = cost + 1;
                    if (held == false)
                        queue.push_back(next);
                }
            }
        };
        for (auto index = size_t{0}; index < movers.size(); index++)
        {
            auto& goal = movers[index].goal;
            if (goal.has_value() == false || inside(goal.value()) == false)
                continue;

            fill(index, true);
            auto& start = movers[index].start;
            if (inside(start) && distances[index][start.y * width + start.x] == far)
                fill(index, false);
        }

        auto count    = movers.size();
        auto current  = std::vector<position>{};
        auto paths    = std::vector<std::vector<position>>(count);
        auto gone     = std::vector<bool>(count, false);
        auto distance = [&](size_t index, const position& at) {
            auto& found = distances[index];
            return found.empty() || inside(at) == false ? far : found[at.y * width + at.x];
        };
        auto arrived = [&](size_t index) {
            return movers[index].goal.has_value() == false || gone[index] || distance(index, current[index]) <= movers[index].range;
        };
        for (auto index = size_t{0}; index < count; index++)
        {
            current.push_back(movers[index].start);
            paths[index].push_back(movers[index].start);
        }

        for (auto step = uint32_t{0}; step < limit; step++)
        {
            auto finished = true;
            for (auto index = size_t{0}; index < count; index++)
            {
                finished = finished && arrived(index);
            }
            if (finished)
                return paths;

            auto next     = std::vector<std::optional<position>>(count);
            auto reserved = std::unordered_map<uint32_t, size_t>{};
            auto standing = std::unordered_map<uint32_t, std::vector<size_t>>{};
            auto order    = std::vector<size_t>{};
            for (auto index = size_t{0}; index < count; index++)
            {
                if (gone[index])
                    continue;

                standing[key(current[index])].push_back(index);
                order.push_back(index);
            }
            auto weight = [&](size_t index) {
                return movers[index].priority + (arrived(index) ? 0.0 : static_cast<double>(step) + 1.0);
            };
            std::stable_sort(order.begin(), order.end(), [&](size_t left, size_t right) {
                return weight(left) > weight(right);
            });

            auto pushing = std::unordered_set<size_t>{};
            auto push    = std::function<bool(size_t, std::optional<position>)>{};
            push         = [&](size_t index, std::optional<position> forbid) -> bool {
                auto here       = current[index];
                auto candidates = std::vector<position>{here};
                for (auto side = size_t{0}; side < sides.size(); side++)
                {
                    auto beside = atlas::forward(here, sides[side]);
                    if (open(beside, index) && grid->passable(here, sides[side]))
                        candidates.push_back(beside);
                }

                auto heading = arrived(index) == false;
                auto gap     = [&forbid](const position& at) {
                    return forbid.has_value() ? std::abs(at.x - forbid->x) + std::abs(at.y - forbid->y) : 0;
                };
                auto taken = [&](const position& at) {
                    auto found = standing.find(key(at));
                    return found != standing.end() && std::ranges::any_of(found->second, [index](size_t other) {
                               return other != index;
                           });
                };
                std::stable_sort(candidates.begin(), candidates.end(), [&](const position& left, const position& right) {
                    if (heading && distance(index, left) != distance(index, right))
                        return distance(index, left) < distance(index, right);

                    if (heading)
                        return taken(left) == false && taken(right);

                    if ((left == here) != (right == here))
                        return left == here;

                    if (this->lane(map, left) != this->lane(map, right))
                        return this->lane(map, right);

                    return gap(left) > gap(right);
                });

                pushing.insert(index);
                for (auto& candidate : candidates)
                {
                    if (forbid.has_value() && candidate == forbid.value())
                        continue;

                    auto kept = reserved.find(key(candidate));
                    if (kept != reserved.end() && (candidate != here || current[kept->second] != here))
                        continue;

                    auto found  = standing.find(key(candidate));
                    auto others = std::vector<size_t>{};
                    if (candidate != here && found != standing.end())
                        others = found->second;

                    if (std::ranges::any_of(others, [&pushing](size_t other) {
                            return pushing.contains(other);
                        }))
                        continue;

                    reserved.insert_or_assign(key(candidate), index);
                    next[index] = candidate;

                    auto cleared = true;
                    for (auto other : others)
                    {
                        if (next[other].has_value() == false && push(other, here) == false)
                            cleared = false;
                    }

                    if (cleared == false)
                    {
                        auto held = reserved.find(key(candidate));
                        if (held != reserved.end() && held->second == index)
                            reserved.erase(held);

                        next[index].reset();
                        continue;
                    }
                    pushing.erase(index);
                    return true;
                }

                next[index] = here;
                reserved.insert_or_assign(key(here), index);
                pushing.erase(index);
                return false;
            };

            for (auto index : order)
            {
                if (next[index].has_value() == false)
                    push(index, std::nullopt);
            }

            for (auto index : order)
            {
                current[index] = next[index].value_or(current[index]);
                paths[index].push_back(current[index]);
                if (this->warp_at(map, current[index]))
                    gone[index] = true;
            }
        }
        return std::nullopt;
    };

    auto solved = solve(requested);
    if (solved.has_value())
        return solved;

    auto lead = std::optional<size_t>{};
    for (auto index = size_t{0}; index < requested.size(); index++)
    {
        const auto& mover = requested[index];
        if (mover.goal.has_value() && inside(mover.goal.value()) && inside(mover.start) && (lead.has_value() == false || mover.priority > requested[lead.value()].priority))
            lead = index;
    }
    if (lead.has_value() == false)
        return std::nullopt;

    auto cell = [width](const position& at) {
        return at.y * width + at.x;
    };
    auto spread = [&](const position& origin) {
        auto found          = std::vector<uint32_t>(width * grid->height, far);
        found[cell(origin)] = 0;
        auto queue          = std::deque<position>{origin};
        while (queue.empty() == false)
        {
            auto at = queue.front();
            queue.pop_front();
            for (auto side = size_t{0}; side < sides.size(); side++)
            {
                auto next = atlas::forward(at, sides[side]);
                if (inside(next) == false || grid->movable(next) == false || blocked.contains(key(next)) || this->warp_at(map, next) || found[cell(next)] != far ||
                    (grid->passable(next, backs[side]) == false && grid->passable(at, sides[side]) == false))
                    continue;

                found[cell(next)] = found[cell(at)] + 1;
                queue.push_back(next);
            }
        }
        return found;
    };

    const auto& front  = requested[lead.value()];
    auto        ahead  = spread(front.start);
    auto        toward = spread(front.goal.value());
    auto        total  = far;
    for (auto at = size_t{0}; at < ahead.size(); at++)
    {
        if (ahead[at] != far && toward[at] != far && toward[at] <= front.range)
            total = std::min(total, ahead[at]);
    }
    if (total == far)
        return std::nullopt;

    auto route = [&](const position& at) {
        auto index = cell(at);
        if (ahead[index] == far || toward[index] == far)
            return false;

        return toward[index] <= front.range || ahead[index] + (toward[index] - front.range) == total;
    };

    auto claimed = std::unordered_set<uint32_t>{};
    for (const auto& mover : requested)
    {
        claimed.insert(key(mover.start));
    }

    auto pockets = std::vector<std::vector<position>>(requested.size());
    for (auto index = size_t{0}; index < requested.size(); index++)
    {
        const auto& mover = requested[index];
        if (index == lead.value() || mover.goal.has_value() || inside(mover.start) == false || route(mover.start) == false)
            continue;

        auto from = spread(mover.start);
        for (auto y = uint16_t{0}; y < grid->height; y++)
        {
            for (auto x = uint16_t{0}; x < grid->width; x++)
            {
                auto at = position(x, y);
                if (from[cell(at)] >= limit || route(at) || claimed.contains(key(at)))
                    continue;

                pockets[index].push_back(at);
            }
        }
        std::stable_sort(pockets[index].begin(), pockets[index].end(), [&](const position& left, const position& right) {
            return from[cell(left)] < from[cell(right)];
        });
    }

    for (auto rank = uint32_t{0}; rank < limit; rank++)
    {
        auto cleared = requested;
        auto taken   = claimed;
        auto moved   = false;
        for (auto index = size_t{0}; index < cleared.size(); index++)
        {
            auto passed = uint32_t{0};
            for (const auto& at : pockets[index])
            {
                if (taken.contains(key(at)))
                    continue;

                if (passed++ < rank)
                    continue;

                taken.insert(key(at));
                cleared[index].goal     = at;
                cleared[index].range    = 0;
                cleared[index].priority = front.priority + 1;
                moved                   = true;
                break;
            }
        }
        if (moved == false)
            return std::nullopt;

        auto parted = solve(cleared);
        if (parted.has_value())
            return parted;
    }
    return std::nullopt;
}
