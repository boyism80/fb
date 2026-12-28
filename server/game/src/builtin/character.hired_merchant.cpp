#include <fb/game/builtin/character.h>

#include <fb/actor/lua.h>
#include <fb/cancelled.h>
#include <fb/game/hired_merchant.h>
#include <fb/game/server.h>
#include <macro.h>

#include <cstdint>
#include <exception>
#include <functional>
#include <memory>
#include <optional>
#include <stdexcept>
#include <string>
#include <tuple>

using namespace fb::game;

namespace {

using handle_type = std::function<async::task<void>(fb::game::character&)>;
using push_type   = std::function<void(fb::lua::context*)>;

// Every function returns an error message or nil, and then what `push` adds.
int run(fb::lua::context* lua, fb::actor::ref<fb::game::character> ch, handle_type handle, push_type push = {})
{
    auto error    = std::make_shared<std::optional<std::string>>();
    auto builder  = lua->new_co_builder(ch);
    builder.yield = [=](fb::game::character& ch) -> async::task<void> {
        try
        {
            co_await handle(ch);
        }
        catch (const fb::cancelled&)
        {
            throw;
        }
        catch (const std::exception& e)
        {
            *error = e.what();
        }
    };

    builder.resume = [=]() -> async::task<int> {
        if (error->has_value())
        {
            lua->pushstring(error->value());
            co_return 1;
        }

        lua->pushnil();
        if (!push)
            co_return 1;

        push(lua);
        co_return 2;
    };

    return builder.run();
}

// The merchant can leave, or the character walk away, while a dialog is open.
hired_merchant& find_merchant(fb::game::character& ch, const fb::actor::ref<fb::game::object>& target)
{
    auto merchant = std::dynamic_pointer_cast<hired_merchant>(target.here());
    if (merchant == nullptr || ch.sight(*merchant) == false)
        throw std::runtime_error(_TEXT(MESSAGE_HIRED_MERCHANT_NOT_FOUND));

    return *merchant;
}

} // namespace

int builtin::character::builtin_hired_merchant_hire(lua_State* L)
{
    auto lua = fb::lua::get(L);
    if (lua == nullptr)
        return 0;

    auto ch = lua->toref<fb::game::character>(1);
    if (ch.expired())
        return 0;

    auto contract = lua->toboolean(2);
    return run(lua, ch, [=](fb::game::character& ch) -> async::task<void> {
        co_await ch.marketplace.hire_merchant(contract);
    });
}

int builtin::character::builtin_hired_merchant_open(lua_State* L)
{
    auto lua = fb::lua::get(L);
    if (lua == nullptr)
        return 0;

    auto ch = lua->toref<fb::game::character>(1);
    if (ch.expired())
        return 0;

    auto target = lua->toref<fb::game::object>(2);
    auto result = std::make_shared<fb::game::marketplace::merchant>();
    auto handle = [=](fb::game::character& ch) -> async::task<void> {
        *result = co_await ch.marketplace.open_merchant(find_merchant(ch, target).id);
    };

    return run(lua, ch, handle, [=](fb::lua::context* lua) {
        lua->new_table();

        lua->pushstring("owner_id");
        lua->pushinteger(result->owner_id);
        lua_settable(*lua, -3);

        lua->pushstring("money");
        lua->pushinteger(result->money);
        lua_settable(*lua, -3);

        lua->pushstring("locked");
        lua->pushboolean(result->locked);
        lua_settable(*lua, -3);

        lua->pushstring("expire_seconds");
        lua->pushinteger(result->expire_seconds);
        lua_settable(*lua, -3);

        lua->pushstring("listings");
        lua->new_table();
        for (size_t i = 0; i < result->listings.size(); i++)
        {
            result->listings[i].to_lua(lua);
            lua_rawseti(*lua, -2, static_cast<lua_Integer>(i + 1));
        }

        lua_settable(*lua, -3);
    });
}

int builtin::character::builtin_hired_merchant_window(lua_State* L)
{
    auto lua = fb::lua::get(L);
    if (lua == nullptr)
        return 0;

    auto ch = lua->toref<fb::game::character>(1);
    if (ch.expired())
        return 0;

    auto target = lua->toref<fb::game::object>(2);
    return run(lua, ch, [=](fb::game::character& ch) -> async::task<void> {
        auto& merchant = find_merchant(ch, target);
        if (merchant.owner_id != ch.id)
            throw std::runtime_error(_TEXT(MESSAGE_MARKETPLACE_NOT_LISTING_OWNER));

        co_await ch.marketplace.show_merchant(merchant.oid(), merchant.id);
    });
}

int builtin::character::builtin_hired_merchant_list(lua_State* L)
{
    auto lua = fb::lua::get(L);
    if (lua == nullptr)
        return 0;

    auto ch = lua->toref<fb::game::character>(1);
    if (ch.expired())
        return 0;

    auto target = lua->toref<fb::game::object>(2);
    auto slot   = static_cast<uint8_t>(lua->tointeger(3) - 1);
    auto model  = static_cast<uint32_t>(lua->tointeger(4));
    auto count  = static_cast<uint16_t>(lua->tointeger(5));
    auto price  = lua->touint64(6);
    return run(lua, ch, [=](fb::game::character& ch) -> async::task<void> {
        std::ignore = co_await ch.marketplace.list(slot, model, count, price, 0, find_merchant(ch, target).id);
    });
}

int builtin::character::builtin_hired_merchant_price(lua_State* L)
{
    auto lua = fb::lua::get(L);
    if (lua == nullptr)
        return 0;

    auto ch = lua->toref<fb::game::character>(1);
    if (ch.expired())
        return 0;

    auto listing_id = lua->touint64(2);
    auto price      = lua->touint64(3);
    return run(lua, ch, [=](fb::game::character& ch) -> async::task<void> {
        co_await ch.marketplace.price_merchant_item(listing_id, price);
    });
}

int builtin::character::builtin_hired_merchant_withdraw(lua_State* L)
{
    auto lua = fb::lua::get(L);
    if (lua == nullptr)
        return 0;

    auto ch = lua->toref<fb::game::character>(1);
    if (ch.expired())
        return 0;

    auto target = lua->toref<fb::game::object>(2);
    auto money  = lua->touint64(3);
    return run(lua, ch, [=](fb::game::character& ch) -> async::task<void> {
        co_await ch.marketplace.withdraw_merchant(find_merchant(ch, target).id, money);
    });
}

int builtin::character::builtin_hired_merchant_dismiss(lua_State* L)
{
    auto lua = fb::lua::get(L);
    if (lua == nullptr)
        return 0;

    auto ch = lua->toref<fb::game::character>(1);
    if (ch.expired())
        return 0;

    auto target = lua->toref<fb::game::object>(2);
    return run(lua, ch, [=](fb::game::character& ch) -> async::task<void> {
        co_await ch.marketplace.dismiss_merchant(find_merchant(ch, target).id);
    });
}
