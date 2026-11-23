#ifndef FB_GAME_HANDLER_BULLETIN_H
#define FB_GAME_HANDLER_BULLETIN_H

#include <fb/game/server.h>
#include <fb/game/handler/character_protocol.h>

#include <memory>

namespace fb::game::handler::protocol {

namespace game_reqs = fb::protocol::game::request;

template <fb::protocol::CLIENT_VERSION V>
class bulletin : public fb::game::handler::character_protocol<game_reqs::bulletin<V>>
{
public:
    bulletin(fb::game::server& server);
    bulletin(const bulletin&)             = delete;
    bulletin(bulletin&&)                  = delete;
    bulletin& operator= (const bulletin&) = delete;
    bulletin& operator= (bulletin&&)      = delete;

    async::task<bool> handle(fb::actor::self<character> ch, game_reqs::bulletin<V>& request) override;

private:
    async::task<void> handle_sections(fb::actor::self<character> ch);
    async::task<void> handle_articles(fb::actor::self<character> ch,
                                      std::weak_ptr<character>   weak,
                                      game_reqs::bulletin<V>&    request);
    async::task<void> handle_article(fb::actor::self<character> ch,
                                     std::weak_ptr<character>   weak,
                                     game_reqs::bulletin<V>&    request);
    async::task<void> handle_write(fb::actor::self<character> ch,
                                   std::weak_ptr<character>   weak,
                                   game_reqs::bulletin<V>&    request);
    async::task<void> handle_delete(fb::actor::self<character> ch,
                                    std::weak_ptr<character>   weak,
                                    game_reqs::bulletin<V>&    request);
    async::task<void> handle_mail(fb::actor::self<character> ch,
                                  std::weak_ptr<character>   weak,
                                  game_reqs::bulletin<V>&    request);
    async::task<void> handle_send_mail(fb::actor::self<character> ch,
                                       std::weak_ptr<character>   weak,
                                       game_reqs::bulletin<V>&    request);
};

} // namespace fb::game::handler::protocol

#endif // FB_GAME_HANDLER_BULLETIN_H
