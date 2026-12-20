#include <fb/game/handler/timer/buff_timer.h>

#include <fb/logger.h>

#include <exception>
#include <format>
#include <memory>
#include <thread>
#include <tuple>
#include <vector>

using namespace fb::game::handler::timer;

buff_timer::buff_timer(fb::game::server& server) :
    fb::handler::timer<fb::game::server>(server)
{ }

async::task<void> buff_timer::handle(const fb::model::datetime& now, std::thread::id id)
{
    auto thread = this->server.threads.at(id);
    auto params = thread->template data<thread_params>();

    auto view = params->map_view;
    for (auto& map : *view)
    {
        if (map->active == false)
            continue;

        if (map->objects.size() == 0)
            continue;

        // Scripts suspend between objects, so an object may leave or be freed before its turn.
        auto concast = std::vector<std::weak_ptr<fb::game::object>>{};
        for (const auto& [fd, obj] : map->objects)
        {
            if (obj->buffs.size() == 0)
                continue;

            concast.push_back(obj->weak_from_this_as<fb::game::object>());
        }

        for (auto& weak : concast)
        {
            auto map_id = map->id;
            auto obj    = weak.lock();
            if (obj == nullptr)
                continue;

            auto ended_buffs = std::vector<std::shared_ptr<fb::game::buff>>();
            auto buffs       = obj->buffs; // To avoid iterator invalidation
            for (auto& [buff_id, buff] : buffs)
            {
                // An earlier on_concast may have moved the object off this thread, killed it or removed this buff.
                if (obj->thread() != thread)
                    break;

                if (obj->is(OBJECT_TYPE::LIFE) && static_cast<fb::game::life&>(*obj).alive() == false)
                    break;

                if (obj->buffs.find(buff_id) != buff)
                    continue;

                if (buff->remaining() <= 0ms)
                {
                    ended_buffs.push_back(buff);
                    continue;
                }

                auto& model = buff->model();
                auto  hooks = this->server.hooks.spell(model.id);
                if (hooks == nullptr)
                    continue;

                for (auto& func : hooks->concasts)
                {
                    auto lua = this->server.lua.open(hooks->path, func);
                    if (!lua)
                        continue;

                    // A caster on another map gets no credit; on_concast receives nil and applies damage only.
                    // thread() is compared first because map() may only be read on the caster's own thread.
                    auto caster = buff->caster.lock();
                    if (caster != nullptr && (caster->thread() != obj->thread() || caster->map() != obj->map()))
                        caster = nullptr;

                    lua->pushobject(obj);
                    lua->pushobject(caster);
                    lua->pushobject(buff);

                    try
                    {
                        std::ignore = co_await lua->call(3);
                    }
                    catch (std::exception& e)
                    {
                        fb::logger::warn("buff_timer: {} failed (map={}, spell={}): {}", func, map_id, model.id, e.what());
                    }
                }
            }

            auto target = this->server.actors.address(obj);
            for (auto& buff : ended_buffs)
            {
                auto spell_id      = buff->model().id;
                auto remove_failed = false;
                try
                {
                    std::ignore = co_await target.enter([spell_id, &buff](fb::game::object& owner) -> async::task<void> {
                        if (owner.buffs.find(spell_id) == buff && buff->remaining() <= 0ms)
                            std::ignore = co_await owner.buffs.remove(spell_id);
                    });
                }
                catch (std::exception& e)
                {
                    fb::logger::warn("buff_timer: remove failed (map={}, spell={}): {}", map_id, spell_id, e.what());
                    remove_failed = true;
                }

                if (remove_failed)
                {
                    target.post([spell_id](fb::game::object& owner) {
                        owner.buffs.discard_expired(spell_id);
                    });
                }
            }
        }
    }

    co_return;
}
