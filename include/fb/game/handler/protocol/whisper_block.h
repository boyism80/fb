#ifndef FB_GAME_HANDLER_WHISPER_BLOCK_H
#define FB_GAME_HANDLER_WHISPER_BLOCK_H

#include <fb/game/server.h>
#include <fb/handler.h>

namespace fb::game::handler::protocol {

namespace game_reqs = fb::protocol::game::request;

template <fb::protocol::CLIENT_VERSION V>
class whisper_block : public fb::handler::protocol<fb::game::server, game_reqs::whisper_block<V>, 1000, 20>
{
public:
    whisper_block(fb::game::server& server);
    whisper_block(const whisper_block&)             = delete;
    whisper_block(whisper_block&&)                  = delete;
    whisper_block& operator= (const whisper_block&) = delete;
    whisper_block& operator= (whisper_block&&)      = delete;

    async::task<bool> handle(fb::socket<character>& session, game_reqs::whisper_block<V>& request) override final;
};

} // namespace fb::game::handler::protocol

#endif // FB_GAME_HANDLER_WHISPER_BLOCK_H
