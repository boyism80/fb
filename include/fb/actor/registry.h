#ifndef __ACTOR_REGISTRY_H__
#define __ACTOR_REGISTRY_H__

#include <fb/actor/cell.h>
#include <fb/actor/ref.h>

#include <memory>
#include <optional>
#include <type_traits>
#include <unordered_map>
#include <vector>

namespace fb::actor {

class registry
{
private:
    using table = std::unordered_map<const void*, std::shared_ptr<cell>>;

private:
    std::unordered_map<const fb::thread*, table> _tables;

public:
    explicit registry(const std::vector<fb::thread*>& executors);
    registry(const registry&)             = delete;
    registry& operator= (const registry&) = delete;

public:
    template <typename T>
    [[nodiscard]] ref<T> spawn(const std::shared_ptr<T>& object, fb::thread& executor)
    {
        return ref<T>(this->add(registry::key(object.get()), object, executor), object);
    }

    template <typename T>
    [[nodiscard]] std::optional<ref<T>> ref_of(const std::shared_ptr<T>& object) const
    {
        auto found = this->find(registry::key(object.get()));
        if (found == nullptr)
            return std::nullopt;

        return ref<T>(found, object);
    }

private:
    template <typename T>
    static const void* key(const T* object)
    {
        if constexpr (std::is_polymorphic_v<T>)
            return dynamic_cast<const void*>(object);
        else
            return object;
    }

    std::shared_ptr<cell> add(const void* key, std::shared_ptr<void> object, fb::thread& executor);
    std::shared_ptr<cell> find(const void* key) const;
};

} // namespace fb::actor

#endif // !__ACTOR_REGISTRY_H__
