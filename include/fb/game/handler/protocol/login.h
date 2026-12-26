#ifndef FB_GAME_HANDLER_LOGIN_H
#define FB_GAME_HANDLER_LOGIN_H

#include <fb/game/server.h>
#include <fb/handler.h>

#include <chrono>
#include <cstdint>
#include <memory>
#include <string>
#include <string_view>
#include <vector>

namespace fb::game::handler::protocol {

namespace game_reqs = fb::protocol::game::request;

template <fb::protocol::CLIENT_VERSION V>
class login : public fb::handler::protocol<fb::game::server, game_reqs::login<V>, 1000, 10, true>
{
    using ch_ptr_t = std::shared_ptr<character>;

private:
    static constexpr uint32_t LOGIN_RETRY_COUNT    = 10;
    static constexpr auto     LOGIN_RETRY_INTERVAL = std::chrono::milliseconds(500);
    static constexpr auto     FOLLOW_TIMEOUT       = std::chrono::seconds(10);
    static constexpr auto     FOLLOW_INTERVAL      = std::chrono::milliseconds(500);

public:
    login(fb::game::server& server);
    login(const login&)             = delete;
    login(login&&)                  = delete;
    login& operator= (const login&) = delete;
    login& operator= (login&&)      = delete;

private:
    uint32_t              world(const game_reqs::login<V>& request) const;
    void                  init_items(const std::vector<internal::Item>& response, character& ch);
    void                  init_achievements(const std::vector<internal::Achievement>& response, character& ch);
    async::task<ch_ptr_t> init(const game_reqs::login<V>& request, fb::socket<character>& session);
    async::task<bool>     load(const game_reqs::login<V>& request, const internal_resp::Init& resp, ch_ptr_t ch, std::shared_ptr<fb::game::map> target_map, fb::model::point16_t where);
    std::string           elapsed_message(std::string_view dt);
    async::task<bool>     assert_login(const game_reqs::login<V>& request);
    async::task<void>     redirect(fb::socket<character>& session, const game_reqs::login<V>& request, std::string ip, uint16_t port, uint8_t host);
    async::task<bool>     follow(fb::socket<character>& session, game_reqs::login<V>& request);
    async::task<bool>     go_home(fb::socket<character>& session, game_reqs::login<V>& request);
    async::task<void>     arrive(character& ch, fb::game::transfer_follow follow);

public:
    async::task<bool> handle(fb::socket<character>& session, game_reqs::login<V>& request) override;
};

} // namespace fb::game::handler::protocol

#endif // FB_GAME_HANDLER_LOGIN_H
