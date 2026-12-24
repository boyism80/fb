#include <fb/game/handler/protocol/browser.h>

#include <fb/game/protocol/browser.h>
#include <fb/game/server.h>
#include <fb/http_client.h>
#include <fb/logger.h>

#include <cstdint>
#include <exception>
#include <format>
#include <optional>
#include <string>
#include <tuple>
#include <vector>

using table = fb::model::table;

namespace game_reqs     = fb::protocol::game::request;
namespace game_resp     = fb::protocol::game::response;
namespace internal_reqs = fb::protocol::internal::request;

namespace fb::game::handler::protocol {

template <fb::protocol::CLIENT_VERSION V>
async::task<bool> browser<V>::handle(fb::socket<character>& session, game_reqs::browser<V>& request)
{
    if constexpr (game_resp::browser<V>::supported)
    {
        auto ch    = session.self();
        auto error = std::optional<std::string>{};
        try
        {
            auto role    = static_cast<uint8_t>(ch->role());
            auto ui_mode = static_cast<uint8_t>(ch->ui_mode);
            switch (static_cast<game_reqs::BROWSER_TYPE>(request.type))
            {
            case game_reqs::BROWSER_TYPE::BULLETIN:
            {
                auto sections = std::vector<uint32_t>{};
                for (auto& [id, model] : table::bulletin)
                {
                    if (ch->condition(model.condition))
                        sections.push_back(id);
                }

                auto&& resp = co_await this->server.http.post("internal", "/bulletin/ticket", internal_reqs::IssueBulletinTicket{ch->world(), ch->id, role, sections, ui_mode});
                auto   url  = std::format("{}/bulletin", fb::config<std::string>("web:url"));
                std::ignore = ch->send(game_resp::browser<V>(request.type, url, url, std::format("world={}&{}", ch->world(), resp.ticket)));
            }
            break;

            case game_reqs::BROWSER_TYPE::PROFILE:
            {
                auto&& resp = co_await this->server.http.post("internal", "/profile/ticket", internal_reqs::IssueProfileTicket{ch->world(), ch->id, role, ui_mode});
                auto   url  = std::format("{}/profile#", fb::config<std::string>("web:url"));
                std::ignore = ch->send(game_resp::browser<V>(request.type, url, resp.ticket));
            }
            break;

            default:
                fb::logger::warn("unknown browser request type: {}", request.type);
                break;
            }
        }
        catch (std::exception& e)
        {
            fb::logger::warn("browser ticket failed: {}", e.what());
            error = _TEXT(MESSAGE_REQUEST_UNCONFIRMED);
        }

        if (error.has_value())
            ch->message(error.value());
    }

    co_return true;
}

template class browser<fb::protocol::CLIENT_VERSION::v550>;
template class browser<fb::protocol::CLIENT_VERSION::v565>;
template class browser<fb::protocol::CLIENT_VERSION::v651>;

} // namespace fb::game::handler::protocol
