#include <fb/execution_context.h>

#include <fb/actor/cell.h>
#include <fb/async_executor.h>
#include <fb/cancelled.h>
#include <fb/context.h>

#include <coroutine>
#include <memory>
#include <thread>
#include <utility>

using namespace fb;

namespace {

thread_local std::shared_ptr<execution_context> active_frame;

} // namespace

execution_context::execution_context() :
    _slots(std::make_shared<slot_storage>())
{ }

execution_context::execution_context(std::shared_ptr<slot_storage> slots, std::shared_ptr<fb::actor::cell> actor, std::shared_ptr<fb::actor::cell> tearing) :
    _slots(std::move(slots)),
    _actor(std::move(actor)),
    _tearing(std::move(tearing))
{ }

execution_context::execution_context(std::shared_ptr<execution_context> origin) :
    _slots(origin->_slots),
    _home(origin->_home),
    _actor(origin->_actor),
    _tearing(origin->_tearing),
    _origin(std::move(origin))
{ }

std::shared_ptr<execution_context> execution_context::create()
{
    return std::shared_ptr<execution_context>(new execution_context());
}

std::shared_ptr<execution_context> execution_context::fork(std::shared_ptr<fb::actor::cell> actor) const
{
    return std::shared_ptr<execution_context>(new execution_context(this->_slots, std::move(actor), this->_tearing));
}

std::shared_ptr<execution_context> execution_context::teardown(std::shared_ptr<fb::actor::cell> actor) const
{
    auto tearing = actor;
    return std::shared_ptr<execution_context>(new execution_context(this->_slots, std::move(actor), std::move(tearing)));
}

std::shared_ptr<execution_context> execution_context::current()
{
    return active();
}

std::shared_ptr<execution_context> execution_context::active()
{
    return active_frame;
}

void execution_context::active(std::shared_ptr<execution_context> value)
{
    active_frame = std::move(value);
}

async::propagation::token execution_context::token()
{
    return async::propagation::capture();
}

async::propagation::token execution_context::token(async::propagation::token value)
{
    if (value)
        return value;

    return token();
}

async::propagation::token execution_context::token(std::shared_ptr<execution_context> value)
{
    return std::static_pointer_cast<void>(std::move(value));
}

async::propagation::token execution_context::detach(async::propagation::token value)
{
    if (value)
        return value;

    auto parent = active();
    if (parent == nullptr || (parent->_actor == nullptr && parent->_home == nullptr))
        return token(std::move(parent));

    return token(parent->fork(nullptr));
}

std::shared_ptr<execution_context> execution_context::frame(async::propagation::token value)
{
    if (value == nullptr)
        return nullptr;

    return std::static_pointer_cast<execution_context>(value);
}

void execution_context::pending(async::propagation::token value)
{
    if (value)
        async::propagation::set_pending(std::move(value));
}

void execution_context::install_propagation_hooks(async_executor&)
{
    auto& hooks = async::propagation::runtime();

    hooks.capture = []() -> async::propagation::token {
        auto frame = active();
        if (frame == nullptr || (frame->_actor == nullptr && frame->_home == nullptr))
            return token(std::move(frame));

        auto origin = frame->_origin != nullptr ? frame->_origin : frame;
        if (origin->homed())
            return token(std::move(origin));
        else if (frame->_origin != nullptr)
            return token(std::move(frame));
        else
            return token(std::shared_ptr<execution_context>(new execution_context(std::move(origin))));
    };

    hooks.install = [](async::propagation::token value) {
        active(frame(std::move(value)));
    };

    hooks.restore = [](async::propagation::token value) {
        active(frame(std::move(value)));
    };

    hooks.on_suspend = []() {
        if (auto* ctx = context::local::try_get())
            ctx->outbound.flush();
    };

    hooks.on_complete = []() {
        if (auto* ctx = context::local::try_get())
            ctx->outbound.flush();
    };

    hooks.resume = [](const async::propagation::token& waiter, std::coroutine_handle<> handle) {
        auto waiting = static_cast<execution_context*>(waiter.get());
        if (waiting == nullptr || waiting->_origin != nullptr)
            return false;

        auto& actor = waiting->actor();
        if (actor != nullptr)
        {
            if (actor->here())
                return false;

            return actor->resume(handle);
        }
        else
        {
            auto home = waiting->home();
            if (home == nullptr || home->id() == std::this_thread::get_id())
                return false;

            return home->resume(handle);
        }
    };
}

void execution_context::checkpoint()
{
    if (active_frame != nullptr && active_frame->cancelled())
        throw fb::cancelled{};
}

bool execution_context::cancelled() const
{
    return this->_actor != nullptr && this->admits(*this->_actor) == false;
}

bool execution_context::admitted(const fb::actor::cell& cell)
{
    if (active_frame != nullptr)
        return active_frame->admits(cell);
    else
        return cell.running();
}

bool execution_context::admits(const fb::actor::cell& cell) const
{
    return cell.running() || (this->_tearing.get() == &cell && cell.stopping());
}

bool execution_context::tears(const fb::actor::cell& cell) const
{
    return this->_tearing.get() == &cell;
}

bool execution_context::homed() const
{
    if (this->_actor != nullptr)
        return this->_actor->arrived();
    else
        return this->_home != nullptr && this->_home == fb::thread::current();
}

fb::thread* execution_context::home() const
{
    return this->_home;
}

void execution_context::home(fb::thread* value)
{
    this->_home = value;
}

const std::shared_ptr<fb::actor::cell>& execution_context::actor() const
{
    return this->_actor;
}

void execution_context::actor(std::shared_ptr<fb::actor::cell> value)
{
    this->_actor = std::move(value);
}
