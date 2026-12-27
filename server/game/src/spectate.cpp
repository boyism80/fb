#include <fb/game/spectate.h>

#include <fb/execution_context.h>
#include <fb/game/character.h>
#include <fb/game/map.h>

#include <algorithm>
#include <cstdint>
#include <memory>
#include <string>
#include <utility>
#include <vector>

using namespace fb::game;

spectate::spectate(character& owner) :
    _owner(owner),
    _address(character::container::address(owner.shared_from_this_as<character>()))
{ }

spectate::~spectate()
{ }

character& spectate::owner()
{
    return this->_owner;
}

bool spectate::empty() const
{
    return this->_followers.empty();
}

async::task<bool> spectate::join(fb::actor::ref<character> spectator, fb::actor::ref<character> owner)
{
    if (spectator == owner)
        co_return false;

    auto ready = co_await spectator.call([](character& ch) {
        return ch.watching.lock() == nullptr && ch.trade == nullptr;
    });
    if (ready.value_or(false) == false)
        co_return false;

    auto spectator_id = co_await spectator.call([](character& ch) {
        return ch.id;
    });
    if (spectator_id.has_value() == false)
        co_return false;

    auto session = co_await owner.call([spectator, id = spectator_id.value()](character& ch) -> std::shared_ptr<spectate> {
        if (ch.trade != nullptr)
            return nullptr;

        if (auto watching = ch.watching.lock(); watching != nullptr && watching->owner().id == id)
            return nullptr;

        if (ch.spectate == nullptr)
            ch.spectate = std::make_shared<spectate>(ch);

        auto& followers = ch.spectate->_followers;
        auto  exists    = std::any_of(followers.begin(), followers.end(), [&](const auto& ref) {
            return ref == spectator;
        });
        if (exists == false)
            followers.push_back(spectator);

        return ch.spectate;
    });

    if (session.has_value() == false || session.value() == nullptr)
        co_return false;

    auto attached = co_await spectator.enter([session = session.value()](character& ch) {
        if (ch.watching.lock() != nullptr || ch.trade != nullptr)
            return false;

        ch.dialog.cancel("spectate");
        ch.watching = session;
        ch.view     = {.buffs = shown_buff::from(ch.buffs)};
        ch.refresh_concealment();
        return true;
    });

    if (attached.value_or(false) == false)
    {
        std::ignore = co_await owner.enter([session = session.value(), spectator](character& ch) {
            if (ch.spectate.get() != session.get())
                return;

            std::erase_if(session->_followers, [&](const auto& ref) {
                return ref == spectator || ref.expired();
            });

            if (session->_followers.empty())
                ch.spectate = nullptr;
        });
        co_return false;
    }

    std::ignore = co_await owner.call([session = session.value()](character& ch) -> async::task<void> {
        if (ch.spectate.get() != session.get())
            co_return;

        co_await session->sync();
        if (ch.spectate.get() == session.get())
            session->introduce();
    });
    co_return true;
}

async::task<void> spectate::leave(fb::actor::ref<character> spectator)
{
    auto self = this->shared_from_this();

    std::ignore = co_await spectator.enter([self](character& ch) {
        ch.unwatch(*self);
    });

    std::ignore = co_await this->_address.enter([self, spectator](character& ch) {
        if (ch.spectate.get() != self.get())
            return;

        std::erase_if(self->_followers, [&](const auto& ref) {
            return ref == spectator || ref.expired();
        });

        if (self->_followers.empty())
            ch.spectate = nullptr;
    });
}

async::task<void> spectate::clear()
{
    auto self      = this->shared_from_this();
    auto followers = std::make_shared<std::vector<fb::actor::ref<character>>>();

    std::ignore = co_await this->_address.enter([self, followers](character& ch) {
        if (ch.spectate.get() != self.get())
            return;

        *followers  = std::exchange(self->_followers, {});
        ch.spectate = nullptr;
    });

    for (auto& follower : *followers)
    {
        std::ignore = co_await follower.enter([self](character& ch) {
            ch.unwatch(*self);
        });
    }
}

void spectate::lead(std::string ip, uint16_t port, uint8_t host)
{
    auto self       = this->shared_from_this();
    auto owner      = this->_owner.shared_from_this_as<character>();
    auto followers  = std::exchange(this->_followers, {});
    owner->spectate = nullptr;
    for (auto& follower : followers)
    {
        follower.post([self, owner, ip, port, host](character& ch) -> async::task<void> {
            if (ch.watching.lock().get() != self.get())
                co_return;

            if (co_await ch.follow.start(FOLLOW_TYPE::SPECTATE, owner->name(), ip, port, host))
                co_return;

            ch.unwatch(*self);
        });
    }
}

async::task<void> spectate::sync()
{
    auto map = this->_owner.map();
    if (map == nullptr)
        co_return;

    auto pos       = this->_owner.position();
    auto dir       = this->_owner.direction();
    auto followers = this->_followers;

    for (auto& follower : followers)
    {
        std::ignore = co_await follower.enter([map, pos, dir](character& ch) -> async::task<void> {
            auto mapped = ch.map().get() != map.get();
            if (mapped)
            {
                std::ignore = co_await ch.map(map, pos, {.skip_instance_rule = true});
            }
            else if (ch.position() != pos)
            {
                ch.position(pos, true);
            }

            if (ch.direction() != dir)
                ch.direction(dir);

            if (mapped == false && ch.spectate != nullptr)
                co_await ch.spectate->sync();
        });
    }
}

void spectate::sync_direction()
{
    auto dir = this->_owner.direction();
    for (auto& follower : this->_followers)
    {
        follower.post([dir](character& ch) {
            if (ch.direction() != dir)
                ch.direction(dir);
        });
    }
}

void spectate::introduce()
{
    if (this->_introducing)
        return;

    this->_introducing = true;
    auto detached      = async::propagation::scoped_guard{fb::execution_context::detach({})};
    this->_address.post([self = this->shared_from_this()](character& ch) {
        self->_introducing = false;
        if (ch.spectate.get() != self.get())
            return;

        self->_profile = std::make_shared<const character_profile>(character_profile::from(ch));
        self->show();
    });
}

void spectate::show()
{
    if (this->_profile == nullptr)
        return;

    auto status   = character_status::from(this->_owner);
    auto revision = ++this->_revision;
    auto detached = async::propagation::scoped_guard{fb::execution_context::detach({})};
    for (auto& follower : this->_followers)
    {
        follower.post([self = this->shared_from_this(), status, profile = this->_profile, revision, name = this->_owner.name()](character& ch) {
            ch.watch(*self, status, profile, revision, name);
        });
    }
}

void spectate::request()
{
    this->_address.post([self = this->shared_from_this()](character& ch) {
        if (ch.spectate.get() == self.get())
            self->introduce();
    });
}
