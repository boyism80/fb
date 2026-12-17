#include <stdio.h>
#include <windows.h>
#include <fb/bot/crew/legs.h>
#include <fb/bot/crew/sheet.h>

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
        lua_close(L);
        return 1;
    }

    int code = lua_isinteger(L, -1) ? (int)lua_tointeger(L, -1) : 0;
    lua_close(L);
    return code;
}
