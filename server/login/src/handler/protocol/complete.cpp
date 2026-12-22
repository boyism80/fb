#include <fb/login/handler/protocol/complete.h>

#include <fb/logger.h>
#include <fb/login/exception.h>
#include <fb/model/model.h>

#include <cstdint>
#include <exception>
#include <stdexcept>

using namespace fb::login::handler::protocol;
using namespace fb::model;

namespace internal_reqs = fb::protocol::internal::request;

template <fb::protocol::CLIENT_VERSION V>
complete<V>::complete(fb::login::server& server) :
    fb::handler::protocol<fb::login::server, login_reqs::complete<V>, 1000, 10, true>(server)
{ }

template <fb::protocol::CLIENT_VERSION V>
async::task<bool> complete<V>::handle(fb::socket<fb::login::session>& session, login_reqs::complete<V>& request)
{
    auto fd   = session.fd();
    auto weak = session.weak_from_this_as<fb::socket<fb::login::session>>();

    try
    {
        auto session_data = session.data_ptr();
        if (session_data == nullptr)
            throw std::runtime_error("session is not established");

        if (session_data->pk == -1)
            throw std::exception();

        auto nation = static_cast<NATION>(request.nation);
        if (nation != NATION::GOGURYEO && nation != NATION::BUYEO)
            throw id_exception(_TEXT(MESSAGE_CLIENT_NATION_INVALID));

        auto gender = static_cast<GENDER>(request.gender);
        if (gender != GENDER::MALE && gender != GENDER::FEMALE)
            throw id_exception(_TEXT(MESSAGE_CLIENT_GENDER_INVALID));

        auto divine_beast = static_cast<DIVINE_BEAST>(request.divine_beast);
        if (divine_beast != DIVINE_BEAST::VERMILION_BIRD && divine_beast != DIVINE_BEAST::WHITE_TIGER && divine_beast != DIVINE_BEAST::BLACK_TORTOISE &&
            divine_beast != DIVINE_BEAST::AZURE_DRAGON)
            throw id_exception(_TEXT(MESSAGE_CLIENT_DIVINE_BEAST_INVALID));

        auto world = fb::config<uint32_t>("world");
        auto face  = uint8_t{0};
        if constexpr (V == fb::protocol::CLIENT_VERSION::v651)
            face = request.face;

        auto&& response =
            co_await this->server.http.post("internal",
                                            "/account/make",
                                            internal_reqs::MakeCharacter{world,
                                                                         session_data->pk,
                                                                         request.hair,
                                                                         request.gender,
                                                                         request.nation,
                                                                         request.divine_beast,
                                                                         face,
                                                                         request.nexon_id,
                                                                         session.ip()});

        if (response.nexon_id_refused)
            throw id_exception(_TEXT(MESSAGE_REQUEST_UNCONFIRMED));

        if (response.success == false)
            throw id_exception(_TEXT(MESSAGE_ACCOUNT_ALREADY_EXISTS));

        session.send(response::message(_TEXT(MESSAGE_ACCOUNT_SUCCESS_REGISTER_ACCOUNT), 0x00));
        session_data->pk = -1;
        session_data->name.clear();
        session_data->pending_uid.reset();
        co_return true;
    }
    catch (login_exception& e)
    {
        if (weak.expired() == false)
            session.send(response::message(e.what(), e.type()));
    }
    catch (std::exception& e)
    {
        fb::logger::warn("complete account failed: {}", e.what());
        if (weak.expired() == false)
            session.send(response::message(_TEXT(MESSAGE_REQUEST_UNCONFIRMED), 0x0E));
    }

    co_return true;
}

template class complete<fb::protocol::CLIENT_VERSION::v550>;
template class complete<fb::protocol::CLIENT_VERSION::v565>;
template class complete<fb::protocol::CLIENT_VERSION::v651>;
