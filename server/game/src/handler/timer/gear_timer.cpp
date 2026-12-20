#include <fb/game/handler/timer/gear_timer.h>

#include <fb/logger.h>

#include <exception>
#include <map>
#include <memory>
#include <thread>
#include <tuple>
#include <utility>
#include <vector>

using namespace fb::game::handler::timer;

gear_timer::gear_timer(fb::game::server& server) :
    fb::handler::timer<fb::game::server>(server)
{ }

async::task<void> gear_timer::handle(const fb::model::datetime& now, std::thread::id id)
{
    auto thread = this->server.threads.at(id);
    auto params = thread->template data<thread_params>();
    auto lua    = this->server.lua.open();

    auto view = params->map_view;
    for (auto& map : *view)
    {
        if (map->active == false)
            continue;

        if (map->objects.size() == 0)
            continue;

        using equipment_map = std::map<EQUIPMENT_PARTS, std::shared_ptr<fb::game::equipment>>;
        auto concast        = std::vector<std::pair<std::weak_ptr<fb::game::character>, equipment_map>>{};
        for (const auto& [fd, obj] : map->objects)
        {
            if (obj->is(OBJECT_TYPE::CHARACTER) == false)
                continue;

            auto ch = std::static_pointer_cast<fb::game::character>(obj.shared());
            concast.push_back({std::weak_ptr<fb::game::character>{ch}, ch->items.equipments()});
        }

        for (auto& [weak, equipments] : concast)
        {
            for (auto& [part, equipment] : equipments)
            {
                if (equipment == nullptr)
                    continue;

                auto ch = weak.lock();
                if (ch == nullptr)
                    break;

                if (ch->thread() != thread)
                    break;

                if (ch->state() == STATE::GHOST)
                    break;

                if (ch->items.equipment(part) != equipment)
                    continue;

                auto hooks = this->server.hooks.item(equipment->model().id);
                if (hooks == nullptr)
                    continue;

                for (auto& func : hooks->concasts)
                {
                    if (!lua)
                    {
                        lua = this->server.lua.open();
                        if (!lua)
                            continue;
                    }

                    try
                    {
                        if (lua->load(hooks->path) == false || lua->func(func) == false)
                            continue;

                        lua->pushobject(ch);
                        lua->pushobject(equipment);
                        std::ignore = co_await lua->call(2);
                    }
                    catch (std::exception& e)
                    {
                        lua = fb::lua::context::guard{};
                        fb::logger::warn("gear_timer: {} failed (map={}): {}", func, map->id, e.what());
                    }
                    catch (...)
                    {
                        lua = fb::lua::context::guard{};
                        fb::logger::warn("gear_timer: {} failed (map={})", func, map->id);
                    }
                }
            }
        }
    }

    co_return;
}
