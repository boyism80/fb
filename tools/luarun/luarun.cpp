#ifdef _WIN32
#include <windows.h>
#endif
#include <fb/bot/crew/legs.h>
#include <fb/bot/crew/sheet.h>
#include <atomic>
#include <chrono>
#include <cstdio>
#include <string>
#include <thread>
#include <unordered_map>

static constexpr int                        SAMPLE_DEPTH = 32;
static constexpr int                        SAMPLE_COUNT = 1000;
static std::atomic<bool>                    sample_due   = false;
static std::atomic<bool>                    sample_run   = false;
static std::thread                          sample_timer;
static std::unordered_map<std::string, int> sample_stacks;

static void sample_hook(lua_State* L, lua_Debug*)
{
    if (sample_due.exchange(false) == false)
        return;

    auto      stack = std::string();
    lua_Debug frame;
    for (int level = 0; level < SAMPLE_DEPTH && lua_getstack(L, level, &frame); level++)
    {
        lua_getinfo(L, "Sl", &frame);
        if (level > 0)
            stack += ';';
        stack += frame.short_src;
        stack += ':';
        stack += std::to_string(frame.linedefined);
        if (level == 0)
        {
            stack += '@';
            stack += std::to_string(frame.currentline);
        }
    }
    sample_stacks[stack]++;
}

static int sampling(lua_State* L)
{
    auto interval = (int)luaL_optinteger(L, 1, 1);
    if (sample_run.exchange(true))
        return 0;

    sample_stacks.clear();
    lua_sethook(L, sample_hook, LUA_MASKCOUNT, SAMPLE_COUNT);
    sample_timer = std::thread([interval] {
#ifdef _WIN32
        timeBeginPeriod(1);
#endif
        while (sample_run)
        {
            std::this_thread::sleep_for(std::chrono::milliseconds(interval));
            sample_due = true;
        }
#ifdef _WIN32
        timeEndPeriod(1);
#endif
    });
    return 0;
}

static int sampled(lua_State* L)
{
    if (sample_run.exchange(false))
    {
        sample_timer.join();
        lua_sethook(L, nullptr, 0, 0);
    }
    lua_createtable(L, 0, (int)sample_stacks.size());
    for (auto& [stack, count] : sample_stacks)
    {
        lua_pushinteger(L, count);
        lua_setfield(L, -2, stack.c_str());
    }
    return 1;
}

static int traceback(lua_State* L)
{
    luaL_traceback(L, L, lua_tostring(L, 1), 1);
    return 1;
}

#ifndef _WIN32
namespace windows {

static constexpr auto RANGE = 32768;
static auto           state = uint32_t{1};

static int rand()
{
    state = state * 214013 + 2531011;
    return static_cast<int>(state >> 16) % RANGE;
}

static int random(lua_State* L)
{
    auto fraction = static_cast<double>(rand()) / RANGE;
    if (lua_gettop(L) == 0)
    {
        lua_pushnumber(L, fraction);
        return 1;
    }

    auto low  = lua_gettop(L) == 1 ? lua_Integer{1} : luaL_checkinteger(L, 1);
    auto high = luaL_checkinteger(L, lua_gettop(L) == 1 ? 1 : 2);
    luaL_argcheck(L, low <= high, lua_gettop(L), "interval is empty");
    lua_pushinteger(L, static_cast<lua_Integer>(fraction * (static_cast<double>(high - low) + 1.0)) + low);
    return 1;
}

static int randomseed(lua_State* L)
{
    state = static_cast<uint32_t>(static_cast<lua_Integer>(luaL_checknumber(L, 1)));
    rand();
    return 0;
}

} // namespace windows
#endif

static int hrtime(lua_State* L)
{
    lua_pushnumber(L, std::chrono::duration<lua_Number>(std::chrono::steady_clock::now().time_since_epoch()).count());
    return 1;
}

int main(int argc, char** argv)
{
    if (argc < 2)
    {
        fprintf(stderr, "usage: luarun <script.lua> [args]\n");
        return 2;
    }

    lua_State* L = luaL_newstate();
    luaL_openlibs(L);
#ifndef _WIN32
    lua_getglobal(L, "math");
    lua_pushcfunction(L, windows::random);
    lua_setfield(L, -2, "random");
    lua_pushcfunction(L, windows::randomseed);
    lua_setfield(L, -2, "randomseed");
    lua_pop(L, 1);
#endif

    lua_createtable(L, argc - 2, 1);
    for (int i = 1; i < argc; i++)
    {
        lua_pushstring(L, argv[i]);
        lua_rawseti(L, -2, i - 1);
    }
    lua_setglobal(L, "arg");
    lua_pushcfunction(L, hrtime);
    lua_setglobal(L, "hrtime");
    lua_pushcfunction(L, sampling);
    lua_setglobal(L, "sampling");
    lua_pushcfunction(L, sampled);
    lua_setglobal(L, "sampled");
    lua_getglobal(L, "package");
    lua_getfield(L, -1, "preload");
    lua_pushcfunction(L, fb::bot::crew::engine::builtin_open);
    lua_setfield(L, -2, "crew.engine");
    lua_pushcfunction(L, fb::bot::crew::sheet::builtin_open);
    lua_setfield(L, -2, "crew.sheet");
    lua_pop(L, 2);

    lua_pushcfunction(L, traceback);
    if (luaL_loadfile(L, argv[1]) != LUA_OK || lua_pcall(L, 0, 1, 1) != LUA_OK)
    {
        fprintf(stderr, "%s\n", lua_tostring(L, -1));
        if (sample_run.exchange(false))
            sample_timer.join();
        lua_close(L);
        return 1;
    }

    int code = lua_isinteger(L, -1) ? (int)lua_tointeger(L, -1) : 0;
    if (sample_run.exchange(false))
        sample_timer.join();
    lua_close(L);
    return code;
}
