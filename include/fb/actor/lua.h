#ifndef __ACTOR_LUA_H__
#define __ACTOR_LUA_H__

#include <async/task.h>
#include <fb/actor/ref.h>
#include <fb/actor/registry.h>
#include <fb/async_executor.h>
#include <fb/lua.h>

#include <functional>
#include <utility>

template <typename T>
class fb::lua::context::target_builder
{
private:
    context&          _lua;
    fb::actor::ref<T> _target;

public:
    std::function<async::task<void>(T&)> yield;
    std::function<async::task<int>()>    resume;

    target_builder(context& lua, fb::actor::ref<T> target) :
        _lua(lua),
        _target(std::move(target))
    { }

    int run()
    {
        auto builder   = this->_lua.new_co_builder();
        builder.resume = std::move(this->resume);
        if (this->yield)
        {
            builder.yield = [target = this->_target, yield = std::move(this->yield)]() -> async::task<void> {
                auto ran = co_await target.enter([&yield](T& object) {
                    return yield(object);
                });

                if (ran == false)
                    throw fb::lua::cancelled("the target of the script is gone");
            };
        }

        return builder.run();
    }
};

template <typename T>
fb::lua::context::target_builder<T> fb::lua::context::new_co_builder(fb::actor::ref<T> target)
{
    return target_builder<T>(*this, std::move(target));
}

template <typename T>
fb::actor::ref<T> fb::lua::context::toref(int offset)
{
    auto object = this->touserdata<T>(offset);
    if (this->executor.actors.finished(object))
        return fb::actor::ref<T>{};

    return this->executor.actors.address(std::move(object));
}

template <typename T>
fb::actor::local<T> fb::lua::context::tolocal(int offset)
{
    auto object = this->touserdata<T>(offset);
    if (object == nullptr || this->executor.actors.finished(object))
        return fb::actor::local<T>(nullptr);

    auto found = this->executor.actors.ref_of(object);
    if (found.has_value())
    {
        auto handle = found->local();
        if (handle.has_value() == false)
            return fb::actor::local<T>(nullptr);

        return std::move(handle.value());
    }
    else if constexpr (fb::actor::thread_owned<T>)
    {
        if (object->thread() != fb::thread::current())
            return fb::actor::local<T>(nullptr);

        return fb::actor::local<T>(std::move(object));
    }
    else
    {
        return fb::actor::local<T>(nullptr);
    }
}

#endif // !__ACTOR_LUA_H__
