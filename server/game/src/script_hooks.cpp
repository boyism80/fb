#include <fb/game/script_hooks.h>

#include <fb/game/character.h>
#include <fb/game/map.h>
#include <fb/game/server.h>
#include <fb/logger.h>

#include <algorithm>
#include <exception>
#include <format>
#include <memory>
#include <string>
#include <tuple>
#include <utility>

using namespace fb::game;
using namespace fb::model::enum_value;
using table = fb::model::table;

bool map_walk::matched(const character& ch, const fb::game::map& map, const fb::model::point16_t& position) const
{
    if (this->quest.has_value() && ch.quests.contains(this->quest.value()) == false)
        return false;

    if (this->event.empty() == false && (table::event->contains(this->event) == false || table::event[this->event].is_active(ch.server.now()) == false))
        return false;

    if (this->areas.empty() == false && std::ranges::none_of(this->areas, [&position](const auto& area) {
            return area.contains(position);
        }))
        return false;

    auto tile = map(position.x, position.y);
    if (this->tiles.has_value() && (tile == nullptr || tile->id < this->tiles->first || tile->id > this->tiles->second))
        return false;

    return true;
}

script_hooks::container::container(fb::game::server& server) :
    _server(server)
{ }

script_hooks::ptr script_hooks::container::find(const registry_ptr& registry, const hook_table& hooks, uint32_t id)
{
    auto found = hooks.find(id);
    if (found == hooks.end())
        return nullptr;

    return script_hooks::ptr(registry, &found->second);
}

async::task<void> script_hooks::container::load()
{
    auto* thread = this->_server.threads.least_loaded();
    if (thread == nullptr)
        co_return;

    auto builder = thread->new_builder<void>();
    builder.func = [this](auto&) -> async::task<void> {
        auto add = [this](hook_table& hooks, uint32_t id, std::string path, const auto& model) -> async::task<void> {
            auto lua = this->_server.lua.open(path, "on_init");
            if (!lua)
                co_return;

            auto entry = script_hooks{.path = path};
            lua->env(script_hooks::REGISTRY_KEY, &entry);
            lua->pushobject(model);
            try
            {
                std::ignore = co_await lua->call(1);
            }
            catch (const std::exception& e)
            {
                fb::logger::warn("on_init failed: {}: {}", path, e.what());
            }

            lua->env<script_hooks>(script_hooks::REGISTRY_KEY, nullptr);
            hooks.emplace(id, std::move(entry));
        };

        auto loaded = std::make_shared<registry>();
        for (auto& [id, model] : table::item)
        {
            auto path      = std::format("scripts/item/{}.lua", id);
            auto equipment = dynamic_cast<const fb::model::equipment*>(&model);
            if (model.type == ITEM_TYPE::WEAPON)
                co_await add(loaded->items, id, path, static_cast<const fb::model::weapon&>(model));
            else if (equipment != nullptr)
                co_await add(loaded->items, id, path, *equipment);
        }

        for (auto& [id, model] : table::mob)
        {
            co_await add(loaded->mobs, id, std::format("scripts/mob/{}.lua", id), model);
        }

        for (auto& [id, model] : table::map)
        {
            co_await add(loaded->maps, id, std::format("scripts/map/{}.lua", id), model);
        }

        for (auto& [id, model] : table::spell)
        {
            co_await add(loaded->spells, id, std::format("scripts/spell/{}.lua", id), model);
        }

        auto spells = table::spell;
        for (auto& [id, rows] : table::mob_skill)
        {
            auto total = 0.0;
            for (auto& row : rows)
            {
                auto type = spells[row.spell].type;
                if (type != SPELL_TYPE::TARGET && type != SPELL_TYPE::NORMAL)
                    fb::logger::fatal("mob {} has skill {} that needs player input", id, row.spell);

                if (!this->_server.lua.open(std::format("scripts/spell/{}.lua", row.spell), "on_cast"))
                    fb::logger::fatal("mob {} has skill {} without a cast script", id, row.spell);

                total += row.chance;
            }

            if (total > 100.0)
                fb::logger::fatal("mob {} has skills whose chances add up to {}", id, total);
        }

        this->_registry.store(std::move(loaded));
        co_return;
    };

    co_await builder.dispatch();
}

script_hooks::ptr script_hooks::container::item(uint32_t id) const
{
    auto registry = this->_registry.load();
    return script_hooks::container::find(registry, registry->items, id);
}

script_hooks::ptr script_hooks::container::mob(uint32_t id) const
{
    auto registry = this->_registry.load();
    return script_hooks::container::find(registry, registry->mobs, id);
}

script_hooks::ptr script_hooks::container::map(uint32_t id) const
{
    auto registry = this->_registry.load();
    return script_hooks::container::find(registry, registry->maps, id);
}

script_hooks::ptr script_hooks::container::spell(uint32_t id) const
{
    auto registry = this->_registry.load();
    return script_hooks::container::find(registry, registry->spells, id);
}
