#include <fb/game/handler/protocol/bulletin.h>

#include <fb/encoding.h>
#include <fb/game/bulletin.h>
#include <fb/game/mail_box.h>
#include <fb/game/server.h>
#include <fb/http_client.h>
#include <fb/logger.h>

#include <json/json.h>

#include <exception>
#include <format>
#include <memory>
#include <optional>
#include <string>
#include <vector>

using table = fb::model::table;
using namespace fb::model::enum_value;

namespace game_reqs = fb::protocol::game::request;
namespace game_resp = fb::protocol::game::response;

namespace fb::game::handler::protocol {

template <fb::protocol::CLIENT_VERSION V>
bulletin<V>::bulletin(fb::game::server& server) :
    fb::handler::protocol<fb::game::server, game_reqs::bulletin<V>>(server)
{ }

template <fb::protocol::CLIENT_VERSION V>
async::task<bool> bulletin<V>::handle(fb::socket<character>& session, game_reqs::bulletin<V>& request)
{
    auto ch = session.self();
    switch (request.action)
    {
    case BULLETIN_ACTION::SECTIONS:
        co_await handle_sections(ch);
        break;

    case BULLETIN_ACTION::ARTICLES:
        co_await handle_articles(ch, request);
        break;

    case BULLETIN_ACTION::ARTICLE:
        co_await handle_article(ch, request);
        break;

    case BULLETIN_ACTION::WRITE:
        co_await handle_write(ch, request);
        break;

    case BULLETIN_ACTION::FORM:
        co_await handle_form(ch, request);
        break;

    case BULLETIN_ACTION::DELETE:
        co_await handle_delete(ch, request);
        break;

    case BULLETIN_ACTION::MAIL:
        co_await handle_mail(ch, request);
        break;

    case BULLETIN_ACTION::SEND_MAIL:
        co_await handle_send_mail(ch, request);
        break;

    default:
        co_return false;
    }

    co_return true;
}

template <fb::protocol::CLIENT_VERSION V>
async::task<void> bulletin<V>::handle_sections(fb::actor::self<character> ch)
{
    ch->bulletin.show();
    co_return;
}

template <fb::protocol::CLIENT_VERSION V>
async::task<void> bulletin<V>::handle_articles(fb::actor::self<character> ch, game_reqs::bulletin<V>& request)
{
    auto mail  = request.section == 0xFFFF;
    auto error = std::optional<std::string>{};
    try
    {
        if (mail)
        {
            auto&& summaries = co_await ch->mail_box.list(request.offset, 20);

            auto flag = MAIL_BUTTON_ENABLE::NONE;
            if (ch->level() >= fb::model::const_value::mail::REQUIRED_LEVEL)
                flag |= MAIL_BUTTON_ENABLE::NEW;

            ch->mail_box.show(summaries, flag);
        }
        else
        {
            auto   section  = request.section;
            auto&& articles = co_await this->server.bulletin.list(ch->world(), request.section, request.offset);

            auto  bulletin_table = table::bulletin;
            auto& model          = bulletin_table[section];
            auto  flag           = BULLETIN_BUTTON_ENABLE::UP;
            if (ch->condition(model.condition))
                flag |= BULLETIN_BUTTON_ENABLE::WRITE;

            if (this->server.lua.open(std::format("scripts/bulletin/{}.lua", section), "on_form"))
                flag |= BULLETIN_BUTTON_ENABLE::FORM;

            ch->bulletin.show(model, articles, flag);
        }
    }
    catch (fb::http_error& e)
    {
        fb::logger::warn("bulletin articles failed: {}", e.what());
        error = _TEXT(MESSAGE_REQUEST_UNCONFIRMED);
    }
    catch (std::exception& e)
    {
        error = e.what();
    }

    if (error.has_value())
        ch->message(error.value());
}

template <fb::protocol::CLIENT_VERSION V>
async::task<void> bulletin<V>::handle_article(fb::actor::self<character> ch, game_reqs::bulletin<V>& request)
{
    auto mail  = request.section == 0xFFFF;
    auto error = std::optional<std::string>{};
    try
    {
        if (mail)
        {
            auto&& mail = co_await ch->mail_box.read(request.article);

            auto flag = MAIL_BUTTON_ENABLE::UP;
            if (ch->level() >= fb::model::const_value::mail::REQUIRED_LEVEL)
                flag |= MAIL_BUTTON_ENABLE::NEW;

            ch->mail_box.show(mail, flag);

            if (!mail.read)
            {
                auto log_data              = Json::Value();
                log_data["character_id"]   = static_cast<Json::Int64>(ch->id);
                log_data["character_name"] = ch->name();
                log_data["mail_id"]        = request.article;
                log_data["sender_name"]    = mail.sender;
                this->server.log.write("mail_read", log_data);
            }
        }
        else
        {
            auto&& article = co_await this->server.bulletin.read(ch->world(), request.section, request.article);

            auto flag = BULLETIN_BUTTON_ENABLE::NONE;
            if (article.next)
                flag |= BULLETIN_BUTTON_ENABLE::NEXT;

            if (ch->condition(table::bulletin[article.section].condition))
                flag |= BULLETIN_BUTTON_ENABLE::WRITE;

            if (this->server.lua.open(std::format("scripts/bulletin/{}.lua", article.section), "on_form"))
                flag |= BULLETIN_BUTTON_ENABLE::FORM;

            ch->bulletin.show(article, flag);
        }
    }
    catch (fb::http_error& e)
    {
        fb::logger::warn("bulletin article failed: {}", e.what());
        error = _TEXT(MESSAGE_REQUEST_UNCONFIRMED);
    }
    catch (std::exception& e)
    {
        error = e.what();
    }

    if (error.has_value())
    {
        if (mail)
            ch->mail_box.message(error.value(), false, BULLETIN_MESSAGE_TYPE::READ);
        else
            ch->bulletin.message(error.value(), false, BULLETIN_MESSAGE_TYPE::READ);
    }
}

template <fb::protocol::CLIENT_VERSION V>
async::task<void> bulletin<V>::handle_form(fb::actor::self<character> ch, game_reqs::bulletin<V>& request)
{
    auto lua = this->server.lua.open(std::format("scripts/bulletin/{}.lua", request.section), "on_form");
    if (!lua)
        co_return;

    auto weak = std::weak_ptr<fb::game::character>(ch->shared_from_this_as<fb::game::character>());
    lua->pushobject(*ch);
    auto results = co_await fb::lua::call(std::move(lua), 1);
    if (weak.expired() || results.empty())
        co_return;

    auto fields = std::vector<fb::game::bulletin::field>{};
    for (auto& entry : results.front().json())
    {
        auto row = Json::Value{Json::objectValue};
        for (auto& column : entry[1])
            row[column[0].asString()] = column[1];

        auto single = row.isMember("lines") == false;
        fields.push_back(fb::game::bulletin::field{
            .name    = row["name"].asString(),
            .value   = row["value"].asString(),
            .single  = single,
            .size    = static_cast<uint8_t>(single ? row["size"].asUInt() : row["lines"].asUInt()),
            .newline = row.get("newline", true).asBool(),
        });
    }

    ch->bulletin.form(fields);
}

template <fb::protocol::CLIENT_VERSION V>
async::task<void> bulletin<V>::handle_write(fb::actor::self<character> ch, game_reqs::bulletin<V>& request)
{
    auto error       = std::optional<std::string>{};
    request.title    = fb::model::table::blocked_word->filter(request.title);
    request.contents = fb::model::table::blocked_word->filter(request.contents);
    try
    {
        co_await this->server.bulletin.write(*ch, request.section, request.title, request.contents);
        ch->bulletin.message(_TEXT(MESSAGE_BULLETIN_WRITE), true, BULLETIN_MESSAGE_TYPE::WRITE);

        auto log_data              = Json::Value();
        log_data["character_id"]   = static_cast<Json::Int64>(ch->id);
        log_data["character_name"] = ch->name();
        log_data["section"]        = request.section;
        log_data["title"]          = request.title;
        this->server.log.write("bulletin_write", log_data);
    }
    catch (fb::http_error& e)
    {
        fb::logger::warn("bulletin write failed: {}", e.what());
        error = _TEXT(MESSAGE_REQUEST_UNCONFIRMED);
    }
    catch (std::exception& e)
    {
        error = e.what();
    }

    if (error.has_value())
        ch->bulletin.message(error.value(), false, BULLETIN_MESSAGE_TYPE::WRITE);
}

template <fb::protocol::CLIENT_VERSION V>
async::task<void> bulletin<V>::handle_delete(fb::actor::self<character> ch, game_reqs::bulletin<V>& request)
{
    auto mail  = request.section == 0xFFFF;
    auto error = std::optional<std::string>{};
    try
    {
        if (mail)
        {
            co_await ch->mail_box.remove(request.article);
            ch->mail_box.message(_TEXT(MESSAGE_BULLETIN_SUCCESS_DELETE), true, BULLETIN_MESSAGE_TYPE::DELETE);

            auto log_data              = Json::Value();
            log_data["character_id"]   = static_cast<Json::Int64>(ch->id);
            log_data["character_name"] = ch->name();
            log_data["mail_id"]        = request.article;
            this->server.log.write("mail_delete", log_data);
        }
        else
        {
            co_await this->server.bulletin.remove(*ch, request.section, request.article);
            ch->bulletin.message(_TEXT(MESSAGE_BULLETIN_SUCCESS_DELETE), true, BULLETIN_MESSAGE_TYPE::DELETE);

            auto log_data              = Json::Value();
            log_data["character_id"]   = static_cast<Json::Int64>(ch->id);
            log_data["character_name"] = ch->name();
            log_data["section"]        = request.section;
            log_data["article_id"]     = request.article;
            this->server.log.write("bulletin_delete", log_data);
        }
    }
    catch (fb::http_error& e)
    {
        fb::logger::warn("bulletin delete failed: {}", e.what());
        error = _TEXT(MESSAGE_REQUEST_UNCONFIRMED);
    }
    catch (std::exception& e)
    {
        error = e.what();
    }

    if (error.has_value())
    {
        if (mail)
            ch->mail_box.message(error.value(), false, BULLETIN_MESSAGE_TYPE::DELETE);
        else
            ch->bulletin.message(error.value(), false, BULLETIN_MESSAGE_TYPE::DELETE);
    }
}

template <fb::protocol::CLIENT_VERSION V>
async::task<void> bulletin<V>::handle_mail(fb::actor::self<character> ch, game_reqs::bulletin<V>& request)
{
    auto error = std::optional<std::string>{};
    try
    {
        auto&& summaries = co_await ch->mail_box.list(0xFFFF, fb::model::const_value::mail::COUNT_PER_PAGE);
        auto   flag      = MAIL_BUTTON_ENABLE::NONE;
        if (ch->level() >= fb::model::const_value::mail::REQUIRED_LEVEL)
            flag |= MAIL_BUTTON_ENABLE::NEW;

        ch->mail_box.show(summaries, flag);
    }
    catch (fb::http_error& e)
    {
        fb::logger::warn("mail list failed: {}", e.what());
        error = _TEXT(MESSAGE_REQUEST_UNCONFIRMED);
    }
    catch (std::exception& e)
    {
        error = e.what();
    }

    if (error.has_value())
        ch->message(error.value());
}

template <fb::protocol::CLIENT_VERSION V>
async::task<void> bulletin<V>::handle_send_mail(fb::actor::self<character> ch, game_reqs::bulletin<V>& request)
{
    if (ch->level() < fb::model::const_value::mail::REQUIRED_LEVEL)
    {
        ch->mail_box.message(_TEXT(MESSAGE_BULLETIN_NOT_AUTH), false, BULLETIN_MESSAGE_TYPE::WRITE);
        co_return;
    }

    auto error       = std::optional<std::string>{};
    request.title    = fb::model::table::blocked_word->filter(request.title);
    request.contents = fb::model::table::blocked_word->filter(request.contents);
    try
    {
        co_await ch->mail_box.send(request.user, request.title, request.contents);
        ch->mail_box.message(_TEXT(MESSAGE_MAIL_SENT), true, BULLETIN_MESSAGE_TYPE::WRITE);

        auto log_data             = Json::Value();
        log_data["sender_id"]     = static_cast<Json::Int64>(ch->id);
        log_data["sender_name"]   = ch->name();
        log_data["receiver_name"] = request.user;
        log_data["title"]         = request.title;
        this->server.log.write("mail_write", log_data);
    }
    catch (fb::http_error& e)
    {
        fb::logger::warn("mail send failed: {}", e.what());
        error = _TEXT(MESSAGE_REQUEST_UNCONFIRMED);
    }
    catch (std::exception& e)
    {
        error = e.what();
    }

    if (error.has_value())
        ch->mail_box.message(error.value(), false, BULLETIN_MESSAGE_TYPE::WRITE);
}

template class bulletin<fb::protocol::CLIENT_VERSION::v550>;
template class bulletin<fb::protocol::CLIENT_VERSION::v565>;
template class bulletin<fb::protocol::CLIENT_VERSION::v651>;

} // namespace fb::game::handler::protocol
