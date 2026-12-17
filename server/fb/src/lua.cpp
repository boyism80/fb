#include <fb/lua.h>

#include <async/awaitable_then.h>
#include <async/propagation.h>
#include <fb/async_executor.h>
#include <fb/cancelled.h>
#include <fb/context.h>
#include <fb/execution_context.h>
#include <fb/logger.h>
#include <fb/thread_container.h>

#include <cstddef>
#include <cstdio>
#include <cstdint>
#include <exception>
#include <filesystem>
#include <format>
#include <fstream>
#include <functional>
#include <iterator>
#include <map>
#include <memory>
#include <optional>
#include <stdexcept>
#include <string>
#include <string_view>
#include <thread>
#include <tuple>
#include <utility>
#include <vector>

using namespace fb::lua;

namespace {

void (*g_script_error_bind)(context&, int) = nullptr;

} // namespace

void fb::lua::set_script_error_bind(void (*fn)(context&, int))
{
    g_script_error_bind = fn;
}

context* fb::lua::get(lua_State* ctx)
{
    if (ctx == nullptr)
        return nullptr;

    ::lua_getfield(ctx, LUA_REGISTRYINDEX, root::REGISTRY_KEY);
    auto root_ptr = static_cast<fb::lua::root*>(::lua_touserdata(ctx, -1));
    ::lua_pop(ctx, 1);

    if (root_ptr == nullptr)
        return nullptr;

    return root_ptr->get(ctx);
}

luable::luable()
{ }

luable::luable(uint32_t id)
{ }

luable::~luable()
{ }

context::context(fb::async_executor& executor, lua_State* ctx, fb::thread& initial_thread) :
    _ctx(ctx),
    executor(executor),
    _initial_thread(initial_thread)
{ }

context::context(fb::async_executor& executor, lua_State* ctx, context& owner) :
    _ctx(ctx),
    executor(executor),
    _initial_thread(owner._initial_thread),
    owner(&owner)
{ }

context& context::pushstring(std::string_view value)
{
    lua_pushstring(*this, std::string(value).c_str());
    return *this;
}

context& context::pushinteger(lua_Integer value)
{
    lua_pushinteger(this->_ctx, value);
    return *this;
}

context& context::pushnumber(lua_Number value)
{
    lua_pushnumber(this->_ctx, value);
    return *this;
}

context& context::pushnil()
{
    lua_pushnil(this->_ctx);
    return *this;
}

context& context::pushboolean(bool value)
{
    lua_pushboolean(this->_ctx, value);
    return *this;
}

context& context::pushuserdata(const luable& value, bool borrowed)
{
    auto& target = const_cast<luable&>(value);
    auto  weak   = borrowed ? std::weak_ptr<luable>{} : target.std::enable_shared_from_this<luable>::weak_from_this();
    auto  pin    = std::shared_ptr<void>{};
    if (weak.expired() && borrowed == false && luable::raw_pin_provider != nullptr)
        pin = luable::raw_pin_provider(value);

    if (weak.expired() && pin != nullptr)
    {
        auto allocated = static_cast<luable::pinned_userdata*>(lua_newuserdata(this->_ctx, sizeof(luable::pinned_userdata)));
        new (allocated) luable::pinned_userdata{&target, std::move(pin)};
    }
    else if (weak.expired())
    {
        auto allocated = static_cast<luable**>(lua_newuserdata(this->_ctx, sizeof(luable*)));
        *allocated     = &target;
    }
    else
    {
        auto allocated = static_cast<std::weak_ptr<luable>*>(lua_newuserdata(this->_ctx, sizeof(std::weak_ptr<luable>)));
        new (allocated) std::weak_ptr<luable>(std::move(weak));
    }

    luaL_getmetatable(this->_ctx, value.metaname().c_str());
    lua_pushcfunction(this->_ctx, luable::builtin_gc);
    lua_setfield(this->_ctx, -2, "__gc");
    lua_setmetatable(this->_ctx, -2);
    return *this;
}

context& context::pushjson(const Json::Value& json)
{
    if (json.isNull())
    {
        this->pushnil();
    }
    else if (json.isBool())
    {
        this->pushboolean(json.asBool());
    }
    else if (json.isInt() || json.isUInt() || json.isInt64() || json.isUInt64())
    {
        this->pushinteger(json.asInt64());
    }
    else if (json.isDouble() || json.isNumeric())
    {
        this->pushnumber(json.asDouble());
    }
    else if (json.isString())
    {
        this->pushstring(json.asString());
    }
    else if (json.isArray())
    {
        this->new_table();
        auto i = 0;
        for (const auto& item : json)
        {
            this->pushinteger(i + 1);
            this->pushjson(item);
            lua_settable(*this, -3);
            i++;
        }
    }
    else if (json.isObject())
    {
        this->new_table();
        for (auto it = json.begin(); it != json.end(); ++it)
        {
            this->pushstring(it.key().asString());
            this->pushjson(*it);
            lua_settable(*this, -3);
        }
    }
    else
    {
        this->pushnil();
    }

    return *this;
}

value value::copy(lua_State* L, int offset)
{
    auto visited = std::unordered_set<const void*>{};
    return value::copy(L, offset, visited, true);
}

value value::copy_data(lua_State* L, int offset)
{
    auto visited = std::unordered_set<const void*>{};
    return value::copy(L, offset, visited, false);
}

value value::copy(lua_State* L, int offset, std::unordered_set<const void*>& visited, bool objects)
{
    auto result = value{};
    offset      = lua_absindex(L, offset);
    switch (lua_type(L, offset))
    {
    case LUA_TNIL:
        break;

    case LUA_TBOOLEAN:
        result._type    = type::BOOLEAN;
        result._boolean = lua_toboolean(L, offset) != 0;
        break;

    case LUA_TNUMBER:
        if (lua_isinteger(L, offset))
        {
            result._type    = type::INTEGER;
            result._integer = lua_tointeger(L, offset);
        }
        else
        {
            result._type   = type::NUMBER;
            result._number = lua_tonumber(L, offset);
        }

        break;

    case LUA_TSTRING:
    {
        auto size    = size_t{0};
        auto data    = lua_tolstring(L, offset, &size);
        result._type = type::STRING;
        result._string.assign(data, size);
        break;
    }

    case LUA_TUSERDATA:
    {
        if (objects == false)
            throw std::runtime_error("lua value copy: objects cannot be stored, store an id or name instead");

        auto is_luable = false;
        if (lua_getmetatable(L, offset) != 0)
        {
            lua_getfield(L, -1, "__gc");
            is_luable = lua_tocfunction(L, -1) == luable::builtin_gc;
            lua_pop(L, 2);
        }

        if (is_luable == false)
        {
            fb::logger::warn("lua value copy: userdata is not an object, copied as nil");
        }
        else if (luable::is_weak_userdata(L, offset))
        {
            result._shared = static_cast<std::weak_ptr<luable>*>(lua_touserdata(L, offset))->lock();
            if (result._shared != nullptr)
                result._type = type::OBJECT;
        }
        else
        {
            result._raw  = luable::raw_userdata(L, offset);
            result._type = type::OBJECT;
        }

        break;
    }

    case LUA_TTABLE:
    {
        auto ptr = lua_topointer(L, offset);
        if (visited.insert(ptr).second == false)
        {
            fb::logger::warn("lua value copy: recursive table, copied as nil");
            break;
        }

        if (lua_checkstack(L, 2) == 0)
        {
            fb::logger::warn("lua value copy: table too deep, copied as nil");
            visited.erase(ptr);
            break;
        }

        result._type = type::TABLE;
        lua_pushnil(L);
        while (lua_next(L, offset) != 0)
        {
            result._keys.push_back(value::copy(L, -2, visited, objects));
            result._values.push_back(value::copy(L, -1, visited, objects));
            lua_pop(L, 1);
        }

        visited.erase(ptr);
        break;
    }

    default:
        fb::logger::warn("lua value copy: {} cannot cross lua states, copied as nil", luaL_typename(L, offset));
        break;
    }

    return result;
}

void value::push(context& ctx) const
{
    switch (this->_type)
    {
    case type::NIL:
        ctx.pushnil();
        break;

    case type::BOOLEAN:
        ctx.pushboolean(this->_boolean);
        break;

    case type::INTEGER:
        ctx.pushinteger(this->_integer);
        break;

    case type::NUMBER:
        ctx.pushnumber(this->_number);
        break;

    case type::STRING:
        lua_pushlstring(ctx, this->_string.data(), this->_string.size());
        break;

    case type::OBJECT:
        if (this->_shared != nullptr)
            ctx.pushuserdata(*this->_shared);
        else
            ctx.pushuserdata(*this->_raw);

        break;

    case type::TABLE:
        ctx.new_table();
        for (auto i = size_t{0}; i < this->_keys.size(); i++)
        {
            if (this->_keys[i]._type == type::NIL)
                continue;

            this->_keys[i].push(ctx);
            this->_values[i].push(ctx);
            lua_rawset(ctx, -3);
        }

        break;
    }
}

bool value::is_false() const
{
    return this->_type == type::BOOLEAN && this->_boolean == false;
}

bool value::is_true() const
{
    return this->_type == type::BOOLEAN && this->_boolean;
}

lua_Integer value::integer() const
{
    return this->_type == type::INTEGER ? this->_integer : 0;
}

value value::of(lua_Number number)
{
    auto result    = value{};
    result._type   = type::NUMBER;
    result._number = number;
    return result;
}

value value::of(const Json::Value& json)
{
    auto result = value{};
    if (json.isBool())
    {
        result._type    = type::BOOLEAN;
        result._boolean = json.asBool();
    }
    else if (json.type() == Json::intValue || json.type() == Json::uintValue)
    {
        result._type    = type::INTEGER;
        result._integer = static_cast<lua_Integer>(json.asInt64());
    }
    else if (json.isNumeric())
    {
        result._type   = type::NUMBER;
        result._number = json.asDouble();
    }
    else if (json.isString())
    {
        result._type   = type::STRING;
        result._string = json.asString();
    }
    else if (json.isArray())
    {
        result._type = type::TABLE;
        for (auto& pair : json)
        {
            result._keys.push_back(value::of(pair[0]));
            result._values.push_back(value::of(pair[1]));
        }
    }
    return result;
}

Json::Value value::json() const
{
    switch (this->_type)
    {
    case type::BOOLEAN:
        return Json::Value{this->_boolean};

    case type::INTEGER:
        return Json::Value{static_cast<Json::Int64>(this->_integer)};

    case type::NUMBER:
        return Json::Value{this->_number};

    case type::STRING:
        return Json::Value{this->_string};

    case type::TABLE:
    {
        auto result = Json::Value{Json::arrayValue};
        for (auto i = size_t{0}; i < this->_keys.size(); i++)
        {
            if (this->_keys[i]._type == type::NIL || this->_values[i]._type == type::NIL || this->_values[i]._type == type::OBJECT)
                continue;

            auto pair = Json::Value{Json::arrayValue};
            pair.append(this->_keys[i].json());
            pair.append(this->_values[i].json());
            result.append(std::move(pair));
        }
        return result;
    }

    default:
        return Json::Value{};
    }
}

std::optional<lua_Number> value::number() const
{
    if (this->_type == type::INTEGER)
        return static_cast<lua_Number>(this->_integer);

    if (this->_type == type::NUMBER)
        return this->_number;

    return std::nullopt;
}

const value* value::find(std::string_view path) const
{
    auto current = this;
    while (current != nullptr && path.empty() == false)
    {
        auto dot  = path.find('.');
        auto key  = path.substr(0, dot);
        path      = dot == std::string_view::npos ? std::string_view{} : path.substr(dot + 1);
        auto next = static_cast<const value*>(nullptr);
        if (current->_type == type::TABLE)
        {
            for (auto i = size_t{0}; i < current->_keys.size(); i++)
            {
                if (current->_keys[i]._type == type::STRING && current->_keys[i]._string == key)
                {
                    next = &current->_values[i];
                    break;
                }
            }
        }
        current = next;
    }
    return current;
}

bool value::operator== (const value& other) const
{
    auto mine   = this->number();
    auto theirs = other.number();
    if (mine.has_value() && theirs.has_value())
        return *mine == *theirs;

    if (this->_type != other._type)
        return false;

    switch (this->_type)
    {
    case type::NIL:
        return true;

    case type::BOOLEAN:
        return this->_boolean == other._boolean;

    case type::STRING:
        return this->_string == other._string;

    case type::OBJECT:
        return this->_raw == other._raw && this->_shared == other._shared;

    case type::TABLE:
    {
        if (this->_keys.size() != other._keys.size())
            return false;

        for (auto i = size_t{0}; i < this->_keys.size(); i++)
        {
            auto found = false;
            for (auto j = size_t{0}; j < other._keys.size(); j++)
            {
                if (this->_keys[i] == other._keys[j])
                {
                    found = this->_values[i] == other._values[j];
                    break;
                }
            }
            if (found == false)
                return false;
        }
        return true;
    }

    default:
        return false;
    }
}

context& context::push(const void* value)
{
    lua_pushlightuserdata(this->_ctx, const_cast<void*>(value));
    return *this;
}

context& context::pop(int offset)
{
    lua_pop(this->_ctx, offset);
    return *this;
}

std::string context::get_type(int offset)
{
    return lua_typename(*this, lua_type(*this, offset));
}

std::string context::metatable(int offset)
{
    lua_getmetatable(*this, offset);
    lua_getfield(*this, -1, "__name");
    auto name = this->tostring(-1);
    lua_pop(*this, 2);

    return name;
}

std::string fb::lua::context::basetable(std::string_view metaname)
{
    luaL_getmetatable(*this, std::string(metaname).c_str());
    lua_getfield(*this, -1, "__parent");

    if (this->is_table(-1) == false)
    {
        lua_pop(*this, 2);
        return std::string{};
    }

    lua_getfield(*this, -1, "__name");
    auto name = this->tostring(-1);
    lua_pop(*this, 3);
    return name;
}

std::string context::tostring(int offset, std::string_view default_value)
{
    if (this->argc() < offset)
        return std::string(default_value);

    if (lua_type(*this, offset) != LUA_TSTRING)
        return std::string(default_value);

    auto x = lua_tostring(*this, offset);
    if (x == nullptr)
        return std::string();

    return x;
}

std::string context::tostring(int offset, const char* field, std::string_view default_value)
{
    if (offset < 1 || this->argc() < offset || lua_type(*this, offset) != LUA_TTABLE)
        return std::string(default_value);

    lua_getfield(*this, offset, field);
    auto value = this->tostring(-1, default_value);
    lua_pop(*this, 1);
    return value;
}

int context::tointeger(int offset, const char* field, int default_value)
{
    if (offset < 1 || this->argc() < offset || lua_type(*this, offset) != LUA_TTABLE)
        return default_value;

    lua_getfield(*this, offset, field);
    auto value = this->tointeger(-1, default_value);
    lua_pop(*this, 1);
    return value;
}

bool context::toboolean(int offset, const char* field, bool default_value)
{
    if (offset < 1 || this->argc() < offset || lua_type(*this, offset) != LUA_TTABLE)
        return default_value;

    lua_getfield(*this, offset, field);
    auto value = this->toboolean(-1, default_value);
    lua_pop(*this, 1);
    return value;
}

int context::tointeger(int offset, int default_value)
{
    if (this->argc() < offset)
        return default_value;
    else if (lua_type(*this, offset) != LUA_TNUMBER)
        return default_value;
    else
        return (int)lua_tointeger(*this, offset);
}

lua_Integer context::tonumber(int offset, lua_Integer default_value)
{
    if (this->argc() < offset)
        return default_value;
    else if (lua_type(*this, offset) != LUA_TNUMBER)
        return default_value;
    else if (lua_isinteger(*this, offset))
        return lua_tointeger(*this, offset);
    else
        return static_cast<lua_Integer>(lua_tonumber(*this, offset));
}

uint64_t context::touint64(int offset, uint64_t default_value)
{
    if (this->argc() < offset)
        return default_value;

    if (lua_type(*this, offset) != LUA_TNUMBER)
        return default_value;

    auto value = lua_tointeger(*this, offset);
    if (value < 0)
        return default_value;

    return static_cast<uint64_t>(value);
}

int64_t context::toint64(int offset, int64_t default_value)
{
    if (this->argc() < offset)
        return default_value;

    if (lua_type(*this, offset) != LUA_TNUMBER)
        return default_value;

    return static_cast<int64_t>(lua_tointeger(*this, offset));
}

bool context::toboolean(int offset, bool default_value)
{
    if (this->argc() < offset)
        return default_value;
    else if (lua_type(*this, offset) != LUA_TBOOLEAN)
        return default_value;
    else
        return lua_toboolean(*this, offset);
}

bool context::is_string(int offset)
{
    return lua_isstring(*this, offset);
}

bool context::is_obj(int offset)
{
    return lua_isuserdata(*this, offset);
}

bool context::is_function(int offset)
{
    if (this->argc() < offset)
        return false;
    else if (lua_type(*this, offset) != LUA_TFUNCTION)
        return false;
    else
        return true;
}

bool context::is_table(int offset)
{
    return lua_istable(*this, offset);
}

bool context::is_number(int offset)
{
    return lua_isnumber(*this, offset);
}

bool context::is_nil(int offset)
{
    return lua_isnil(*this, offset);
}

int context::rawgeti(int offset_t, int offset_e)
{
    return lua_rawgeti(*this, offset_t, offset_e);
}

int context::rawget(int table_index)
{
    return lua_rawget(*this, table_index);
}

void context::rawseti(int offset_t, int offset_e)
{
    lua_rawseti(*this, offset_t, offset_e);
}

void context::settable(int table_index)
{
    lua_settable(*this, table_index);
}

int context::rawlen(int offset_t)
{
    return (int)lua_rawlen(*this, offset_t);
}

void context::remove(int offset)
{
    lua_remove(*this, offset);
}

void context::new_table()
{
    lua_newtable(*this);
}

bool context::next(int offset)
{
    return lua_next(*this, offset) != 0;
}

context::operator lua_State* () const
{
    return this->_ctx;
}

int context::argc()
{
    return lua_gettop(this->_ctx);
}

async::task<bool> context::call(int argc, int* retc)
{
    auto promise   = std::make_shared<async::task_completion_source<bool>>();
    this->_promise = promise;
    this->resume(argc, retc);
    return promise->task();
}

void fb::lua::context::clear_script_path()
{
    this->_script_path.clear();
}

void fb::lua::context::on_error(std::function<void(std::string_view)> handler)
{
    this->_on_error = std::move(handler);
}

void fb::lua::context::clear_on_error()
{
    this->_on_error = nullptr;
}

bool fb::lua::context::report_error(std::string_view message)
{
    auto handler = this->_on_error;
    if (handler == nullptr || message.empty())
        return false;

    try
    {
        handler(message);
    }
    catch (const std::exception& e)
    {
        fb::logger::fatal("lua error handler failed: {}", e.what());
    }
    catch (...)
    {
        fb::logger::fatal("lua error handler failed");
    }

    return true;
}

std::string_view fb::lua::context::script_path() const
{
    return this->_script_path;
}

void fb::lua::context::finish_resume()
{
    this->_running--;
    if (this->_running > 0)
        return;

    if (this->_release_pending == false)
        return;

    this->_release_pending = false;
    this->release();
}

void fb::lua::context::resume(int argc, int* n)
{
    if (this->_promise == nullptr)
        return;

    if (this->owner == nullptr)
    {
        this->reject("this context is not lua thread");
        return;
    }

    if (this->_initial_thread.id() != std::this_thread::get_id())
    {
        this->reject(std::format("lua resume on a foreign thread: {}", this->script_path()));
        return;
    }

    // Fresh coroutine (LUA_OK, not yet started). After a yield the status is LUA_YIELD and the actor is already bound.
    if (lua_status(*this) == LUA_OK)
    {
        // Stack is [function, arg1, ...]. The actor is the first argument (spell/npc/item `me`, mob script mob).
        this->_actor.reset();
        auto index = lua_gettop(*this) - argc + 1;
        if (argc > 0 && this->is_userdata<luable>(index) && luable::is_weak_userdata(*this, index))
            this->_actor = *static_cast<std::weak_ptr<luable>*>(lua_touserdata(*this, index));
    }
    else if (this->_actor.has_value() && this->_actor->expired())
    {
        this->_running++;
        this->reject("script actor is expired");
        this->finish_resume();
        return;
    }

    if (this->_on_error == nullptr && argc > 0 && lua_status(*this) == LUA_OK && g_script_error_bind != nullptr)
        g_script_error_bind(*this, argc);

    this->_running++;
    auto state = lua_resume(*this, nullptr, argc);
    if (state == LUA_YIELD)
    {
        this->finish_resume();
        return;
    }

    if (state != LUA_OK)
    {
        const char* raw     = lua_tostring(*this, -1);
        auto        message = std::format("lua error message : {}", raw != nullptr ? std::string_view{raw} : std::string_view{});
        lua_pop(*this, 1);
        this->fail(std::make_exception_ptr(std::runtime_error(message)), this->script_path());
        this->finish_resume();
    }
    else
    {
        auto promise   = promise_type{this->_promise};
        this->_promise = nullptr;
        if (n != nullptr)
            *n = this->argc();

        if (promise != nullptr)
            promise->set_value(true);

        this->finish_resume();
    }
}

int context::yield(int retc)
{
    return lua_yield(*this, retc);
}

void context::renew()
{
    this->_lease = std::make_shared<char>();
}

void context::release()
{
    if (this->_running > 0)
    {
        this->_release_pending = true;
        return;
    }

    auto root   = static_cast<fb::lua::root*>(this->owner);
    auto status = lua_status(*this);
    if (status == LUA_OK)
        root->release(*this);
    else
        root->revoke(*this);
}

void context::fail(std::exception_ptr error, std::string_view where)
{
    if (this->_promise == nullptr)
        return;

    auto promise   = this->_promise;
    this->_promise = nullptr;
    auto message   = std::optional<std::string>{};
    try
    {
        std::rethrow_exception(error);
    }
    catch (const fb::lua::cancelled&)
    { }
    catch (const fb::cancelled&)
    { }
    catch (const fb::lua::reported_error&)
    { }
    catch (const fb::lua::logged_error& e)
    {
        message = e.what();
    }
    catch (const std::exception& e)
    {
        message = where.empty() ? std::string(e.what()) : std::format("{}: {}", where, e.what());
        fb::logger::fatal("{}", message.value());
    }
    catch (...)
    {
        message = where.empty() ? std::string("lua call failed") : std::format("{}: lua call failed", where);
        fb::logger::fatal("{}", message.value());
    }

    if (message.has_value() == false)
        promise->set_exception(error);
    else if (this->report_error(message.value()))
        promise->set_exception(std::make_exception_ptr(fb::lua::reported_error(message.value())));
    else
        promise->set_exception(std::make_exception_ptr(fb::lua::logged_error(message.value())));
}

void context::reject(std::string_view message)
{
    auto error_text = message.empty() ? std::string("lua call rejected") : std::string(message);
    this->fail(std::make_exception_ptr(std::runtime_error(error_text)));
}

void context::cancel(std::string_view reason)
{
    this->fail(std::make_exception_ptr(fb::lua::cancelled(std::string(reason))));
}

void context::drop(std::string_view message)
{
    this->reject(message);
    this->release();
}

async::task<std::optional<int>>
fb::lua::context::co_builder::run_pipeline(context* lua_ptr, std::weak_ptr<char> lease, std::function<async::task<void>()> yield_fn, std::function<async::task<int>()> resume_fn)
{
    auto& initial = lua_ptr->_initial_thread;

    // Reject only; the owning guard returns the pool slot.
    const auto abort_pipeline = [lua_ptr, &lease](const char* phase, std::exception_ptr error) {
        if (lease.expired() == false)
            lua_ptr->fail(error, phase);
    };

    auto phase = "yield";
    auto error = std::exception_ptr{};
    try
    {
        if (yield_fn)
            co_await yield_fn();

        if (!resume_fn)
            co_return std::nullopt;

        phase = "lua thread switch";
        co_await initial.switching();
        if (lease.expired())
            co_return std::nullopt;

        phase = "resume";
        co_return co_await resume_fn();
    }
    catch (...)
    {
        error = std::current_exception();
    }

    try
    {
        co_await initial.switching();
    }
    catch (...)
    {
        std::rethrow_exception(error);
    }

    abort_pipeline(phase, error);
    std::rethrow_exception(error);
}

fb::lua::context::co_builder::co_builder(context& lua) :
    _lua(lua)
{ }

int fb::lua::context::co_builder::run()
{
    auto       yield_fn   = std::move(this->yield);
    auto       resume_fn  = std::move(this->resume);
    const auto has_resume = static_cast<bool>(resume_fn);

    int  sync_result = 0;
    auto lua_ptr     = &this->_lua;

    auto lease    = std::weak_ptr<char>(this->_lua._lease);
    auto rejected = false;
    auto parent   = execution_context::active();
    auto frame    = parent != nullptr ? parent->fork(nullptr) : execution_context::create();
    frame->home(&this->_lua._initial_thread);

    auto homed = std::optional<async::propagation::scoped_guard>{};
    homed.emplace(execution_context::token(std::move(frame)));
    auto immediate = async::awaitable_then_immediate(run_pipeline(lua_ptr, lease, std::move(yield_fn), std::move(resume_fn)),
                                                     [lua_ptr, lease, &sync_result, &rejected, has_resume](async::awaitable_result<std::optional<int>> result, bool immediate) {
                                                         try
                                                         {
                                                             auto n = result();
                                                             if (has_resume == false)
                                                                 return;

                                                             if (n.has_value() == false)
                                                                 return;

                                                             if (immediate)
                                                                 sync_result = *n;
                                                             else if (lease.expired() == false)
                                                                 lua_ptr->resume(*n);
                                                         }
                                                         catch (...)
                                                         {
                                                             // abort_pipeline already rejected; lua_ptr must not be touched here.
                                                             if (immediate)
                                                                 rejected = true;
                                                         }
                                                     });

    homed.reset();
    if (has_resume == false)
        return lua_ptr->yield(0);

    // A rejected pipeline must not resume the script with the default 0 results; the pool revokes the yielded context.
    if (immediate && rejected == false)
        return sync_result;
    else
        return lua_ptr->yield(0);
}

fb::lua::context::co_builder fb::lua::context::new_co_builder()
{
    return co_builder(*this);
}

root::root(fb::async_executor& executor, fb::thread& thread) :
    context(executor, ::luaL_newstate(), thread)
{
    luaL_openlibs(*this);
    this->_builtin_packages = this->loaded_packages();
    ::lua_pushlightuserdata(*this, this);
    ::lua_setfield(*this, LUA_REGISTRYINDEX, root::REGISTRY_KEY);
}

root::~root()
{
    this->idle.clear();
    this->busy.clear();
    lua_close(*this);
}

context* root::get(lua_State* ctx)
{
    if (ctx == static_cast<lua_State*>(*this))
        return this;

    auto it = this->busy.find(ctx);
    if (it == this->busy.end())
        return nullptr;

    return it->second.get();
}

bool root::has_module(std::string_view path)
{
    auto path_str = std::string(path);
    lua_getfield(*this, LUA_REGISTRYINDEX, MODULES_KEY);
    if (lua_istable(*this, -1) == false)
    {
        lua_pop(*this, 1);
        return false;
    }

    lua_getfield(*this, -1, path_str.c_str());
    auto ok = lua_istable(*this, -1);
    lua_pop(*this, 2);
    return ok;
}

bool root::store_module(lua_State* L, std::string_view path)
{
    if (lua_istable(L, -1) == false)
    {
        lua_pop(L, 1);
        return false;
    }

    auto path_str = std::string(path);
    lua_getfield(L, LUA_REGISTRYINDEX, MODULES_KEY);
    if (lua_istable(L, -1) == false)
    {
        lua_pop(L, 1);
        lua_newtable(L);
        lua_pushvalue(L, -1);
        lua_setfield(L, LUA_REGISTRYINDEX, MODULES_KEY);
    }

    lua_pushvalue(L, -2);
    lua_setfield(L, -2, path_str.c_str());
    lua_pop(L, 2);
    return true;
}

bool root::push_module(lua_State* L, std::string_view path)
{
    auto path_str = std::string(path);
    lua_getfield(L, LUA_REGISTRYINDEX, MODULES_KEY);
    if (lua_istable(L, -1) == false)
    {
        lua_pop(L, 1);
        return false;
    }

    lua_getfield(L, -1, path_str.c_str());
    lua_remove(L, -2);
    if (lua_istable(L, -1) == false)
    {
        lua_pop(L, 1);
        return false;
    }

    return true;
}

bool root::dump(std::string_view path)
{
    if (path.empty())
        return true;

    auto path_str = std::string(path);

    if (auto cached = this->_bytecodes.find(path_str); cached != this->_bytecodes.end())
        return cached->second.empty() == false;

    if (auto status = luaL_loadfile(*this, path_str.c_str()); status != LUA_OK)
    {
        // A missing file is an optional hook, not an error.
        if (status != LUA_ERRFILE)
            fb::logger::warn("cannot load script {}: {}", path_str, lua_tostring(*this, -1));

        lua_pop(*this, 1);
        this->_bytecodes[path_str] = std::vector<char>{};
        return false;
    }

    this->_bytecodes[path_str] = std::vector<char>();

    void*      params[] = {&this->_bytecodes[path_str]};
    const auto callback = [](lua_State* ctx, const void* bytes, size_t size, void* p) {
        auto params    = static_cast<void**>(p);
        auto bytecodes = static_cast<std::vector<char>*>(params[0]);

        for (size_t i = 0; i < size; i++)
        {
            bytecodes->push_back(static_cast<const char*>(bytes)[i]);
        }

        return 0;
    };

    ::lua_dump(*this, callback, params, 1);

    this->_loading++;
    if (lua_pcall(*this, 0, 1, 0) != LUA_OK)
    {
        this->_loading--;
        const char* error = lua_tostring(*this, -1);
        fb::logger::warn("cannot load script {}: {}", path_str, error != nullptr ? error : "");
        lua_pop(*this, 1);
        this->_bytecodes[path_str].clear();
        return false;
    }

    if (this->store_module(*this, path_str) == false)
    {
        this->_loading--;
        fb::logger::warn("cannot load script {}: module must return a table", path_str);
        this->_bytecodes[path_str].clear();
        return false;
    }

    this->_loading--;
    return true;
}

bool root::load_module(lua_State* L, std::string_view path)
{
    auto path_str = std::string(path);

#if defined DEBUG || defined _DEBUG
    const auto outermost = (this->_loading == 0);
    this->_loading++;
    if (outermost)
        this->unload_script_packages();

    auto ok = false;
    if (auto status = luaL_loadfile(L, path_str.c_str()); status != LUA_OK)
    {
        // A missing file is an optional hook, not an error.
        if (status != LUA_ERRFILE)
            fb::logger::warn("cannot load script {}: {}", path_str, lua_tostring(L, -1));

        lua_pop(L, 1);
    }
    else if (lua_pcall(L, 0, 1, 0) != LUA_OK)
    {
        const char* error = lua_tostring(L, -1);
        fb::logger::warn("cannot load script {}: {}", path_str, error != nullptr ? error : "");
        lua_pop(L, 1);
    }
    else if (this->store_module(L, path_str) == false)
    {
        fb::logger::warn("cannot load script {}: module must return a table", path_str);
    }
    else
    {
        ok = true;
    }

    this->_loading--;
    return ok;
#else
    if (auto cached = this->_bytecodes.find(path_str); cached != this->_bytecodes.end())
        return cached->second.empty() == false && this->has_module(path_str);

    return this->dump(path_str);
#endif
}

bool root::validate(std::string_view path, const std::vector<uint8_t>& bytes)
{
    auto chunk = std::format("@{}", path);
    if (luaL_loadbuffer(*this, reinterpret_cast<const char*>(bytes.data()), bytes.size(), chunk.c_str()) != LUA_OK)
    {
        const char* error = lua_tostring(*this, -1);
        fb::logger::warn("invalid script {}: {}", path, error != nullptr ? error : "");
        lua_pop(*this, 1);
        return false;
    }

    auto before = this->loaded_packages();
    auto valid  = lua_pcall(*this, 0, 1, 0) == LUA_OK;
    if (valid == false)
    {
        const char* error = lua_tostring(*this, -1);
        fb::logger::warn("invalid script {}: {}", path, error != nullptr ? error : "");
    }
    else if (lua_istable(*this, -1) == false)
    {
        fb::logger::warn("invalid script {}: module must return a table", path);
        valid = false;
    }

    lua_pop(*this, 1);

    for (const auto& name : this->loaded_packages())
    {
        if (before.contains(name) == false)
            this->unload_package(name);
    }

    return valid;
}

std::unordered_set<std::string> root::loaded_packages()
{
    auto names = std::unordered_set<std::string>{};
    lua_getglobal(*this, "package");
    if (lua_istable(*this, -1) == false)
    {
        lua_pop(*this, 1);
        return names;
    }

    lua_getfield(*this, -1, "loaded");
    if (lua_istable(*this, -1) == false)
    {
        lua_pop(*this, 2);
        return names;
    }

    lua_pushnil(*this);
    while (lua_next(*this, -2) != 0)
    {
        if (lua_type(*this, -2) == LUA_TSTRING)
            names.emplace(lua_tostring(*this, -2));

        lua_pop(*this, 1);
    }

    lua_pop(*this, 2);
    return names;
}

void root::invalidate_all()
{
    this->_bytecodes.clear();

    lua_newtable(*this);
    lua_setfield(*this, LUA_REGISTRYINDEX, MODULES_KEY);

    this->unload_script_packages();
}

void root::invalidate(std::string_view path)
{
    if (path.empty())
        return;

    auto path_str = std::string(path);
    this->_bytecodes.erase(path_str);

    lua_getfield(*this, LUA_REGISTRYINDEX, MODULES_KEY);
    if (lua_istable(*this, -1))
    {
        lua_pushnil(*this);
        lua_setfield(*this, -2, path_str.c_str());
    }

    lua_pop(*this, 1);
}

void root::unload_package(std::string_view module_name)
{
    if (module_name.empty())
        return;

    lua_getglobal(*this, "package");
    if (lua_istable(*this, -1) == false)
    {
        lua_pop(*this, 1);
        return;
    }

    lua_getfield(*this, -1, "loaded");
    if (lua_istable(*this, -1) == false)
    {
        lua_pop(*this, 2);
        return;
    }

    auto name = std::string(module_name);
    lua_pushnil(*this);
    lua_setfield(*this, -2, name.c_str());
    lua_pop(*this, 2);
}

context* root::pop()
{
    if (this->idle.empty() == false)
    {
        auto& ctx = this->idle.begin()->second;
        auto  key = (lua_State*)*ctx;
        this->busy.insert({key, std::move(ctx)});
        this->idle.erase(key);
        return this->busy[key].get();
    }
    else if (this->idle.size() + this->busy.size() < DEFAULT_POOL_SIZE)
    {
        auto ptr = std::make_unique<fb::lua::thread>(this->executor, *this);
        auto key = (lua_State*)*ptr.get();

        if (this->idle.contains(key) || this->busy.contains(key))
        {
            fb::logger::warn("lua context alloc failed: duplicate key idle={} busy={}", this->idle.size(), this->busy.size());
            return nullptr;
        }

        this->busy.insert({key, std::move(ptr)});
        return this->busy[key].get();
    }
    else
    {
        auto holders = std::map<std::string, int>{};
        for (auto& [key, ctx] : this->busy)
        {
            auto path = std::string(ctx->script_path());
            holders[path.empty() ? std::string("<no script>") : path]++;
        }

        auto detail = std::string{};
        for (auto& [path, count] : holders)
        {
            detail += std::format(" {}={}", path, count);
        }

        fb::logger::warn("lua pool exhausted: idle={} busy={} max={} holders:{}", this->idle.size(), this->busy.size(), DEFAULT_POOL_SIZE, detail);
        return nullptr;
    }
}

void root::release(context& ctx)
{
    auto internal_func = [this](context& ctx) {
        if (this->busy.contains(ctx) == false)
            return;

        if (this->idle.contains(ctx))
            return;

        // Status can change while a cross-thread release is queued; a non-OK thread is not
        // reusable, so drop it instead of poisoning the idle pool.
        if (lua_status(ctx) != LUA_OK)
        {
            this->revoke(ctx);
            return;
        }

        lua_settop(ctx, 0);
        ctx.renew();
        ctx.clear_on_error();
        ctx.clear_script_path();

        auto key = (lua_State*)ctx;
        this->idle.insert({key, std::move(this->busy[key])});
        this->busy.erase(key);
    };

    if (this->_initial_thread.id() != std::this_thread::get_id())
    {
        auto builder = this->_initial_thread.new_builder<void>();
        builder.func = [=, &ctx](auto&) -> async::task<void> {
            internal_func(ctx);
            co_return;
        };

        builder.enqueue();
    }
    else
    {
        internal_func(ctx);
    }
}

void root::revoke(context& ctx)
{
    auto internal_func = [this](context& ctx) {
        auto it = this->busy.find(ctx);
        if (it == this->busy.end())
            return;

        ctx.clear_on_error();
        this->busy.erase(it);
    };

    if (this->_initial_thread.id() != std::this_thread::get_id())
    {
        auto builder = this->_initial_thread.new_builder<void>();
        builder.func = [=, &ctx](auto&) -> async::task<void> {
            internal_func(ctx);
            co_return;
        };

        builder.enqueue();
    }
    else
    {
        internal_func(ctx);
    }
}

fb::thread_switch_awaiter fb::lua::context::switching()
{
    return this->_initial_thread.switching();
}

fb::thread& fb::lua::root::initial_thread()
{
    return this->_initial_thread;
}

int fb::lua::root::call_builtin(lua_State* ctx)
{
    auto fn = reinterpret_cast<lua_CFunction>(lua_touserdata(ctx, lua_upvalueindex(1)));

    // luaL_error longjmps, so the message is kept in a buffer without a destructor and raised after the catch.
    char message[512] = {};
    try
    {
        return fn(ctx);
    }
    catch (const std::exception& e)
    {
        std::snprintf(message, sizeof(message), "%s", e.what());
    }
    catch (...)
    {
        std::snprintf(message, sizeof(message), "unknown C++ exception");
    }

    return luaL_error(ctx, "%s", message);
}

void fb::lua::root::push_builtin(lua_CFunction fn)
{
    lua_pushlightuserdata(*this, reinterpret_cast<void*>(fn));
    lua_pushcclosure(*this, fb::lua::root::call_builtin, 1);
}

void fb::lua::root::set_builtins(const luaL_Reg* funcs)
{
    for (auto func = funcs; func->name != nullptr; func++)
    {
        // luable userdata is recognized by this exact __gc function.
        if (std::string_view(func->name) == "__gc")
            lua_pushcfunction(*this, func->func);
        else
            this->push_builtin(func->func);

        lua_setfield(*this, -2, func->name);
    }
}

fb::lua::context_pool::context_pool(fb::async_executor& executor) :
    _executor(executor)
{
    for (auto& [id, thread] : executor.threads)
    {
        this->_roots.insert({id, std::make_unique<root>(executor, *thread)});
    }
}

fb::lua::context_pool::~context_pool()
{
    // std::unique_ptr handles cleanup automatically
}

context* fb::lua::context_pool::new_context()
{
    auto id = std::this_thread::get_id();
    if (this->_roots.contains(id) == false)
    {
        fb::logger::warn("lua context unavailable: calling thread has no lua root");
        return nullptr;
    }

    return this->_roots[id]->pop();
}

context::guard fb::lua::context_pool::open()
{
    return context::guard(this->new_context());
}

context::guard fb::lua::context_pool::open(std::string_view path, std::string_view func)
{
    auto* ctx = this->new_context();
    if (ctx == nullptr)
        return context::guard{};

    if (ctx->load(path) == false || ctx->func(func) == false)
    {
        ctx->release();
        return context::guard{};
    }

    return context::guard{ctx};
}

fb::lua::context::guard::guard(context* ctx) :
    _ctx(ctx)
{ }

fb::lua::context::guard::~guard()
{
    if (this->_ctx != nullptr)
        this->_ctx->drop();
}

fb::lua::context::guard::guard(context::guard&& other) noexcept :
    _ctx(other._ctx)
{
    other._ctx = nullptr;
}

fb::lua::context::guard& fb::lua::context::guard::operator= (context::guard&& other) noexcept
{
    if (this != &other)
    {
        if (this->_ctx != nullptr)
            this->_ctx->drop();

        this->_ctx = other._ctx;
        other._ctx = nullptr;
    }

    return *this;
}

void fb::lua::run_async(context::guard g, int argc)
{
    if (!g)
        return;

    auto detached = async::propagation::scoped_guard{execution_context::detach({})};
    async::awaitable_then(
        [argc](context::guard g) -> async::task<void> {
            // Lua errors are logged in resume; the rest are dialog cancellations.
            try
            {
                std::ignore = co_await g->call(argc);
            }
            catch (...)
            { }
        }(std::move(g)),
        [](async::awaitable_result<void> result) {
            try
            {
                result();
            }
            catch (...)
            { }
        });
}

async::task<std::vector<value>> fb::lua::call(context::guard g, std::weak_ptr<fb::thread_switchable> pivot, int argc)
{
    auto results = std::vector<value>{};
    if (!g)
        co_return results;

    auto& threads = g->executor.threads;
    auto  error   = std::exception_ptr{};
    try
    {
        std::ignore = co_await g->call(argc);
        auto top    = lua_gettop(*g);
        for (auto i = 1; i <= top; i++)
        {
            results.push_back(value::copy(*g, i));
        }
    }
    catch (...)
    {
        error = std::current_exception();
    }

    g = context::guard{};
    co_await threads.follow(std::move(pivot));
    if (error)
        std::rethrow_exception(error);

    co_return results;
}

async::task<void> fb::lua::context_pool::dump(std::string_view path)
{
    auto p = std::string{path};
    for (auto& [_, root] : this->_roots)
    {
        co_await root->switching();
        root->dump(p);
    }
}

std::string fb::lua::context_pool::script_disk_path(std::string_view relative)
{
    auto path = std::string(relative);
    while (!path.empty() && (path.front() == '/' || path.front() == '\\'))
    {
        path.erase(path.begin());
    }

    return std::format("scripts/{}", path);
}

void root::unload_script_packages()
{
    for (const auto& name : this->loaded_packages())
    {
        if (this->_builtin_packages.contains(name) == false)
            this->unload_package(name);
    }
}

async::task<void> fb::lua::context_pool::reload_scripts(const std::vector<std::string>& relative_paths)
{
    auto disk_paths = std::vector<std::string>{};
    disk_paths.reserve(relative_paths.size());
    for (const auto& relative : relative_paths)
    {
        disk_paths.push_back(script_disk_path(relative));
    }

    auto failures = std::vector<std::string>{};
    for (auto& [_, root] : this->_roots)
    {
        co_await root->switching();
        root->invalidate_all();
        for (const auto& disk : disk_paths)
        {
            if (root->dump(disk) == false)
                failures.push_back(disk);
        }
    }

    if (failures.empty() == false)
    {
        auto joined = std::string{};
        for (const auto& failure : failures)
        {
            if (joined.empty() == false)
                joined += ", ";

            joined += failure;
        }

        throw std::runtime_error(std::format("failed to reload scripts: {}", joined));
    }
}

async::task<void> fb::lua::context_pool::patch_scripts(const std::vector<script_file>& files)
{
    if (this->_roots.empty() == false)
    {
        auto& root = this->_roots.begin()->second;
        co_await root->switching();

        auto failures = std::string{};
        for (const auto& file : files)
        {
            auto disk = script_disk_path(file.relative);
            if (root->validate(disk, file.bytes))
                continue;

            if (failures.empty() == false)
                failures += ", ";

            failures += disk;
        }

        if (failures.empty() == false)
            throw std::runtime_error(std::format("invalid scripts: {}", failures));
    }

    auto backups = std::vector<std::pair<std::filesystem::path, std::optional<std::string>>>{};
    try
    {
        for (const auto& file : files)
        {
            auto path = std::filesystem::path(script_disk_path(file.relative));
            {
                auto in = std::ifstream(path, std::ios::binary);
                if (in.is_open())
                    backups.emplace_back(path, std::string(std::istreambuf_iterator<char>(in), {}));
                else
                    backups.emplace_back(path, std::nullopt);
            }

            std::filesystem::create_directories(path.parent_path());
            auto temp  = path;
            temp      += ".tmp";
            {
                auto out = std::ofstream(temp, std::ios::binary | std::ios::trunc);
                out.write(reinterpret_cast<const char*>(file.bytes.data()), static_cast<std::streamsize>(file.bytes.size()));
                if (!out)
                    throw std::runtime_error(std::format("cannot write script: {}", temp.string()));
            }

            std::filesystem::rename(temp, path);
        }
    }
    catch (...)
    {
        for (const auto& [path, bytes] : backups)
        {
            auto temp  = path;
            temp      += ".tmp";
            std::error_code ec;
            std::filesystem::remove(temp, ec);

            if (bytes.has_value())
            {
                auto out = std::ofstream(path, std::ios::binary | std::ios::trunc);
                out.write(bytes->data(), static_cast<std::streamsize>(bytes->size()));
                if (!out)
                    fb::logger::fatal("Script restore failed: {}", path.string());
            }
            else
            {
                std::filesystem::remove(path, ec);
            }
        }

        throw;
    }

    auto relative_paths = std::vector<std::string>{};
    relative_paths.reserve(files.size());
    for (const auto& file : files)
    {
        relative_paths.push_back(file.relative);
    }

    co_await this->reload_scripts(relative_paths);
}

context_pool::base_type::iterator fb::lua::context_pool::begin()
{
    return this->_roots.begin();
}

context_pool::base_type::iterator fb::lua::context_pool::end()
{
    return this->_roots.end();
}

thread::thread(fb::async_executor& executor, context& owner) :
    context(executor, ::lua_newthread(owner), owner),
    ref(luaL_ref(owner, LUA_REGISTRYINDEX))
{
    lua_checkstack(*this, 10000);
}

thread::thread(thread&& ctx) :
    context(ctx.executor, ctx._ctx, *ctx.owner),
    ref(ctx.ref)
{
    lua_checkstack(*this, 10000);
}

thread::~thread()
{
    luaL_unref(this->_ctx, LUA_REGISTRYINDEX, this->ref);
}