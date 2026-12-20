#ifndef __FB_GAME_SCRIPT_HOOKS_H__
#define __FB_GAME_SCRIPT_HOOKS_H__

#include <async/task.h>
#include <fb/model/model.h>

#include <atomic>
#include <cstdint>
#include <memory>
#include <optional>
#include <string>
#include <unordered_map>
#include <utility>
#include <vector>

namespace fb::game {

class server;
class character;
class map;

struct script_hook
{
    double      chance = 1.0;
    std::string func;
};

struct map_walk
{
    std::optional<uint32_t>                      quest;
    std::string                                  event;
    std::vector<fb::model::area<uint16_t>>       areas;
    std::optional<std::pair<uint16_t, uint16_t>> tiles;
    double                                       chance = 1.0;
    std::string                                  func;

    bool matched(const character& ch, const fb::game::map& map, const fb::model::point16_t& position) const;
};

struct script_hooks
{
    class container;

    using ptr = std::shared_ptr<const script_hooks>;

    static constexpr auto REGISTRY_KEY = "fb.script_hooks";

    std::string              path;
    std::vector<script_hook> strikes;
    std::vector<script_hook> idles;
    std::vector<map_walk>    walks;
    std::vector<std::string> concasts;
    std::vector<std::string> damaged;
    std::vector<std::string> dies;
};

class script_hooks::container
{
private:
    using hook_table = std::unordered_map<uint32_t, script_hooks>;

    struct registry
    {
        hook_table items;
        hook_table mobs;
        hook_table maps;
        hook_table spells;
    };

    using registry_ptr = std::shared_ptr<const registry>;

    fb::game::server&         _server;
    std::atomic<registry_ptr> _registry{std::make_shared<registry>()};

public:
    explicit container(fb::game::server& server);
    container(const container&) = delete;
    container(container&&)      = delete;

private:
    static script_hooks::ptr find(const registry_ptr& registry, const hook_table& hooks, uint32_t id);

public:
    async::task<void> load();
    script_hooks::ptr item(uint32_t id) const;
    script_hooks::ptr mob(uint32_t id) const;
    script_hooks::ptr map(uint32_t id) const;
    script_hooks::ptr spell(uint32_t id) const;
};

} // namespace fb::game

#endif
