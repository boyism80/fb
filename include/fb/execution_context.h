#ifndef __EXECUTION_CONTEXT_H__
#define __EXECUTION_CONTEXT_H__

#include <async/propagation.h>

#include <cstddef>
#include <memory>
#include <unordered_map>
#include <utility>

namespace fb::actor {

class cell;

} // namespace fb::actor

namespace fb {

class async_executor;
class thread;

class execution_context
{
public:
    using slot_key     = std::size_t;
    using slot_storage = std::unordered_map<slot_key, std::shared_ptr<void>>;

    static std::shared_ptr<execution_context>        create();
    [[nodiscard]] std::shared_ptr<execution_context> fork(std::shared_ptr<fb::actor::cell> actor) const;
    [[nodiscard]] std::shared_ptr<execution_context> teardown(std::shared_ptr<fb::actor::cell> actor) const;

    [[nodiscard]] static std::shared_ptr<execution_context> current();
    [[nodiscard]] static std::shared_ptr<execution_context> active();
    static void                                             active(std::shared_ptr<execution_context> value);

    [[nodiscard]] static async::propagation::token token();
    [[nodiscard]] static async::propagation::token token(async::propagation::token value);
    [[nodiscard]] static async::propagation::token token(std::shared_ptr<execution_context> value);
    [[nodiscard]] static async::propagation::token detach(async::propagation::token value);

    [[nodiscard]] static std::shared_ptr<execution_context> frame(async::propagation::token value);

    static void pending(async::propagation::token value);

    static void install_propagation_hooks(async_executor& executor);

    static void        checkpoint();
    static bool        admitted(const fb::actor::cell& cell);
    [[nodiscard]] bool cancelled() const;
    [[nodiscard]] bool homed() const;
    [[nodiscard]] bool admits(const fb::actor::cell& cell) const;
    [[nodiscard]] bool tears(const fb::actor::cell& cell) const;

    [[nodiscard]] fb::thread* home() const;
    void                      home(fb::thread* value);

    [[nodiscard]] const std::shared_ptr<fb::actor::cell>& actor() const;
    void                                                  actor(std::shared_ptr<fb::actor::cell> value);

    template <typename T>
    void slot(slot_key id, T value)
    {
        (*this->_slots)[id] = std::make_shared<T>(std::move(value));
    }

    template <typename T>
    [[nodiscard]] T* slot(slot_key id) const
    {
        if (this->_slots == nullptr)
            return nullptr;

        auto found = this->_slots->find(id);
        if (found == this->_slots->end())
            return nullptr;

        return static_cast<T*>(found->second.get());
    }

private:
    execution_context();
    execution_context(std::shared_ptr<slot_storage> slots, std::shared_ptr<fb::actor::cell> actor, std::shared_ptr<fb::actor::cell> tearing);
    explicit execution_context(std::shared_ptr<execution_context> origin);

    std::shared_ptr<slot_storage>      _slots;
    fb::thread*                        _home = nullptr;
    std::shared_ptr<fb::actor::cell>   _actor;
    std::shared_ptr<fb::actor::cell>   _tearing;
    std::shared_ptr<execution_context> _origin;
};

} // namespace fb

#endif // !__EXECUTION_CONTEXT_H__
