#ifndef FB_GAME_HIRED_MERCHANT_H
#define FB_GAME_HIRED_MERCHANT_H

#include <async/task.h>
#include <fb/game/npc.h>
#include <fb/synchronized.h>

#include <atomic>
#include <cstdint>
#include <memory>
#include <string>
#include <unordered_map>

namespace fb::protocol::marketplace {
class Merchant;
}

namespace fb::game {

/// An NPC that sells the items of the character who hired it. The marketplace service owns its items and money.
class hired_merchant : public npc
{
public:
    class container;

private:
    std::string _name;
    bool        _locked;

public:
    const uint64_t id;
    const uint32_t owner_id;

    hired_merchant(fb::game::server& server, const fb::model::npc& model, const fb::protocol::marketplace::Merchant& merchant);

    const std::string& name() const override;
    uint8_t            color() const override;
    bool               locked() const;
    void               locked(bool value);
};

/// The merchants standing on the maps of this host. Every host asks for the list again, so a merchant that expired,
/// got locked or was hired before a restart shows up without anyone calling it.
class hired_merchant::container
{
private:
    using registry = std::unordered_map<uint64_t, std::shared_ptr<hired_merchant>>;

    fb::game::server&          _server;
    fb::synchronized<registry> _merchants;
    std::atomic<uint32_t>      _removed = 0;

public:
    explicit container(fb::game::server& server);

    async::task<void> refresh();
    void              spawn(const fb::protocol::marketplace::Merchant& merchant);
    void              remove(uint64_t id);
};

} // namespace fb::game

#endif // FB_GAME_HIRED_MERCHANT_H
