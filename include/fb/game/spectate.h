#ifndef __SPECTATE_H__
#define __SPECTATE_H__

#include <async/task.h>
#include <fb/actor/ref.h>

#include <cstdint>
#include <memory>
#include <string>
#include <vector>

namespace fb::game {

class character;

class spectate : public std::enable_shared_from_this<spectate>
{
private:
    character&                             _owner;
    std::vector<fb::actor::ref<character>> _followers;

public:
    explicit spectate(character& owner);
    ~spectate();

    character& owner();
    bool       empty() const;

    static async::task<bool> join(fb::actor::ref<character> spectator, fb::actor::ref<character> owner);
    async::task<void>        leave(fb::actor::ref<character> spectator);
    async::task<void>        clear();
    void                     lead(std::string ip, uint16_t port, uint8_t host);
    async::task<void>        sync();
    void                     sync_direction();
};

} // namespace fb::game

#endif
