#include <fb/bot/builtin/model.h>
#include <fb/bot/builtin/protocol.h>
#include <fb/bot/integration/lua_integration_protocol.h>
#include <fb/bot/integration/protocol_lua.generated.h>
#include <fb/bot/integration/protocol_registry.h>
#include <fb/game/protocol.h>
#include <fb/logger.h>
#include <fb/lua.h>
#include <fb/model/model.h>
#include <fb/protocol/header.h>

#include <cstddef>
#include <cstdint>
#include <exception>
#include <format>
#include <memory>
#include <stdexcept>
#include <string>
#include <string_view>
#include <unordered_map>
#include <unordered_set>
#include <utility>
#include <vector>

namespace fb::bot::integration::lua_protocol {

namespace {

struct request_holder
{
    request_factory factory;
};

struct response_token
{
    const protocol_entry* entry;
};

} // namespace

void register_metatables(lua_State* L)
{
    luaL_newmetatable(L, REQUEST_METATABLE);
    lua_pushcfunction(L, [](lua_State* L) -> int {
        auto* holder = static_cast<request_holder*>(luaL_checkudata(L, 1, REQUEST_METATABLE));
        holder->~request_holder();
        return 0;
    });
    lua_setfield(L, -2, "__gc");
    lua_pop(L, 1);

    luaL_newmetatable(L, RESPONSE_METATABLE);
    lua_pop(L, 1);
}

void register_modules(lua_State* L)
{
    lua_getglobal(L, "package");
    lua_getfield(L, -1, "preload");

    lua_pushcfunction(L, builtin::protocol::builtin_open_response);
    lua_setfield(L, -2, "integration.response");

    lua_pushcfunction(L, builtin::protocol::builtin_open);
    lua_setfield(L, -2, "integration.protocol");

    lua_pushcfunction(L, builtin::model::builtin_open);
    lua_setfield(L, -2, "integration.model");

    lua_pop(L, 2);
}

void register_modules(fb::lua::root& root)
{
    root.preload("integration.response", builtin::protocol::builtin_open_response);
    root.preload("integration.protocol", builtin::protocol::builtin_open);
    root.preload("integration.model", builtin::model::builtin_open);
}

const protocol_entry* to_response_token(lua_State* L, int index)
{
    auto* token = static_cast<response_token*>(luaL_checkudata(L, index, RESPONSE_METATABLE));
    return token->entry;
}

std::shared_ptr<fb::protocol::header> to_request(lua_State* L, int index, fb::protocol::CLIENT_VERSION version)
{
    auto* holder = static_cast<request_holder*>(luaL_checkudata(L, index, REQUEST_METATABLE));
    return holder->factory(version);
}

void push_request(lua_State* L, request_factory factory)
{
    auto* storage = lua_newuserdata(L, sizeof(request_holder));
    new (storage) request_holder{std::move(factory)};
    luaL_getmetatable(L, REQUEST_METATABLE);
    lua_setmetatable(L, -2);
}

void push_response_token(lua_State* L, const protocol_entry* entry)
{
    auto* token  = static_cast<response_token*>(lua_newuserdata(L, sizeof(response_token)));
    token->entry = entry;
    luaL_getmetatable(L, RESPONSE_METATABLE);
    lua_setmetatable(L, -2);
}

int lua_builder_dialog(lua_State* L)
{
    auto context = fb::lua::get(L);
    if (context == nullptr)
        return luaL_error(L, "integration protocol requires active lua context");

    auto& lua = *context;

    namespace game_reqs = fb::protocol::game::request;
    using namespace fb::model::enum_value;
    using dialog_type = fb::game::dialog::type;
    using list_type   = fb::game::dialog::list_type;

    auto type_name = lua.argc() >= 1 && lua.is_nil(1) == false ? std::string(lua.tostring(1)) : std::string{"NORMAL"};
    auto action    = static_cast<uint8_t>(lua.tointeger(2, 0));
    auto message   = lua.argc() >= 3 && lua.is_nil(3) == false ? lua.tostring(3) : std::string{};
    auto index     = static_cast<uint16_t>(lua.tointeger(4, 0));
    auto pursuit   = static_cast<uint16_t>(lua.tointeger(5, 0));
    auto name      = lua.argc() >= 6 && lua.is_nil(6) == false ? lua.tostring(6) : std::string{};
    auto button    = DIALOG_RESULT::NEXT;
    if (lua.argc() >= 7 && lua.is_nil(7) == false)
    {
        button = enum_parse<DIALOG_RESULT>(lua.tostring(7));

        // TEXT dialogs carry the pressed button in the action field.
        if (type_name == "NORMAL" || type_name == "TEXT" || type_name == "TEXT_NO_MSG" ||
            type_name == "NORMAL_NO_MSG" || type_name == "LOOK")
            action = static_cast<uint8_t>(button);
    }

    if (type_name == "NORMAL" || type_name == "TEXT")
    {
        push_request<game_reqs::dialog_list>(L, list_type::TEXT, action, message, index, button);
        return 1;
    }
    else if (type_name == "TEXT_NO_MSG" || type_name == "NORMAL_NO_MSG")
    {
        push_request<game_reqs::dialog_list>(L, list_type::TEXT_NO_MSG, action, message, index, button);
        return 1;
    }
    else if (type_name == "LIST")
    {
        push_request<game_reqs::dialog_list>(L, list_type::LIST, action, message, index, button);
        return 1;
    }
    else if (type_name == "LIST_NO_MSG")
    {
        push_request<game_reqs::dialog_list>(L, list_type::LIST_NO_MSG, action, message, index, button);
        return 1;
    }
    else if (type_name == "INPUT_EX" || type_name == "INPUT_EXT")
    {
        push_request<game_reqs::dialog_list>(L, list_type::INPUT, action, message, index, button);
        return 1;
    }
    else if (type_name == "INPUT_EXT_NO_MSG")
    {
        push_request<game_reqs::dialog_list>(L, list_type::INPUT_NO_MSG, action, message, index, button);
        return 1;
    }
    else if (type_name == "INPUT_PASSWORD")
    {
        push_request<game_reqs::dialog_list>(L, list_type::INPUT_PASSWORD, action, message, index, button);
        return 1;
    }
    else if (type_name == "INPUT_PASSWORD_NO_MSG")
    {
        push_request<game_reqs::dialog_list>(L, list_type::INPUT_PASSWORD_NO_MSG, action, message, index, button);
        return 1;
    }
    else if (type_name == "EMAIL")
    {
        push_request<game_reqs::dialog_list>(L, list_type::EMAIL, action, message, index, button);
        return 1;
    }
    else if (type_name == "LOOK")
    {
        // LOOK ACK uses the same TEXT button layout on the wire.
        push_request<game_reqs::dialog_list>(L, list_type::TEXT, action, message, index, button);
        return 1;
    }
    else if (type_name == "MENU")
    {
        push_request<game_reqs::dialog>(L, dialog_type::MENU, action, message, index, pursuit, name);
        return 1;
    }
    else if (type_name == "MENU_NO_EXT")
    {
        push_request<game_reqs::dialog>(L, dialog_type::MENU_NO_EXT, action, message, index, pursuit, name);
        return 1;
    }
    else if (type_name == "INPUT")
    {
        push_request<game_reqs::dialog>(L, dialog_type::INPUT_NO_EXT, action, message, index, pursuit, name);
        return 1;
    }
    else if (type_name == "INPUT_EXT_2F" || type_name == "INPUT_WITH_EXT")
    {
        push_request<game_reqs::dialog>(L, dialog_type::INPUT, action, message, index, pursuit, name);
        return 1;
    }
    else if (type_name == "SLOT")
    {
        push_request<game_reqs::dialog>(L, dialog_type::SLOT, action, message, index, pursuit, name);
        return 1;
    }
    else if (type_name == "SPELL")
    {
        push_request<game_reqs::dialog>(L, dialog_type::SPELL, action, message, index, pursuit, name);
        return 1;
    }
    else if (type_name == "ITEM")
    {
        push_request<game_reqs::dialog>(L, dialog_type::ITEM, action, message, index, pursuit, name);
        return 1;
    }
    else if (type_name == "PURSUIT")
    {
        push_request<game_reqs::dialog>(L, dialog_type::PURSUIT, action, message, index, pursuit, name);
        return 1;
    }
    else if (type_name == "BUY")
    {
        auto row   = static_cast<uint32_t>(lua.tointeger(8, 0));
        auto count = static_cast<uint8_t>(lua.tointeger(9, 0));
        push_request(L, request_factory([=](fb::protocol::CLIENT_VERSION version) {
                         return fb::protocol::visit_client_version(
                             version,
                             [&]<fb::protocol::CLIENT_VERSION V>() -> std::shared_ptr<fb::protocol::header> {
                                 if constexpr (V == fb::protocol::CLIENT_VERSION::v651)
                                     return std::make_shared<game_reqs::dialog<V>>(dialog_type::BUY,
                                                                                   action,
                                                                                   message,
                                                                                   index,
                                                                                   pursuit,
                                                                                   name,
                                                                                   0,
                                                                                   0,
                                                                                   std::string{},
                                                                                   row,
                                                                                   count);
                                 else
                                     return std::make_shared<game_reqs::dialog<V>>(dialog_type::BUY,
                                                                                   action,
                                                                                   message,
                                                                                   index,
                                                                                   pursuit,
                                                                                   name);
                             });
                     }));

        return 1;
    }
    else
    {
        throw std::runtime_error(std::format("{} is not a valid dialog type", type_name));
    }
}

int lua_builder_trade(lua_State* L)
{
    try
    {
        auto context = fb::lua::get(L);
        if (context == nullptr)
            return luaL_error(L, "integration protocol requires active lua context");

        auto& lua = *context;

        namespace game_reqs = fb::protocol::game::request;
        using trade_state   = game_reqs::trade<fb::protocol::CLIENT_VERSION::v550>::state;

        static const std::unordered_map<std::string_view, trade_state> states = {
            {"REQUEST",    trade_state::REQUEST   },
            {"UP_ITEM",    trade_state::UP_ITEM   },
            {"ITEM_COUNT", trade_state::ITEM_COUNT},
            {"UP_MONEY",   trade_state::UP_MONEY  },
            {"CANCEL",     trade_state::CANCEL    },
            {"LOCK",       trade_state::LOCK      },
        };

        auto action_name = std::string_view(luaL_checkstring(L, 1));
        auto i           = states.find(action_name);
        if (i == states.end())
            return luaL_error(L,
                              "%.*s is not a valid trade action",
                              static_cast<int>(action_name.size()),
                              action_name.data());

        auto oid = static_cast<uint32_t>(luaL_checkinteger(L, 2));

        fb::logger::debug("protocol.trade action={} oid={}", action_name, oid);

        auto index = uint8_t{0};
        auto count = uint16_t{0};
        auto money = uint32_t{0};
        if (lua.argc() >= 3 && lua.is_nil(3) == false)
        {
            if (lua.is_table(3) == false)
                return luaL_error(L, "trade parameter must be a table");

            lua_getfield(L, 3, "index");
            if (lua.is_nil(-1) == false)
                index = static_cast<uint8_t>(lua.tointeger(-1));

            lua.pop(1);

            lua_getfield(L, 3, "count");
            if (lua.is_nil(-1) == false)
                count = static_cast<uint16_t>(lua.tointeger(-1));

            lua.pop(1);

            lua_getfield(L, 3, "money");
            if (lua.is_nil(-1) == false)
                money = static_cast<uint32_t>(lua.tointeger(-1));

            lua.pop(1);
        }

        auto action = static_cast<uint8_t>(i->second);
        push_request(L, request_factory([action, oid, index, count, money](fb::protocol::CLIENT_VERSION version) {
                         return fb::protocol::visit_client_version(
                             version,
                             [&]<fb::protocol::CLIENT_VERSION V>() -> std::shared_ptr<fb::protocol::header> {
                                 using trade_type = game_reqs::trade<V>;
                                 auto parameter =
                                     typename trade_type::params{.index = index, .count = count, .money = money};
                                 return std::make_shared<trade_type>(static_cast<typename trade_type::state>(action),
                                                                     oid,
                                                                     parameter);
                             });
                     }));

        return 1;
    }
    catch (const std::exception& e)
    {
        auto* what = e.what();
        return luaL_error(L, "protocol.trade failed: %s", (what != nullptr && what[0] != '\0') ? what : "unknown");
    }
    catch (...)
    {
        return luaL_error(L, "protocol.trade failed: non-std exception");
    }
}

int lua_builder_move(lua_State* L)
{
    auto context = fb::lua::get(L);
    if (context == nullptr)
        return luaL_error(L, "integration protocol requires active lua context");

    auto& lua = *context;

    namespace game_reqs = fb::protocol::game::request;
    using namespace fb::model::enum_value;

    auto direction       = enum_parse<DIRECTION>(lua.tostring(1));
    auto walk_queue_slot = static_cast<uint32_t>(lua.tointeger(2));

    fb::model::point<uint16_t> position{};
    if (lua.is_table(3))
    {
        lua.rawgeti(3, 1);
        position.x = static_cast<uint16_t>(lua.tointeger(-1));
        lua.pop(1);
        lua.rawgeti(3, 2);
        position.y = static_cast<uint16_t>(lua.tointeger(-1));
        lua.pop(1);
    }
    else
    {
        position.x = static_cast<uint16_t>(lua.tointeger(3));
        position.y = static_cast<uint16_t>(lua.tointeger(4));
    }

    push_request<game_reqs::move>(L, direction, walk_queue_slot, position);
    return 1;
}

void register_manual_builders(lua_State* L)
{
    namespace game_reqs = fb::protocol::game::request;
    using namespace fb::model::enum_value;

    lua_pushcfunction(L, [](lua_State* L) -> int {
        auto context = fb::lua::get(L);
        if (context == nullptr)
            return luaL_error(L, "integration protocol requires active lua context");

        auto& lua   = *context;
        auto  value = static_cast<uint8_t>(lua.tointeger(1));
        push_request<game_reqs::emotion>(L, value);
        return 1;
    });

    lua_setfield(L, -2, "emotion");

    lua_pushcfunction(L, [](lua_State* L) -> int {
        auto context = fb::lua::get(L);
        if (context == nullptr)
            return luaL_error(L, "integration protocol requires active lua context");

        auto& lua     = *context;
        auto  shout   = lua.toboolean(1);
        auto  message = lua.tostring(2);
        push_request<game_reqs::chat>(L, shout, message);
        return 1;
    });

    lua_setfield(L, -2, "chat");

    lua_pushcfunction(L, [](lua_State* L) -> int {
        auto context = fb::lua::get(L);
        if (context == nullptr)
            return luaL_error(L, "integration protocol requires active lua context");

        auto& lua      = *context;
        auto  action   = enum_parse<BULLETIN_ACTION>(lua.tostring(1));
        auto  section  = static_cast<uint16_t>(lua.tointeger(2, 0));
        auto  article  = static_cast<uint16_t>(lua.tointeger(3, 0));
        auto  offset   = static_cast<uint16_t>(lua.tointeger(4, 0));
        auto  title    = lua.argc() >= 5 && lua.is_nil(5) == false ? lua.tostring(5) : std::string{};
        auto  contents = lua.argc() >= 6 && lua.is_nil(6) == false ? lua.tostring(6) : std::string{};
        auto  user     = lua.argc() >= 7 && lua.is_nil(7) == false ? lua.tostring(7) : std::string{};
        push_request<game_reqs::bulletin>(L, action, section, article, offset, title, contents, user);
        return 1;
    });

    lua_setfield(L, -2, "bulletin");

    lua_pushcfunction(L, lua_builder_dialog);
    lua_setfield(L, -2, "dialog");

    lua_pushcfunction(L, [](lua_State* L) -> int {
        auto context = fb::lua::get(L);
        if (context == nullptr)
            return luaL_error(L, "integration protocol requires active lua context");

        auto&      lua   = *context;
        const auto boost = lua.toboolean(1);
        push_request<game_reqs::loot>(L, boost);
        return 1;
    });

    lua_setfield(L, -2, "loot");

    lua_pushcfunction(L, lua_builder_trade);
    lua_setfield(L, -2, "trade");

    lua_pushcfunction(L, lua_builder_move);
    lua_setfield(L, -2, "move");

    lua_pushcfunction(L, [](lua_State* L) -> int {
        auto context = fb::lua::get(L);
        if (context == nullptr)
            return luaL_error(L, "integration protocol requires active lua context");

        auto& lua = *context;
        auto  oid = static_cast<uint32_t>(lua.tointeger(1));
        auto  flag =
            static_cast<uint8_t>(lua.tointeger(2, game_reqs::click<fb::protocol::CLIENT_VERSION::v550>::FLAG_OBJECT));
        push_request<game_reqs::click>(L, oid, flag);
        return 1;
    });

    lua_setfield(L, -2, "click");

    lua_pushcfunction(L, [](lua_State* L) -> int {
        auto context = fb::lua::get(L);
        if (context == nullptr)
            return luaL_error(L, "integration protocol requires active lua context");

        auto& lua = *context;

        if (lua.is_table(1) == false)
            luaL_error(L, "item_combine expects a table of slot indices");

        std::vector<uint8_t> indices;
        for (int i = 1;; ++i)
        {
            lua.rawgeti(1, i);
            if (lua.is_nil(-1))
            {
                lua.pop(1);
                break;
            }

            indices.push_back(static_cast<uint8_t>(lua.tointeger(-1)));
            lua.pop(1);
        }

        push_request<game_reqs::item_combine>(L, indices);
        return 1;
    });

    lua_setfield(L, -2, "item_combine");
}

} // namespace fb::bot::integration::lua_protocol

int fb::bot::builtin::protocol::builtin_open_response(lua_State* L)
{
    using namespace fb::bot::integration;

    lua_newtable(L);
    for (size_t i = 0; i < protocol_registry::entry_count(); ++i)
    {
        auto& entry = protocol_registry::entries()[i];
        if (entry.direction != protocol_direction::response)
            continue;

        lua_protocol::push_response_token(L, &entry);
        lua_setfield(L, -2, entry.name);
    }

    return 1;
}

int fb::bot::builtin::protocol::builtin_open(lua_State* L)
{
    using namespace fb::bot::integration;

    lua_protocol::register_builders(L);
    lua_protocol::register_manual_builders(L);
    return 1;
}
