#include <stdio.h>
#include <windows.h>
#include <fb/bot/crew/legs.h>
#include <fb/bot/crew/sheet.h>
#include <atomic>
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
        timeBeginPeriod(1);
        while (sample_run)
        {
            Sleep(interval);
            sample_due = true;
        }
        timeEndPeriod(1);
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

static int hrtime(lua_State* L)
{
    LARGE_INTEGER frequency, counter;
    QueryPerformanceFrequency(&frequency);
    QueryPerformanceCounter(&counter);
    lua_pushnumber(L, (lua_Number)counter.QuadPart / (lua_Number)frequency.QuadPart);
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
