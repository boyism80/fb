#include <fb/game/server.h>
#include <fb/model/model.h>

#include <memory>
#include <mutex>
#include <shared_mutex>
#include <string>
#include <string_view>
#include <unordered_map>

fb::model::npc* fb::model::___npc::name2npc(std::string_view name, std::string_view loc) const
{
    static auto cache_owner = std::weak_ptr<const ___npc>{};
    static auto cache       = std::unordered_map<std::string, fb::model::npc*>{};
    static auto cache_mutex = std::shared_mutex{};

    auto name_str = std::string(loc) + '\n' + std::string(name);
    {
        auto lock = std::shared_lock(cache_mutex);
        if (cache_owner.lock().get() == this)
        {
            auto it = cache.find(name_str);
            if (it != cache.end())
                return it->second;
        }
    }

    for (auto& npc : *this)
    {
        if (fb::model::named(npc.second.name, name, loc))
        {
            auto published = fb::model::table::npc.get();
            if (published.get() == this)
            {
                auto lock = std::lock_guard(cache_mutex);
                if (cache_owner.lock() != published)
                {
                    cache.clear();
                    cache_owner = published;
                }

                cache[name_str] = &npc.second;
            }

            return &npc.second;
        }
    }

    return nullptr;
}
