#include <fb/game/server.h>
#include <fb/model/model.h>
#include <random.h>

#include <cstdint>
#include <memory>
#include <mutex>
#include <optional>
#include <shared_mutex>
#include <string>
#include <string_view>
#include <unordered_map>

using namespace fb::model::enum_value;

std::optional<fb::model::point16_t> fb::model::map::spawn_position() const
{
    if (this->teleport.empty())
        return std::nullopt;

    auto& dsl = this->teleport.at(random<uint32_t>(0, this->teleport.size() - 1));
    switch (dsl.header)
    {
    case DSL::area:
    {
        auto params = fb::model::dsl::area(dsl.params);
        auto x      = random<uint16_t>(params.left, params.right);
        auto y      = random<uint16_t>(params.top, params.bottom);
        return fb::model::point16_t{x, y};
    }

    case DSL::point:
    {
        auto params = fb::model::dsl::point(dsl.params);
        return fb::model::point16_t{params.x, params.y};
    }

    default:
        return std::nullopt;
    }
}

fb::model::map* fb::model::___map::name2map(std::string_view name, std::string_view loc) const
{
    static auto cache_owner = std::weak_ptr<const ___map>{};
    static auto cache       = std::unordered_map<std::string, fb::model::map*>{};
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

    for (auto& [k, v] : *this)
    {
        if (fb::model::named(v.name, name, loc))
        {
            auto published = fb::model::table::map.get();
            if (published.get() == this)
            {
                auto lock = std::lock_guard(cache_mutex);
                if (cache_owner.lock() != published)
                {
                    cache.clear();
                    cache_owner = published;
                }

                cache[name_str] = &v;
            }

            return &v;
        }
    }

    return nullptr;
}