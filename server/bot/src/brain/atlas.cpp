#include <fb/bot/brain/atlas.h>

#include <fb/config.h>
#include <fb/logger.h>

#include <lua/lauxlib.h>
#include <lua/lua.h>
#include <lua/lualib.h>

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

    this->load_passages();
    fb::logger::info("brain atlas: warp_maps={} spawn_maps={} passages={}", this->_warps.size(), this->_spawns.size(), this->_passages.size());
    this->areas();
    this->price_passages();
}

void atlas::load_passages()
{
    auto path  = std::string{"../../scripts/crew/data/passage.lua"};
    auto state = std::unique_ptr<lua_State, decltype(&lua_close)>(luaL_newstate(), &lua_close);
    auto L     = state.get();
    if (std::filesystem::exists(path) == false)
        path = "scripts/crew/data/passage.lua";

    luaL_openlibs(L);
    if (luaL_dofile(L, path.c_str()) != LUA_OK || lua_istable(L, -1) == false)
    {
        fb::logger::warn("brain atlas: passages {} not loaded", path);
        return;
    }

    auto dwelling = table::npc_spawn;
    for (auto i = lua_Integer{1}; lua_rawgeti(L, -1, i) == LUA_TTABLE; i++)
    {
        lua_getfield(L, -1, "map");
        lua_getfield(L, -2, "npc");
        lua_getfield(L, -3, "cost");
        lua_getfield(L, -4, "min_level");
        lua_getfield(L, -5, "max_level");
        auto map       = static_cast<uint16_t>(lua_tointeger(L, -5));
        auto npc       = static_cast<uint32_t>(lua_tointeger(L, -4));
        auto cost      = static_cast<uint32_t>(lua_tointeger(L, -3));
        auto min_level = static_cast<uint8_t>(lua_tointeger(L, -2));
        auto max_level = static_cast<uint8_t>(lua_tointeger(L, -1));
        auto spawned   = dwelling->find(map);
        lua_pop(L, 5);

        lua_getfield(L, -1, "to");
        for (auto j = lua_Integer{1}; lua_rawgeti(L, -1, j) != LUA_TNIL; j++)
        {
            auto dest = static_cast<uint16_t>(lua_tointeger(L, -1));
            lua_pop(L, 1);
            if (spawned == nullptr)
                continue;

            for (auto& entry : *spawned)
            {
                auto front  = atlas::forward(position{entry.position.x, entry.position.y}, entry.direction);
                auto ground = this->find_grid(map);
                if (entry.npc != npc || ground == nullptr || ground->movable(front) == false)
                    continue;

                auto hop    = warp{map, front, dest, atlas::landing(dest), min_level, max_level};
                hop.passage = true;
                hop.toll    = cost;
                this->_warps[map].push_back(hop);
                this->_passages.insert(atlas::gate(map, hop.before));
            }
        }
        lua_pop(L, 3);
    }
}

void atlas::price_passages()
{
    for (auto& [map, hops] : this->_warps)
    {
        auto far = std::unordered_map<const warp*, uint32_t>{};
        for (auto& from : hops)
        {
            if (from.passage == false)
                continue;

            auto steps = this->distances(from.dest, from.after, from.min_level, this->_passages, {}, {}, {}, {});
            for (auto& to : hops)
            {
                if (to.passage == false || to.before != from.before || to.dest == from.dest)
                    continue;

                auto found = steps.find(to.dest);
                if (found != steps.end())
                    far[&to] = std::max(far[&to], found->second);
            }
        }
        for (auto& hop : hops)
        {
            auto found = far.find(&hop);
            if (found != far.end())
                hop.toll += found->second;
        }
    }
}

const std::unordered_set<uint64_t>& atlas::passages() const
{
    return this->_passages;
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
    loaded->doors      = std::vector<bool>(size, false);
    auto leaves        = std::unordered_set<uint32_t>{};
    for (auto& [id, pair] : fb::model::table::door_pair)
    {
        leaves.insert(pair.open);
        leaves.insert(pair.close);
    }

    for (size_t i = 0; i < size; i++)
    {
        auto offset           = 4 + i * 4;
        auto tile             = static_cast<uint16_t>((bytes[offset] << 8) | bytes[offset + 1]);
        auto object           = static_cast<uint16_t>((bytes[offset + 2] << 8) | bytes[offset + 3]);
        loaded->blocked[i]    = tile == 0 || this->_sobj.fully_blocked(object);
        loaded->collisions[i] = this->_sobj.collision(object);
        loaded->doors[i]      = leaves.contains(object);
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
            mix(hop.passage ? 1 : 0);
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

void atlas::index_gates() const
{
    auto maps = std::vector<uint16_t>{};
    for (auto& [map, hops] : this->_warps)
    {
        maps.push_back(map);
    }
    std::sort(maps.begin(), maps.end());

    this->_hops.clear();
    this->_bases.clear();
    this->_incoming.clear();
    for (auto map : maps)
    {
        this->_bases[map] = static_cast<uint32_t>(this->_hops.size());
        for (auto& hop : this->_warps.at(map))
        {
            this->_incoming[hop.dest].push_back(static_cast<uint32_t>(this->_hops.size()));
            this->_hops.push_back(&hop);
        }
    }
}

bool atlas::load_gates(const std::string& path, uint64_t fingerprint) const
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

    if (take(8) != fingerprint || take(4) != this->_hops.size())
        return false;

    auto landing = std::vector<uint32_t>(this->_hops.size(), UNREACHED);
    for (auto& spot : landing)
    {
        spot = static_cast<uint32_t>(take(4));
    }

    auto onward = std::vector<std::vector<edge>>(take(4));
    for (auto& ways : onward)
    {
        auto count = take(4);
        for (auto index = uint64_t{0}; index < count && at < bytes.size(); index++)
        {
            auto next  = static_cast<uint32_t>(take(4));
            auto steps = static_cast<uint32_t>(take(4));
            if (next >= this->_hops.size())
                return false;

            ways.push_back(edge{next, steps});
        }
    }

    auto valid = std::all_of(landing.begin(), landing.end(), [&onward](uint32_t spot) {
        return spot == UNREACHED || spot < onward.size();
    });
    if (at != bytes.size() || valid == false)
        return false;

    this->_landing = std::move(landing);
    this->_onward  = std::move(onward);
    return true;
}

void atlas::build_gates() const
{
    static constexpr auto sides = std::array{DIRECTION::LEFT, DIRECTION::TOP, DIRECTION::RIGHT, DIRECTION::BOTTOM};

    this->_landing.assign(this->_hops.size(), UNREACHED);
    this->_onward.clear();
    for (auto& [map, entries] : this->_incoming)
    {
        auto ground = this->find_grid(map);
        if (ground == nullptr)
            continue;

        auto spots = std::unordered_map<uint64_t, uint32_t>{};
        for (auto entry : entries)
        {
            auto& after  = this->_hops[entry]->after;
            auto  leaves = std::any_of(sides.begin(), sides.end(), [ground, &after](auto direction) {
                return ground->passable(after, direction);
            });
            if (leaves == false)
                continue;

            auto key   = atlas::gate(map, after);
            auto known = spots.find(key);
            if (known == spots.end())
            {
                known = spots.emplace(key, static_cast<uint32_t>(this->_onward.size())).first;
                this->_onward.push_back(this->exits(map, after, this->flood(map, after)));
            }
            this->_landing[entry] = known->second;
        }
    }
}

void atlas::save_gates(const std::string& path, uint64_t fingerprint) const
{
    auto bytes = std::vector<char>{};
    auto put   = [&bytes](uint64_t value, size_t width) {
        for (auto i = size_t{0}; i < width; i++)
        {
            bytes.push_back(static_cast<char>((value >> (i * 8)) & 0xFF));
        }
    };

    put(fingerprint, 8);
    put(this->_hops.size(), 4);
    for (auto spot : this->_landing)
    {
        put(spot, 4);
    }
    put(this->_onward.size(), 4);
    for (auto& ways : this->_onward)
    {
        put(ways.size(), 4);
        for (auto& way : ways)
        {
            put(way.node, 4);
            put(way.steps, 4);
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

void atlas::gates() const
{
    std::call_once(this->_gates_once, [this] {
        auto began = std::chrono::steady_clock::now();
        auto path  = fb::config<std::string>("brain:gates", "cache/atlas.gates");
        this->index_gates();
        auto print  = this->fingerprint();
        auto loaded = this->load_gates(path, print);
        if (loaded == false)
        {
            this->build_gates();
            this->save_gates(path, print);
        }

        this->_arrivers.assign(this->_onward.size(), {});
        for (auto node = uint32_t{0}; node < this->_hops.size(); node++)
        {
            if (this->_landing[node] != UNREACHED)
                this->_arrivers[this->_landing[node]].push_back(node);
        }

        this->_backward.assign(this->_hops.size(), {});
        auto edges = size_t{0};
        for (auto spot = uint32_t{0}; spot < this->_onward.size(); spot++)
        {
            for (auto& way : this->_onward[spot])
            {
                this->_backward[way.node].push_back(edge{spot, way.steps});
                edges++;
            }
        }
        fb::logger::info("brain atlas: gates nodes={} spots={} edges={} loaded={} ms={}", this->_hops.size(), this->_onward.size(), edges, loaded, std::chrono::duration_cast<std::chrono::milliseconds>(std::chrono::steady_clock::now() - began).count());
    });
}

std::vector<uint32_t> atlas::flood(uint16_t map, const position& from) const
{
    auto ground = this->find_grid(map);
    if (ground == nullptr || from.x >= ground->width || from.y >= ground->height)
        return {};

    auto width                     = static_cast<size_t>(ground->width);
    auto found                     = std::vector<uint32_t>(width * ground->height, UNREACHED);
    auto open                      = std::vector<position>{from};
    found[from.y * width + from.x] = 0;
    for (auto head = size_t{0}; head < open.size(); head++)
    {
        auto at = open[head];
        if (head > 0 && this->warp_at(map, at))
            continue;

        auto steps = found[at.y * width + at.x] + 1;
        for (auto direction : {DIRECTION::LEFT, DIRECTION::TOP, DIRECTION::RIGHT, DIRECTION::BOTTOM})
        {
            if (ground->passable(at, direction) == false)
                continue;

            auto  next = atlas::forward(at, direction);
            auto& slot = found[next.y * width + next.x];
            if (slot != UNREACHED)
                continue;

            slot = steps;
            open.push_back(next);
        }
    }
    return found;
}

std::vector<atlas::edge> atlas::exits(uint16_t map, const position& from, const std::vector<uint32_t>& flooded) const
{
    auto found = std::vector<edge>{};
    auto base  = this->_bases.find(map);
    if (base == this->_bases.end())
        return found;

    auto  ground = this->find_grid(map);
    auto& hops   = this->warps(map);
    for (auto index = size_t{0}; index < hops.size(); index++)
    {
        auto& before = hops[index].before;
        auto  steps  = UNREACHED;
        if (flooded.empty())
            steps = static_cast<uint32_t>(std::abs(before.x - from.x) + std::abs(before.y - from.y));
        else if (before.x < ground->width && before.y < ground->height)
            steps = flooded[static_cast<size_t>(before.y) * ground->width + before.x];

        if (steps != UNREACHED)
            found.push_back(edge{base->second + static_cast<uint32_t>(index), steps});
    }
    return found;
}

atlas::edges_ptr atlas::landed(uint16_t map, const position& at) const
{
    auto key = atlas::gate(map, at);
    {
        auto lock  = std::lock_guard(this->_landed_mutex);
        auto known = this->_landed.find(key);
        if (known != this->_landed.end())
            return known->second;
    }

    auto made = std::make_shared<const std::vector<edge>>(this->exits(map, at, this->flood(map, at)));
    auto lock = std::lock_guard(this->_landed_mutex);
    return this->_landed.emplace(key, made).first->second;
}

std::optional<uint32_t> atlas::within(uint16_t map, const position& from, const std::vector<uint32_t>& flooded, const position& goal, uint16_t range) const
{
    auto ground = this->find_grid(map);
    if (ground == nullptr || flooded.empty())
    {
        auto straight = static_cast<uint32_t>(std::abs(goal.x - from.x) + std::abs(goal.y - from.y));
        return straight - std::min<uint32_t>(straight, range);
    }

    auto best = std::optional<uint32_t>{};
    auto keep = [&best](uint32_t steps) {
        if (steps != UNREACHED && (best.has_value() == false || steps < best.value()))
            best = steps;
    };
    auto width = static_cast<int>(ground->width);
    auto reach = static_cast<int>(range);
    for (auto dy = -reach; dy <= reach; dy++)
    {
        auto span = reach - std::abs(dy);
        for (auto dx = -span; dx <= span; dx++)
        {
            auto x = static_cast<int>(goal.x) + dx;
            auto y = static_cast<int>(goal.y) + dy;
            if (x < 0 || y < 0 || x >= width || y >= static_cast<int>(ground->height))
                continue;

            keep(flooded[static_cast<size_t>(y) * width + x]);
        }
    }
    if (best.has_value())
        return best;

    for (auto direction : {DIRECTION::LEFT, DIRECTION::TOP, DIRECTION::RIGHT, DIRECTION::BOTTOM})
    {
        auto next = atlas::forward(goal, direction);
        if (next.x >= ground->width || next.y >= ground->height)
            continue;

        auto steps = flooded[static_cast<size_t>(next.y) * width + next.x];
        if (steps != UNREACHED)
            keep(steps + 1);
    }
    return best;
}

atlas::plane atlas::toward(uint16_t map, const std::vector<aim>& aims) const
{
    static constexpr auto sides = std::array<std::pair<DIRECTION, DIRECTION>, 4>{
        std::pair{DIRECTION::LEFT,   DIRECTION::RIGHT },
        std::pair{DIRECTION::TOP,    DIRECTION::BOTTOM},
        std::pair{DIRECTION::RIGHT,  DIRECTION::LEFT  },
        std::pair{DIRECTION::BOTTOM, DIRECTION::TOP   },
    };

    auto made   = plane{};
    auto ground = this->find_grid(map);
    if (ground == nullptr)
        return made;

    auto width  = static_cast<int>(ground->width);
    made.width  = ground->width;
    made.height = ground->height;
    made.steps.assign(static_cast<size_t>(width) * ground->height, UNREACHED);
    made.owners.assign(made.steps.size(), UNREACHED);
    auto open = std::vector<position>{};
    auto seed = [&](int x, int y, uint32_t steps, uint32_t owner) {
        if (x < 0 || y < 0 || x >= width || y >= static_cast<int>(ground->height))
            return false;

        auto at   = position(static_cast<uint16_t>(x), static_cast<uint16_t>(y));
        auto cell = static_cast<size_t>(y) * width + x;
        if (made.steps[cell] != UNREACHED || ground->movable(at) == false || this->warp_at(map, at))
            return false;

        made.steps[cell]  = steps;
        made.owners[cell] = owner;
        open.push_back(at);
        return true;
    };

    auto late = std::vector<std::pair<position, uint32_t>>{};
    for (auto index = size_t{0}; index < aims.size(); index++)
    {
        auto& aim = aims[index];
        if (aim.map != map)
            continue;

        auto seeded = false;
        auto reach  = static_cast<int>(aim.range);
        for (auto dy = -reach; dy <= reach; dy++)
        {
            auto span = reach - std::abs(dy);
            for (auto dx = -span; dx <= span; dx++)
            {
                seeded = seed(aim.at.x + dx, aim.at.y + dy, 0, static_cast<uint32_t>(index)) || seeded;
            }
        }
        if (seeded == false)
            late.push_back({aim.at, static_cast<uint32_t>(index)});
    }
    for (auto& [goal, owner] : late)
    {
        for (auto& [direction, back] : sides)
        {
            auto next = atlas::forward(goal, direction);
            seed(next.x, next.y, 1, owner);
        }
    }
    std::stable_sort(open.begin(), open.end(), [&](const position& left, const position& right) {
        return made.steps[static_cast<size_t>(left.y) * width + left.x] < made.steps[static_cast<size_t>(right.y) * width + right.x];
    });

    for (auto head = size_t{0}; head < open.size(); head++)
    {
        auto at    = open[head];
        auto cell  = static_cast<size_t>(at.y) * width + at.x;
        auto steps = made.steps[cell] + 1;
        for (auto& [direction, back] : sides)
        {
            auto prior = atlas::forward(at, direction);
            if (prior.x >= ground->width || prior.y >= ground->height || ground->passable(prior, back) == false)
                continue;

            auto slot = static_cast<size_t>(prior.y) * width + prior.x;
            if (made.steps[slot] != UNREACHED)
                continue;

            made.steps[slot]  = steps;
            made.owners[slot] = made.owners[cell];
            if (this->warp_at(map, prior) == false)
                open.push_back(prior);
        }
    }
    return made;
}

atlas::estimation atlas::bearing::inside(uint16_t map, const position& spot) const
{
    auto found = this->planes.find(map);
    if (found == this->planes.end())
        return std::nullopt;

    auto& ground = found->second;
    if (ground.steps.empty())
    {
        auto best = estimation{};
        for (auto index = size_t{0}; index < this->aims.size(); index++)
        {
            auto& aim = this->aims[index];
            if (aim.map != map)
                continue;

            auto straight = static_cast<uint32_t>(std::abs(aim.at.x - spot.x) + std::abs(aim.at.y - spot.y));
            auto steps    = straight - std::min<uint32_t>(straight, aim.range);
            if (best.has_value() == false || steps < best->first)
                best = std::pair{steps, index};
        }
        return best;
    }

    if (spot.x >= ground.width || spot.y >= ground.height)
        return std::nullopt;

    auto cell  = static_cast<size_t>(spot.y) * ground.width + spot.x;
    auto steps = ground.steps[cell];
    if (steps == UNREACHED)
        return std::nullopt;

    return std::pair{steps, static_cast<size_t>(ground.owners[cell])};
}

std::string atlas::signature(const std::vector<aim>& aims)
{
    auto key = std::string{};
    key.reserve(aims.size() * 8);
    for (auto& aim : aims)
    {
        for (auto value : {aim.map, aim.at.x, aim.at.y, aim.range})
        {
            key.push_back(static_cast<char>(value & 0xFF));
            key.push_back(static_cast<char>(value >> 8));
        }
    }
    return key;
}

bool atlas::charted(const std::vector<aim>& aims) const
{
    auto lock  = std::lock_guard(this->_tables_mutex);
    auto known = this->_tables.find(atlas::signature(aims));
    return known != this->_tables.end() && known->second.wait_for(std::chrono::seconds{0}) == std::future_status::ready;
}

atlas::bearing_ptr atlas::table(const std::vector<aim>& aims) const
{
    auto key     = atlas::signature(aims);
    auto promise = std::promise<bearing_ptr>{};
    auto waiting = std::shared_future<bearing_ptr>{};
    {
        auto lock  = std::lock_guard(this->_tables_mutex);
        auto known = this->_tables.find(key);
        if (known != this->_tables.end())
        {
            waiting = known->second;
        }
        else
        {
            if (this->_tables.size() >= TABLE_CACHE_LIMIT)
                this->_tables.clear();
            this->_tables.emplace(key, promise.get_future().share());
        }
    }
    if (waiting.valid())
        return waiting.get();

    auto made = this->chart(aims);
    promise.set_value(made);
    return made;
}

atlas::course_ptr atlas::course(const std::unordered_set<uint16_t>& targets) const
{
    auto sorted = std::vector<uint16_t>(targets.begin(), targets.end());
    std::sort(sorted.begin(), sorted.end());
    auto key = std::string{};
    for (auto map : sorted)
    {
        key.push_back(static_cast<char>(map & 0xFF));
        key.push_back(static_cast<char>(map >> 8));
    }

    auto promise = std::promise<course_ptr>{};
    auto waiting = std::shared_future<course_ptr>{};
    {
        auto lock  = std::lock_guard(this->_courses_mutex);
        auto known = this->_courses.find(key);
        if (known != this->_courses.end())
        {
            waiting = known->second;
        }
        else
        {
            if (this->_courses.size() >= TABLE_CACHE_LIMIT)
                this->_courses.clear();
            this->_courses.emplace(key, promise.get_future().share());
        }
    }
    if (waiting.valid())
        return waiting.get();

    using node = std::pair<uint32_t, uint32_t>;
    auto made  = std::make_shared<std::vector<uint32_t>>(this->_areas.size(), UNREACHED);
    auto open  = std::priority_queue<node, std::vector<node>, std::greater<node>>{};
    for (auto id = uint32_t{0}; id < this->_areas.size(); id++)
    {
        for (auto index = this->_area_cross_offsets[id]; index < this->_area_cross_offsets[id + 1]; index++)
        {
            auto& way = this->_area_cross[index];
            if (targets.contains(way.hop->dest) && way.steps < (*made)[id])
                (*made)[id] = way.steps;
        }
        if ((*made)[id] != UNREACHED)
            open.push({(*made)[id], id});
    }

    while (open.empty() == false)
    {
        auto [cost, current] = open.top();
        open.pop();
        if (cost > (*made)[current])
            continue;

        for (auto index = this->_area_in_offsets[current]; index < this->_area_in_offsets[current + 1]; index++)
        {
            auto& back = this->_area_in[index];
            auto  next = cost + back.steps;
            if (next >= (*made)[back.node])
                continue;

            (*made)[back.node] = next;
            open.push({next, back.node});
        }
    }

    promise.set_value(made);
    return made;
}

atlas::bearing_ptr atlas::chart(const std::vector<aim>& aims) const
{
    using node = std::pair<uint32_t, uint32_t>;
    auto made  = std::make_shared<bearing>();
    made->aims = aims;
    made->nodes.assign(this->_areas.size(), UNREACHED);
    made->owners.assign(this->_areas.size(), UNREACHED);
    auto open = std::priority_queue<node, std::vector<node>, std::greater<node>>{};

    for (auto& aim : aims)
    {
        if (made->planes.contains(aim.map))
            continue;

        made->planes.emplace(aim.map, this->toward(aim.map, aims));
        auto span = this->_area_spans.find(aim.map);
        if (span == this->_area_spans.end())
            continue;

        for (auto id = span->second.first; id < span->second.second; id++)
        {
            auto found = made->inside(aim.map, this->_areas[id].center);
            if (found.has_value() == false || found->first >= made->nodes[id])
                continue;

            made->nodes[id]  = found->first;
            made->owners[id] = static_cast<uint32_t>(found->second);
            open.push({found->first, id});
        }
    }

    for (auto& [map, plane] : made->planes)
    {
        auto leaps = this->_area_leaps.find(map);
        if (leaps == this->_area_leaps.end())
            continue;

        for (auto& leap : leaps->second)
        {
            auto found = made->inside(map, leap.after);
            if (found.has_value() == false || leap.steps + found->first >= made->nodes[leap.from])
                continue;

            made->nodes[leap.from]  = leap.steps + found->first;
            made->owners[leap.from] = static_cast<uint32_t>(found->second);
            open.push({made->nodes[leap.from], leap.from});
        }
    }

    while (open.empty() == false)
    {
        auto [cost, current] = open.top();
        open.pop();
        if (cost > made->nodes[current])
            continue;

        for (auto index = this->_area_in_offsets[current]; index < this->_area_in_offsets[current + 1]; index++)
        {
            auto& back = this->_area_in[index];
            auto  next = cost + back.steps;
            if (back.passage || next >= made->nodes[back.node])
                continue;

            made->nodes[back.node]  = next;
            made->owners[back.node] = made->owners[current];
            open.push({next, back.node});
        }
    }

    return made;
}

std::vector<atlas::landfall> atlas::landings(uint16_t from, const std::vector<teleport>& teleports) const
{
    auto found = std::vector<landfall>{};
    auto maps  = fb::model::table::map;
    auto model = maps->find(from);
    auto root  = model != nullptr ? maps->find(model->root) : nullptr;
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
                found.push_back(landfall{index, side, static_cast<uint16_t>(params.id), position((params.x + right) / 2, (params.y + bottom) / 2)});
            }
        }
        else if (teleport.via == VIA::REVIVE)
        {
            if (root == nullptr)
                continue;

            for (auto& [side, map] : root->revive)
            {
                auto dest = static_cast<uint16_t>(map);
                found.push_back(landfall{index, side, dest, atlas::landing(dest)});
            }
        }
        else
        {
            for (auto dest : teleport.to)
            {
                found.push_back(landfall{index, CARDINAL::EAST, dest, atlas::landing(dest)});
            }
        }
    }
    return found;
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
            if (hop.passage)
                continue;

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
    if (atlas::areal())
        return this->trail(from, at, targets, level, closed, perilous, shunned);

    this->gates();
    if (targets.contains(from) && shunned.contains(from) == false)
        return plan{from, {}, 0, at};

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
    auto allowed = [&](uint32_t node) {
        auto& hop = *this->_hops[node];
        return (this->_landing[node] != UNREACHED) && level >= hop.min_level && level <= hop.max_level && closed.contains(atlas::gate(hop.map, hop.before)) == false &&
               (deadly(hop.dest) || shunned.contains(hop.dest) && targets.contains(hop.dest) == false) == false;
    };

    using node  = std::pair<uint32_t, uint32_t>;
    auto visits = std::unordered_map<uint32_t, std::pair<uint32_t, uint32_t>>{};
    auto open   = std::priority_queue<node, std::vector<node>, std::greater<node>>{};
    auto relax  = [&visits, &open](uint32_t next, uint32_t cost, uint32_t prior) {
        auto known = visits.find(next);
        if (known != visits.end() && known->second.first <= cost)
            return;

        visits.insert_or_assign(next, std::pair{cost, prior});
        open.push({cost, next});
    };

    for (auto& way : this->exits(from, at, this->flood(from, at)))
    {
        if (allowed(way.node))
            relax(way.node, way.steps + 1 + this->_hops[way.node]->toll, UNREACHED);
    }

    while (open.empty() == false)
    {
        auto [cost, current] = open.top();
        open.pop();
        if (cost > visits.at(current).first)
            continue;

        auto& hop = *this->_hops[current];
        if (targets.contains(hop.dest) && shunned.contains(hop.dest) == false)
        {
            auto result = plan{hop.dest, {}, cost, hop.after};
            for (auto step = current; step != UNREACHED; step = visits.at(step).second)
            {
                result.hops.push_back(*this->_hops[step]);
            }
            std::reverse(result.hops.begin(), result.hops.end());
            return result;
        }

        for (auto& way : this->_onward[this->_landing[current]])
        {
            if (allowed(way.node))
                relax(way.node, cost + way.steps + 1 + this->_hops[way.node]->toll, current);
        }
    }
    return std::nullopt;
}

bool atlas::areal()
{
    static const auto chosen = fb::config<std::string>("brain:route", "areas") == "areas";
    return chosen;
}

std::vector<atlas::position> atlas::stages(uint16_t map, const position& from, const position& to) const
{
    static constexpr auto sides = std::array{DIRECTION::LEFT, DIRECTION::TOP, DIRECTION::RIGHT, DIRECTION::BOTTOM};

    if (atlas::areal() == false)
        return {};

    this->areas();
    auto start = this->area_of(map, from);
    auto own   = this->area_of(map, to);
    auto ends  = std::unordered_set<uint32_t>{};
    if (own.has_value())
        ends.insert(own.value());
    for (auto side : sides)
    {
        auto beside = own.has_value() ? std::optional<uint32_t>{} : this->area_of(map, atlas::forward(to, side));
        if (beside.has_value())
            ends.insert(beside.value());
    }
    if (start.has_value() == false || ends.empty())
        return {};

    using node  = std::pair<uint32_t, uint32_t>;
    auto visits = std::unordered_map<uint32_t, std::pair<uint32_t, uint32_t>>{
        {start.value(), {0, UNREACHED}}
    };
    auto open = std::priority_queue<node, std::vector<node>, std::greater<node>>{};
    open.push({0, start.value()});
    while (open.empty() == false)
    {
        auto [cost, current] = open.top();
        open.pop();
        if (cost > visits.at(current).first)
            continue;

        if (ends.contains(current))
        {
            auto found = std::vector<position>{};
            for (auto step = current; step != UNREACHED; step = visits.at(step).second)
            {
                found.push_back(this->_areas[step].center);
            }
            std::reverse(found.begin(), found.end());
            return found;
        }

        for (auto index = this->_area_out_offsets[current]; index < this->_area_out_offsets[current + 1]; index++)
        {
            auto& way   = this->_area_out[index];
            auto  known = visits.find(way.node);
            if (known != visits.end() && known->second.first <= cost + way.steps)
                continue;

            visits.insert_or_assign(way.node, std::pair{cost + way.steps, current});
            open.push({cost + way.steps, way.node});
        }
    }
    return {};
}

std::optional<size_t> atlas::staged(uint16_t map, const position& at, const std::vector<position>& stages, size_t from) const
{
    this->areas();
    auto own = this->area_of(map, at);
    if (own.has_value() == false)
        return std::nullopt;

    auto& center = this->_areas[own.value()].center;
    for (auto index = from; index < stages.size(); index++)
    {
        if (stages[index] == center)
            return index;
    }
    return std::nullopt;
}

std::optional<atlas::plan> atlas::trail(uint16_t                            from,
                                        const position&                     at,
                                        const std::unordered_set<uint16_t>& targets,
                                        uint8_t                             level,
                                        const std::unordered_set<uint64_t>& closed,
                                        const std::unordered_set<uint32_t>& perilous,
                                        const std::unordered_set<uint16_t>& shunned) const
{
    this->areas();
    if (targets.contains(from) && shunned.contains(from) == false)
        return plan{from, {}, 0, at};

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
    auto allowed = [&](const warp& hop) {
        return level >= hop.min_level && level <= hop.max_level && closed.contains(atlas::gate(hop.map, hop.before)) == false &&
               (deadly(hop.dest) || shunned.contains(hop.dest) && targets.contains(hop.dest) == false) == false;
    };
    auto wanted = [&targets, &shunned](const warp& hop) {
        return targets.contains(hop.dest) && shunned.contains(hop.dest) == false;
    };

    struct visit
    {
        uint32_t    cost  = 0;
        uint32_t    prior = 0;
        const warp* hop   = nullptr;
    };
    using node  = std::tuple<uint32_t, uint32_t, uint32_t>;
    auto remain = this->course(targets);
    auto visits = std::unordered_map<uint32_t, visit>{};
    auto open   = std::priority_queue<node, std::vector<node>, std::greater<node>>{};
    auto finish = std::optional<visit>{};
    auto relax  = [&visits, &open, &remain](uint32_t next, uint32_t cost, uint32_t prior, const warp* hop) {
        auto rest = (*remain)[next];
        if (rest == UNREACHED)
            return;

        auto known = visits.find(next);
        if (known != visits.end() && known->second.cost <= cost)
            return;

        visits.insert_or_assign(next, visit{cost, prior, hop});
        open.push({cost + rest, cost, next});
    };
    auto cross = [&](const warp& hop, uint32_t into, uint32_t inward, uint32_t cost, uint32_t prior) {
        if (allowed(hop) == false)
            return;

        cost += hop.toll;
        if (wanted(hop))
        {
            if (finish.has_value() == false || cost < finish->cost)
                finish = visit{cost, prior, &hop};
            return;
        }
        if (into != UNREACHED)
            relax(into, cost + inward, prior, &hop);
    };

    if (auto outs = this->_area_doors.find(from); outs != this->_area_doors.end())
    {
        auto grid    = this->find_grid(from);
        auto flooded = this->flood(from, at);
        if (grid != nullptr && flooded.empty() == false)
        {
            for (auto& out : outs->second)
            {
                auto steps = flooded[static_cast<size_t>(out.door.y) * grid->width + out.door.x];
                if (steps != UNREACHED)
                    cross(*out.hop, out.into, out.inward, steps + 1, UNREACHED);
            }
        }
    }

    while (open.empty() == false)
    {
        auto [bound, cost, current] = open.top();
        open.pop();
        if (finish.has_value() && bound >= finish->cost)
            break;

        if (cost > visits.at(current).cost)
            continue;

        for (auto index = this->_area_out_offsets[current]; index < this->_area_out_offsets[current + 1]; index++)
        {
            auto& way = this->_area_out[index];
            relax(way.node, cost + way.steps, current, nullptr);
        }
        for (auto index = this->_area_cross_offsets[current]; index < this->_area_cross_offsets[current + 1]; index++)
        {
            auto& way = this->_area_cross[index];
            cross(*way.hop, way.into, way.inward, cost + way.steps, current);
        }
    }
    if (finish.has_value() == false)
        return std::nullopt;

    auto result = plan{finish->hop->dest, {*finish->hop}, finish->cost, finish->hop->after};
    for (auto step = finish->prior; step != UNREACHED;)
    {
        auto& seen = visits.at(step);
        if (seen.hop != nullptr)
            result.hops.push_back(*seen.hop);
        step = seen.prior;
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
    if (atlas::areal())
        return this->roam(from, at, level, closed, perilous, shunned);

    this->gates();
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

    auto result = std::unordered_set<uint16_t>{};
    if (shunned.contains(from) == false)
        result.insert(from);

    auto seen  = std::vector<bool>(this->_hops.size(), false);
    auto open  = std::vector<uint32_t>{};
    auto visit = [&](uint32_t node) {
        auto& hop = *this->_hops[node];
        if (seen[node] || (this->_landing[node] != UNREACHED) == false || level < hop.min_level || level > hop.max_level || closed.contains(atlas::gate(hop.map, hop.before)) ||
            shunned.contains(hop.dest))
            return;

        seen[node] = true;
        result.insert(hop.dest);
        if (deadly(hop.dest) == false)
            open.push_back(node);
    };

    for (auto& way : this->exits(from, at, this->flood(from, at)))
    {
        visit(way.node);
    }

    while (open.empty() == false)
    {
        auto current = open.back();
        open.pop_back();
        for (auto& way : this->_onward[this->_landing[current]])
        {
            visit(way.node);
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
    if (atlas::areal())
        return this->tread(from, at, level, closed, perilous, shunned, teleports, tolls);

    this->gates();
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

    using node  = std::pair<uint32_t, uint32_t>;
    auto costs  = std::vector<uint32_t>(this->_hops.size(), UNREACHED);
    auto open   = std::priority_queue<node, std::vector<node>, std::greater<node>>{};
    auto result = std::unordered_map<uint16_t, uint32_t>{};
    auto relax  = [&](uint32_t next, uint32_t cost) {
        auto& hop = *this->_hops[next];
        if (cost >= costs[next] || (this->_landing[next] != UNREACHED) == false || level < hop.min_level || level > hop.max_level || closed.contains(atlas::gate(hop.map, hop.before)) ||
            shunned.contains(hop.dest))
            return;

        costs[next] = cost;
        open.push({cost, next});
    };
    auto spread = [&](uint16_t map, uint32_t cost, const std::vector<edge>& ways) {
        if (shunned.contains(map) == false)
        {
            auto [known, fresh] = result.try_emplace(map, cost);
            if (fresh == false && cost < known->second)
                known->second = cost;
        }

        if (map != from && deadly(map))
            return;

        for (auto& way : ways)
        {
            relax(way.node, cost + way.steps + 1 + this->_hops[way.node]->toll + static_cast<uint32_t>(way.steps * rate(map)));
        }
    };

    spread(from, 0, this->exits(from, at, this->flood(from, at)));
    for (auto& fall : this->landings(from, teleports))
    {
        spread(fall.dest, teleports[fall.index].cost, *this->landed(fall.dest, fall.landing));
    }

    while (open.empty() == false)
    {
        auto [cost, current] = open.top();
        open.pop();
        if (cost > costs[current])
            continue;

        spread(this->_hops[current]->dest, cost, this->_onward[this->_landing[current]]);
    }
    return result;
}

std::unordered_set<uint16_t> atlas::roam(uint16_t                            from,
                                         const position&                     at,
                                         uint8_t                             level,
                                         const std::unordered_set<uint64_t>& closed,
                                         const std::unordered_set<uint32_t>& perilous,
                                         const std::unordered_set<uint16_t>& shunned) const
{
    this->areas();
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

    auto result = std::unordered_set<uint16_t>{};
    if (shunned.contains(from) == false)
        result.insert(from);

    auto seen  = std::vector<bool>(this->_areas.size(), false);
    auto open  = std::vector<uint32_t>{};
    auto enter = [&seen, &open](uint32_t next) {
        if (seen[next])
            return;

        seen[next] = true;
        open.push_back(next);
    };
    auto cross = [&](const warp& hop, uint32_t into) {
        if (level < hop.min_level || level > hop.max_level || closed.contains(atlas::gate(hop.map, hop.before)) || shunned.contains(hop.dest))
            return;

        result.insert(hop.dest);
        if (into != UNREACHED && deadly(hop.dest) == false)
            enter(into);
    };

    for (auto& way : this->departures(from, at))
    {
        cross(*way.door->hop, way.door->into);
    }

    while (open.empty() == false)
    {
        auto current = open.back();
        open.pop_back();
        for (auto index = this->_area_out_offsets[current]; index < this->_area_out_offsets[current + 1]; index++)
        {
            enter(this->_area_out[index].node);
        }
        for (auto index = this->_area_cross_offsets[current]; index < this->_area_cross_offsets[current + 1]; index++)
        {
            auto& way = this->_area_cross[index];
            cross(*way.hop, way.into);
        }
    }
    return result;
}

std::unordered_map<uint16_t, uint32_t> atlas::tread(uint16_t                                    from,
                                                    const position&                             at,
                                                    uint8_t                                     level,
                                                    const std::unordered_set<uint64_t>&         closed,
                                                    const std::unordered_set<uint32_t>&         perilous,
                                                    const std::unordered_set<uint16_t>&         shunned,
                                                    const std::vector<teleport>&                teleports,
                                                    const std::unordered_map<uint32_t, double>& tolls) const
{
    this->areas();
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

    using node  = std::pair<uint32_t, uint32_t>;
    auto costs  = std::vector<uint32_t>(this->_areas.size(), UNREACHED);
    auto open   = std::priority_queue<node, std::vector<node>, std::greater<node>>{};
    auto result = std::unordered_map<uint16_t, uint32_t>{};
    auto walked = [&rate](uint16_t map, uint32_t steps) {
        return steps + static_cast<uint32_t>(steps * rate(map));
    };
    auto relax = [&costs, &open](uint32_t next, uint32_t cost) {
        if (cost >= costs[next])
            return;

        costs[next] = cost;
        open.push({cost, next});
    };
    auto arrive = [&](uint16_t map, uint32_t cost) {
        if (shunned.contains(map) == false)
        {
            auto [known, fresh] = result.try_emplace(map, cost);
            if (fresh == false && cost < known->second)
                known->second = cost;
        }
        return map == from || deadly(map) == false;
    };
    auto cross = [&](const warp& hop, uint32_t into, uint32_t inward, uint32_t cost) {
        if (level < hop.min_level || level > hop.max_level || closed.contains(atlas::gate(hop.map, hop.before)) || shunned.contains(hop.dest))
            return;

        cost += hop.toll;
        if (arrive(hop.dest, cost) && into != UNREACHED)
            relax(into, cost + walked(hop.dest, inward));
    };
    auto leave = [&](uint16_t map, uint32_t cost, const std::vector<outlet>& ways) {
        if (arrive(map, cost) == false)
            return;

        for (auto& way : ways)
        {
            cross(*way.door->hop, way.door->into, way.door->inward, cost + walked(map, way.steps - 1) + 1);
        }
    };

    leave(from, 0, this->departures(from, at));
    for (auto& fall : this->landings(from, teleports))
    {
        leave(fall.dest, teleports[fall.index].cost, *this->settled(fall.dest, fall.landing));
    }

    while (open.empty() == false)
    {
        auto [cost, current] = open.top();
        open.pop();
        if (cost > costs[current])
            continue;

        auto map = this->_areas[current].map;
        for (auto index = this->_area_out_offsets[current]; index < this->_area_out_offsets[current + 1]; index++)
        {
            auto& way = this->_area_out[index];
            relax(way.node, cost + walked(map, way.steps));
        }
        for (auto index = this->_area_cross_offsets[current]; index < this->_area_cross_offsets[current + 1]; index++)
        {
            auto& way = this->_area_cross[index];
            cross(*way.hop, way.into, way.inward, cost + walked(map, way.steps - 1) + 1);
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

        if (goal.has_value() == false)
            return plan->cost;

        auto rest = this->within(plan->dest, plan->arrival, this->flood(plan->dest, plan->arrival), goal.value(), 0);
        if (rest.has_value() == false)
            return std::nullopt;

        return plan->cost + rest.value();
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
    auto shut  = std::all_of(closed.begin(), closed.end(), [this](uint64_t gate) {
        return this->_passages.contains(gate);
    });
    if (shut && (closed.empty() || closed.size() == this->_passages.size()))
    {
        auto sorted = std::vector<uint32_t>(targets.begin(), targets.end());
        std::sort(sorted.begin(), sorted.end());
        scope = std::to_string(level) + "|" + std::to_string(closed.size()) + "|" + (goal.has_value() ? std::to_string(goal->x) + "," + std::to_string(goal->y) : "") + "|";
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

    auto falls = this->landings(from, teleports);
    for (auto index = size_t{0}; index < teleports.size(); index++)
    {
        auto random    = teleports[index].via == VIA::RANDOM;
        auto sum       = uint64_t{0};
        auto reachable = uint64_t{0};
        auto count     = uint64_t{0};
        auto first     = std::optional<landfall>{};
        for (auto& fall : falls)
        {
            if (fall.index != index)
                continue;

            auto after = arrival(fall.dest, fall.landing);
            if (random == false)
            {
                if (after.has_value())
                    found.options.push_back(leap{index, fall.side, fall.dest, teleports[index].cost + after.value(), fall.landing});
                continue;
            }

            first = first.value_or(fall);
            count++;
            if (after.has_value())
            {
                sum += after.value();
                reachable++;
            }
        }
        if (random && count > 0 && reachable == count)
            found.options.push_back(leap{index, first->side, first->dest, teleports[index].cost + static_cast<uint32_t>(sum / reachable), first->landing});
    }
    return found;
}

void atlas::areas() const
{
    std::call_once(this->_areas_once, [this] {
        auto began  = std::chrono::steady_clock::now();
        this->_cell = static_cast<uint16_t>(std::max(1, fb::config<int>("brain:cell", CELL_SIZE)));
        this->build_areas();
        fb::logger::info("brain atlas: areas cell={} areas={} edges={} ms={}", this->_cell, this->_areas.size(), this->_area_in.size(), std::chrono::duration_cast<std::chrono::milliseconds>(std::chrono::steady_clock::now() - began).count());
    });
}

uint64_t atlas::cell_key(uint16_t map, const grid& ground, const position& at) const
{
    auto columns = (static_cast<uint32_t>(ground.width) + this->_cell - 1) / this->_cell;
    return (static_cast<uint64_t>(map) << 32) | ((at.y / this->_cell) * columns + at.x / this->_cell);
}

std::vector<uint32_t> atlas::measure(uint16_t map, const grid& ground, const position& from, const std::vector<uint32_t>& targets, std::vector<uint32_t>& scratch) const
{
    auto width = static_cast<size_t>(ground.width);
    auto found = std::vector<uint32_t>(targets.size(), UNREACHED);
    if (from.x >= ground.width || from.y >= ground.height)
        return found;

    scratch.resize(width * ground.height, UNREACHED);
    auto wanted = std::unordered_map<uint32_t, std::vector<size_t>>{};
    for (auto index = size_t{0}; index < targets.size(); index++)
    {
        wanted[targets[index]].push_back(index);
    }

    auto left = wanted.size();
    auto open = std::vector<position>{from};
    auto mark = [&](const position& at, uint32_t steps) {
        auto cell     = static_cast<uint32_t>(at.y * width + at.x);
        scratch[cell] = steps;
        auto hit      = wanted.find(cell);
        if (hit == wanted.end())
            return;

        for (auto index : hit->second)
        {
            found[index] = steps;
        }
        left--;
    };
    mark(from, 0);
    for (auto head = size_t{0}; head < open.size() && left > 0; head++)
    {
        auto at = open[head];
        if (head > 0 && this->warp_at(map, at))
            continue;

        auto steps = scratch[at.y * width + at.x] + 1;
        for (auto direction : {DIRECTION::LEFT, DIRECTION::TOP, DIRECTION::RIGHT, DIRECTION::BOTTOM})
        {
            if (ground.passable(at, direction) == false)
                continue;

            auto next = atlas::forward(at, direction);
            if (scratch[next.y * width + next.x] != UNREACHED)
                continue;

            mark(next, steps);
            open.push_back(next);
        }
    }

    for (auto& at : open)
    {
        scratch[at.y * width + at.x] = UNREACHED;
    }
    return found;
}

void atlas::build_areas() const
{
    static constexpr auto sides = std::array<std::pair<DIRECTION, DIRECTION>, 4>{
        std::pair{DIRECTION::LEFT,   DIRECTION::RIGHT },
        std::pair{DIRECTION::TOP,    DIRECTION::BOTTOM},
        std::pair{DIRECTION::RIGHT,  DIRECTION::LEFT  },
        std::pair{DIRECTION::BOTTOM, DIRECTION::TOP   },
    };
    struct crossing
    {
        uint32_t    from  = 0;
        uint32_t    steps = 0;
        uint16_t    dest  = 0;
        position    after;
        const warp* hop = nullptr;
    };
    struct stride
    {
        uint32_t from  = 0;
        uint32_t to    = 0;
        uint32_t steps = 0;
    };
    auto strides = std::vector<stride>{};

    auto pairs     = std::unordered_map<uint64_t, uint32_t>{};
    auto crossings = std::vector<crossing>{};
    auto keep      = [&pairs](uint32_t from, uint32_t to, uint32_t steps) {
        auto key   = (static_cast<uint64_t>(from) << 32) | to;
        auto known = pairs.find(key);
        if (known == pairs.end() || steps < known->second)
            pairs[key] = steps;
    };

    auto listed   = std::vector<uint16_t>{};
    auto arrivals = std::unordered_map<uint16_t, std::unordered_map<uint32_t, std::vector<uint16_t>>>{};
    for (auto& [map, hops] : this->_warps)
    {
        listed.push_back(map);
        for (auto& hop : hops)
        {
            listed.push_back(hop.dest);
            arrivals[hop.dest][(static_cast<uint32_t>(hop.after.y) << 16) | hop.after.x].push_back(map);
        }
    }
    std::sort(listed.begin(), listed.end());
    listed.erase(std::unique(listed.begin(), listed.end()), listed.end());

    auto cell    = static_cast<int>(this->_cell);
    auto scratch = std::vector<uint32_t>{};
    for (auto map : listed)
    {
        auto ground = this->find_grid(map);
        if (ground == nullptr)
            continue;

        auto  width  = static_cast<int>(ground->width);
        auto  height = static_cast<int>(ground->height);
        auto  labels = std::vector<uint32_t>(static_cast<size_t>(width) * height, UNREACHED);
        auto  doors  = std::unordered_map<uint32_t, std::vector<const warp*>>{};
        auto& outs   = this->_area_doors[map];
        for (auto& hop : this->warps(map))
        {
            if (hop.before.x >= width || hop.before.y >= height)
                continue;

            doors[static_cast<uint32_t>(hop.before.y * width + hop.before.x)].push_back(&hop);
            outs.push_back(area_door{&hop, hop.before, hop.dest, hop.after, UNREACHED, UNREACHED});
        }
        auto spread = std::vector<uint32_t>(static_cast<size_t>(width) * height, UNREACHED);
        auto first  = static_cast<uint32_t>(this->_areas.size());
        for (auto top = 0; top < height; top += cell)
        {
            for (auto left = 0; left < width; left += cell)
            {
                auto right  = std::min(width, left + cell);
                auto bottom = std::min(height, top + cell);
                for (auto y = top; y < bottom; y++)
                {
                    for (auto x = left; x < right; x++)
                    {
                        auto seed = position(static_cast<uint16_t>(x), static_cast<uint16_t>(y));
                        if (labels[y * width + x] != UNREACHED || ground->movable(seed) == false || this->warp_at(map, seed))
                            continue;

                        auto id               = static_cast<uint32_t>(this->_areas.size());
                        auto tiles            = std::vector<position>{seed};
                        labels[y * width + x] = id;
                        for (auto head = size_t{0}; head < tiles.size(); head++)
                        {
                            auto at = tiles[head];
                            for (auto& [direction, back] : sides)
                            {
                                auto next = atlas::forward(at, direction);
                                if (next.x < left || next.x >= right || next.y < top || next.y >= bottom)
                                    continue;

                                auto slot = static_cast<size_t>(next.y) * width + next.x;
                                if (labels[slot] != UNREACHED || ground->movable(next) == false || this->warp_at(map, next))
                                    continue;

                                if (ground->passable(at, direction) == false && ground->passable(next, back) == false)
                                    continue;

                                labels[slot] = id;
                                tiles.push_back(next);
                            }
                        }

                        auto sum_x = 0.0;
                        auto sum_y = 0.0;
                        for (auto& at : tiles)
                        {
                            sum_x += at.x;
                            sum_y += at.y;
                        }
                        auto mean_x = sum_x / tiles.size();
                        auto mean_y = sum_y / tiles.size();
                        auto apart  = [mean_x, mean_y](const position& tile) {
                            return (tile.x - mean_x) * (tile.x - mean_x) + (tile.y - mean_y) * (tile.y - mean_y);
                        };
                        auto center = *std::min_element(tiles.begin(), tiles.end(), [&apart](const position& a, const position& b) {
                            return apart(a) < apart(b);
                        });
                        auto fronts = std::vector<std::pair<position, uint16_t>>{};
                        for (auto& at : tiles)
                        {
                            for (auto& [direction, back] : sides)
                            {
                                auto next = atlas::forward(at, direction);
                                if (next.x >= width || next.y >= height)
                                    continue;

                                auto found = doors.find(static_cast<uint32_t>(next.y * width + next.x));
                                if (found == doors.end())
                                    continue;

                                if (ground->passable(at, direction) == false && ground->passable(next, back) == false)
                                    continue;

                                for (auto hop : found->second)
                                {
                                    fronts.push_back({at, hop->dest});
                                }
                            }
                        }
                        if (auto landed = arrivals.find(map); landed != arrivals.end())
                        {
                            for (auto& at : tiles)
                            {
                                auto found = landed->second.find((static_cast<uint32_t>(at.y) << 16) | at.x);
                                if (found == landed->second.end())
                                    continue;

                                for (auto from : found->second)
                                {
                                    fronts.push_back({at, from});
                                }
                            }
                        }
                        auto groups = std::vector<uint16_t>{};
                        for (auto& [front, dest] : fronts)
                        {
                            groups.push_back(dest);
                        }
                        std::sort(groups.begin(), groups.end());
                        groups.erase(std::unique(groups.begin(), groups.end()), groups.end());
                        if (fronts.empty() == false)
                        {
                            auto least  = std::numeric_limits<uint64_t>::max();
                            auto middle = center;
                            auto apart  = [&middle](const position& at) {
                                return std::abs(at.x - middle.x) + std::abs(at.y - middle.y);
                            };
                            for (auto& [front, own] : fronts)
                            {
                                auto reached            = std::vector<size_t>{static_cast<size_t>(front.y) * width + front.x};
                                spread[reached.front()] = 0;
                                for (auto head = size_t{0}; head < reached.size(); head++)
                                {
                                    auto slot = reached[head];
                                    auto at   = position(static_cast<uint16_t>(slot % width), static_cast<uint16_t>(slot / width));
                                    for (auto& [direction, back] : sides)
                                    {
                                        auto next = atlas::forward(at, direction);
                                        if (next.x >= width || next.y >= height)
                                            continue;

                                        auto onward = static_cast<size_t>(next.y) * width + next.x;
                                        if (labels[onward] != id || spread[onward] != UNREACHED)
                                            continue;

                                        if (ground->passable(at, direction) == false && ground->passable(next, back) == false)
                                            continue;

                                        spread[onward] = spread[slot] + 1;
                                        reached.push_back(onward);
                                    }
                                }

                                auto nearest = std::vector<uint32_t>(groups.size(), UNREACHED);
                                for (auto& [other, dest] : fronts)
                                {
                                    auto index     = static_cast<size_t>(std::lower_bound(groups.begin(), groups.end(), dest) - groups.begin());
                                    nearest[index] = std::min(nearest[index], spread[static_cast<size_t>(other.y) * width + other.x]);
                                }
                                auto sum = uint64_t{0};
                                for (auto steps : nearest)
                                {
                                    sum += steps;
                                }
                                if (sum < least || (sum == least && apart(front) < apart(center)))
                                {
                                    least  = sum;
                                    center = front;
                                }
                                for (auto slot : reached)
                                {
                                    spread[slot] = UNREACHED;
                                }
                            }
                        }
                        this->_areas.push_back(area{map, center});
                        this->_area_cells[this->cell_key(map, *ground, seed)].push_back(id);
                    }
                }
            }
        }
        this->_area_spans[map] = {first, static_cast<uint32_t>(this->_areas.size())};

        auto beside = std::unordered_map<uint32_t, std::unordered_set<uint32_t>>{};
        auto gates  = std::unordered_map<uint32_t, std::unordered_set<uint32_t>>{};
        for (auto y = 0; y < height; y++)
        {
            for (auto x = 0; x < width; x++)
            {
                auto own = labels[y * width + x];
                if (own == UNREACHED)
                    continue;

                auto at = position(static_cast<uint16_t>(x), static_cast<uint16_t>(y));
                for (auto& [direction, back] : sides)
                {
                    if (ground->passable(at, direction) == false)
                        continue;

                    auto next = atlas::forward(at, direction);
                    auto slot = static_cast<uint32_t>(next.y * width + next.x);
                    if (labels[slot] != UNREACHED && labels[slot] != own)
                        beside[own].insert(labels[slot]);
                    else if (doors.contains(slot))
                        gates[own].insert(slot);
                }
            }
        }

        for (auto id = first; id < this->_areas.size(); id++)
        {
            auto targets = std::vector<uint32_t>{};
            auto near    = std::vector<uint32_t>{};
            auto exits   = std::vector<uint32_t>{};
            if (auto found = beside.find(id); found != beside.end())
            {
                for (auto other : found->second)
                {
                    near.push_back(other);
                    auto& center = this->_areas[other].center;
                    targets.push_back(static_cast<uint32_t>(center.y * width + center.x));
                }
            }
            if (auto found = gates.find(id); found != gates.end())
            {
                for (auto slot : found->second)
                {
                    exits.push_back(slot);
                    targets.push_back(slot);
                }
            }
            if (targets.empty())
                continue;

            auto steps = this->measure(map, *ground, this->_areas[id].center, targets, scratch);
            for (auto index = size_t{0}; index < near.size(); index++)
            {
                if (steps[index] == UNREACHED)
                    continue;

                keep(id, near[index], steps[index]);
                strides.push_back(stride{id, near[index], steps[index]});
            }
            for (auto index = size_t{0}; index < exits.size(); index++)
            {
                auto walked = steps[near.size() + index];
                if (walked == UNREACHED)
                    continue;

                for (auto hop : doors[exits[index]])
                {
                    crossings.push_back(crossing{id, walked + 1, hop->dest, hop->after, hop});
                }
            }
        }
    }

    using landfalls = std::vector<std::pair<uint32_t, uint32_t>>;
    auto landings   = std::unordered_map<uint64_t, landfalls>{};
    auto land       = [&](uint16_t dest, const position& after) -> const landfalls& {
        auto key   = atlas::gate(dest, after);
        auto known = landings.find(key);
        if (known != landings.end())
            return known->second;

        auto& value  = landings[key];
        auto  ground = this->find_grid(dest);
        if (ground == nullptr)
            return value;

        auto found = std::vector<uint32_t>{};
        if (this->warp_at(dest, after))
        {
            for (auto& [direction, back] : sides)
            {
                auto next = atlas::forward(after, direction);
                if (next.x >= ground->width || next.y >= ground->height || ground->movable(next) == false || this->warp_at(dest, next))
                    continue;

                if (ground->passable(after, direction) == false && ground->passable(next, back) == false)
                    continue;

                auto into = this->area_of(dest, next);
                if (into.has_value() && std::find(found.begin(), found.end(), into.value()) == found.end())
                    found.push_back(into.value());
            }
        }
        else
        {
            auto into = this->area_of(dest, after);
            if (into.has_value())
                found.push_back(into.value());
        }

        for (auto into : found)
        {
            auto& center = this->_areas[into].center;
            auto  steps  = this->measure(dest, *ground, after, {static_cast<uint32_t>(center.y * ground->width + center.x)}, scratch);
            if (steps[0] != UNREACHED)
                value.push_back({into, steps[0]});
        }
        return value;
    };

    this->_area_out_offsets.assign(this->_areas.size() + 1, 0);
    for (auto& way : strides)
    {
        this->_area_out_offsets[way.from + 1]++;
    }
    for (auto index = size_t{1}; index < this->_area_out_offsets.size(); index++)
    {
        this->_area_out_offsets[index] += this->_area_out_offsets[index - 1];
    }
    this->_area_out.assign(strides.size(), edge{});
    auto placed = std::vector<uint32_t>(this->_area_out_offsets.begin(), this->_area_out_offsets.end() - 1);
    for (auto& way : strides)
    {
        this->_area_out[placed[way.from]++] = edge{way.to, way.steps};
    }

    auto crossed = std::vector<std::pair<uint32_t, area_cross>>{};
    auto backs   = std::vector<std::pair<uint32_t, edge>>{};
    for (auto& cross : crossings)
    {
        if (cross.hop->passage == false)
            this->_area_leaps[cross.dest].push_back(area_leap{cross.from, cross.steps, cross.after});
        auto& falls = land(cross.dest, cross.after);
        if (falls.empty())
            crossed.push_back({
                cross.from,
                area_cross{cross.hop, cross.steps, UNREACHED, UNREACHED}
            });

        for (auto& [into, inward] : falls)
        {
            if (cross.hop->passage)
                backs.push_back({
                    into,
                    edge{cross.from, cross.steps + inward, true}
                });
            else
                keep(cross.from, into, cross.steps + inward);
            crossed.push_back({
                cross.from,
                area_cross{cross.hop, cross.steps, into, inward}
            });
        }
    }

    this->_area_cross_offsets.assign(this->_areas.size() + 1, 0);
    for (auto& [from, way] : crossed)
    {
        this->_area_cross_offsets[from + 1]++;
    }
    for (auto index = size_t{1}; index < this->_area_cross_offsets.size(); index++)
    {
        this->_area_cross_offsets[index] += this->_area_cross_offsets[index - 1];
    }
    this->_area_cross.assign(crossed.size(), area_cross{});
    placed.assign(this->_area_cross_offsets.begin(), this->_area_cross_offsets.end() - 1);
    for (auto& [from, way] : crossed)
    {
        this->_area_cross[placed[from]++] = way;
    }

    for (auto& [map, outs] : this->_area_doors)
    {
        auto landed = std::vector<area_door>{};
        for (auto& out : outs)
        {
            auto& falls = land(out.dest, out.after);
            if (falls.empty())
                landed.push_back(out);

            for (auto& [into, inward] : falls)
            {
                landed.push_back(area_door{out.hop, out.door, out.dest, out.after, into, inward});
            }
        }
        outs = std::move(landed);
    }

    for (auto& [key, steps] : pairs)
    {
        backs.push_back({
            static_cast<uint32_t>(key),
            edge{static_cast<uint32_t>(key >> 32), steps}
        });
    }

    this->_area_in_offsets.assign(this->_areas.size() + 1, 0);
    for (auto& [to, back] : backs)
    {
        this->_area_in_offsets[to + 1]++;
    }
    for (auto index = size_t{1}; index < this->_area_in_offsets.size(); index++)
    {
        this->_area_in_offsets[index] += this->_area_in_offsets[index - 1];
    }
    this->_area_in.assign(backs.size(), edge{});
    auto filled = std::vector<uint32_t>(this->_area_in_offsets.begin(), this->_area_in_offsets.end() - 1);
    for (auto& [to, back] : backs)
    {
        this->_area_in[filled[to]++] = back;
    }
}

std::optional<uint32_t> atlas::area_of(uint16_t map, const position& at) const
{
    static constexpr auto sides = std::array<std::pair<DIRECTION, DIRECTION>, 4>{
        std::pair{DIRECTION::LEFT,   DIRECTION::RIGHT },
        std::pair{DIRECTION::TOP,    DIRECTION::BOTTOM},
        std::pair{DIRECTION::RIGHT,  DIRECTION::LEFT  },
        std::pair{DIRECTION::BOTTOM, DIRECTION::TOP   },
    };

    auto ground = this->find_grid(map);
    if (ground == nullptr)
        return std::nullopt;

    auto look = [&](const position& tile) -> std::optional<uint32_t> {
        if (ground->movable(tile) == false || this->warp_at(map, tile))
            return std::nullopt;

        auto found = this->_area_cells.find(this->cell_key(map, *ground, tile));
        if (found == this->_area_cells.end())
            return std::nullopt;

        if (found->second.size() == 1)
            return found->second.front();

        auto left   = (tile.x / this->_cell) * this->_cell;
        auto top    = (tile.y / this->_cell) * this->_cell;
        auto seen   = std::unordered_set<uint32_t>{static_cast<uint32_t>((tile.y << 16) | tile.x)};
        auto queued = std::vector<position>{tile};
        for (auto head = size_t{0}; head < queued.size(); head++)
        {
            auto here = queued[head];
            for (auto id : found->second)
            {
                if (this->_areas[id].center == here)
                    return id;
            }
            for (auto& [direction, back] : sides)
            {
                auto next = atlas::forward(here, direction);
                if (next.x < left || next.x >= left + this->_cell || next.y < top || next.y >= top + this->_cell)
                    continue;

                if (ground->movable(next) == false || this->warp_at(map, next) || seen.contains((next.y << 16) | next.x))
                    continue;

                if (ground->passable(here, direction) == false && ground->passable(next, back) == false)
                    continue;

                seen.insert((next.y << 16) | next.x);
                queued.push_back(next);
            }
        }
        return std::nullopt;
    };

    if (auto own = look(at); own.has_value())
        return own;

    for (auto& [direction, back] : sides)
    {
        auto next = atlas::forward(at, direction);
        if (next.x >= ground->width || next.y >= ground->height)
            continue;

        if (auto found = look(next); found.has_value())
            return found;
    }
    return std::nullopt;
}

std::vector<atlas::outlet> atlas::departures(uint16_t map, const position& at) const
{
    auto found = std::vector<outlet>{};
    auto outs  = this->_area_doors.find(map);
    auto grid  = this->find_grid(map);
    if (outs == this->_area_doors.end() || grid == nullptr)
        return found;

    auto flooded = this->flood(map, at);
    if (flooded.empty())
        return found;

    for (auto& out : outs->second)
    {
        auto steps = flooded[static_cast<size_t>(out.door.y) * grid->width + out.door.x];
        if (steps != UNREACHED)
            found.push_back(outlet{steps + 1, &out});
    }
    return found;
}

atlas::outlets_ptr atlas::settled(uint16_t map, const position& at) const
{
    auto key = atlas::gate(map, at);
    {
        auto lock  = std::lock_guard(this->_settled_mutex);
        auto known = this->_settled.find(key);
        if (known != this->_settled.end())
            return known->second;
    }

    auto made = std::make_shared<const std::vector<outlet>>(this->departures(map, at));
    auto lock = std::lock_guard(this->_settled_mutex);
    return this->_settled.emplace(key, made).first->second;
}

atlas::estimation atlas::estimate(uint16_t from, const position& at, const std::vector<aim>& aims, const std::vector<teleport>& teleports) const
{
    this->areas();
    if (aims.empty())
        return std::nullopt;

    auto chart = this->table(aims);
    auto after = [&](uint16_t on, const position& spot, const std::vector<outlet>& exits) {
        auto found = chart->inside(on, spot);
        auto keep  = [&found](uint32_t steps, size_t owner) {
            if (found.has_value() == false || steps < found->first)
                found = std::pair{steps, owner};
        };
        for (auto& way : exits)
        {
            if (way.door->hop->passage)
                continue;

            if (auto direct = chart->inside(way.door->dest, way.door->after); direct.has_value())
                keep(way.steps + direct->first, direct->second);

            if (way.door->into == UNREACHED)
                continue;

            auto rest = chart->nodes[way.door->into];
            if (rest != UNREACHED)
                keep(way.steps + way.door->inward + rest, chart->owners[way.door->into]);
        }
        return found;
    };

    auto best = after(from, at, this->departures(from, at));
    auto keep = [&best](uint32_t steps, size_t index) {
        if (best.has_value() == false || steps < best->first)
            best = std::pair{steps, index};
    };

    auto falls = this->landings(from, teleports);
    for (auto jump = size_t{0}; jump < teleports.size(); jump++)
    {
        auto random  = teleports[jump].via == VIA::RANDOM;
        auto sum     = uint64_t{0};
        auto count   = uint64_t{0};
        auto missed  = false;
        auto nearest = estimation{};
        for (auto& fall : falls)
        {
            if (fall.index != jump)
                continue;

            auto found = after(fall.dest, fall.landing, *this->settled(fall.dest, fall.landing));
            if (random == false)
            {
                if (found.has_value())
                    keep(teleports[jump].cost + found->first, found->second);
                continue;
            }

            count++;
            if (found.has_value() == false)
            {
                missed = true;
                continue;
            }
            sum += found->first;
            if (nearest.has_value() == false || found->first < nearest->first)
                nearest = found;
        }
        if (random && count > 0 && missed == false)
            keep(teleports[jump].cost + static_cast<uint32_t>(sum / count), nearest->second);
    }
    return best;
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
