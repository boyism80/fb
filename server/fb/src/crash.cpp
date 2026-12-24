#include <fb/crash.h>

#include <fb/config.h>
#include <fb/encoding.h>
#include <fb/logger.h>

#include <chrono>
#include <csignal>
#include <cstddef>
#include <cstdio>
#include <cstring>
#include <exception>
#include <filesystem>
#include <format>
#include <mutex>
#include <string>

#ifdef _WIN32
#include <dbghelp.h>
#pragma comment(lib, "dbghelp.lib")
#else
#include <cerrno>
#include <cstdint>
#include <execinfo.h>
#include <fcntl.h>
#include <link.h>
#include <unistd.h>

extern "C" const ElfW(Ehdr) __ehdr_start __attribute__((visibility("hidden")));
extern "C" char _end[] __attribute__((visibility("hidden")));
#endif

void fb::crash::write_bytes(const void* data, size_t size)
{
#ifdef _WIN32
    auto written = DWORD{0};
    if (_err != INVALID_HANDLE_VALUE)
        WriteFile(_err, data, static_cast<DWORD>(size), &written, nullptr);

    auto file = _file.load();
    if (file != INVALID_HANDLE_VALUE)
        WriteFile(file, data, static_cast<DWORD>(size), &written, nullptr);
#else
    if (size == 0)
        return;

    ::write(STDERR_FILENO, data, size);
    auto fd = _file_fd.load();
    if (fd >= 0)
        ::write(fd, data, size);
#endif
}

#ifdef _WIN32
void fb::crash::write_dump(EXCEPTION_POINTERS* info)
{
    auto process = GetCurrentProcess();
    auto thread  = GetCurrentThread();
    auto ctx     = CONTEXT{};
    if (info != nullptr && info->ContextRecord != nullptr)
        ctx = *info->ContextRecord;
    else
        RtlCaptureContext(&ctx);

    SymSetOptions(SYMOPT_UNDNAME | SYMOPT_DEFERRED_LOADS | SYMOPT_LOAD_LINES);
    SymInitialize(process, nullptr, TRUE);

    auto frame = STACKFRAME64{};
#ifdef _WIN64
    auto machine           = IMAGE_FILE_MACHINE_AMD64;
    frame.AddrPC.Offset    = ctx.Rip;
    frame.AddrPC.Mode      = AddrModeFlat;
    frame.AddrFrame.Offset = ctx.Rbp;
    frame.AddrFrame.Mode   = AddrModeFlat;
    frame.AddrStack.Offset = ctx.Rsp;
    frame.AddrStack.Mode   = AddrModeFlat;
#else
    auto machine           = IMAGE_FILE_MACHINE_I386;
    frame.AddrPC.Offset    = ctx.Eip;
    frame.AddrPC.Mode      = AddrModeFlat;
    frame.AddrFrame.Offset = ctx.Ebp;
    frame.AddrFrame.Mode   = AddrModeFlat;
    frame.AddrStack.Offset = ctx.Esp;
    frame.AddrStack.Mode   = AddrModeFlat;
#endif

    for (int i = 0; i < 64; i++)
    {
        if (StackWalk64(machine, process, thread, &frame, &ctx, nullptr, SymFunctionTableAccess64, SymGetModuleBase64, nullptr) == FALSE)
            break;

        if (frame.AddrPC.Offset == 0)
            break;

        char                      line[1024];
        alignas(SYMBOL_INFO) char symbol_storage[sizeof(SYMBOL_INFO) + 256];
        auto                      symbol = reinterpret_cast<SYMBOL_INFO*>(symbol_storage);
        std::memset(symbol_storage, 0, sizeof(symbol_storage));
        symbol->SizeOfStruct = sizeof(SYMBOL_INFO);
        symbol->MaxNameLen   = 255;
        auto displacement    = DWORD64{0};
        auto n               = 0;
        if (SymFromAddr(process, frame.AddrPC.Offset, &displacement, symbol))
        {
            auto src         = IMAGEHLP_LINE64{};
            auto line_disp   = DWORD{0};
            src.SizeOfStruct = sizeof(src);
            if (SymGetLineFromAddr64(process, frame.AddrPC.Offset, &line_disp, &src) && src.FileName != nullptr)
            {
                n = std::snprintf(line, sizeof(line), "#%d %s +0x%llx at %s:%lu\n", i, symbol->Name, static_cast<unsigned long long>(displacement), src.FileName, src.LineNumber);
            }
            else
            {
                n = std::snprintf(line,
                                  sizeof(line),
                                  "#%d %s +0x%llx [0x%llx]\n",
                                  i,
                                  symbol->Name,
                                  static_cast<unsigned long long>(displacement),
                                  static_cast<unsigned long long>(frame.AddrPC.Offset));
            }
        }
        else
        {
            n = std::snprintf(line, sizeof(line), "#%d 0x%llx\n", i, static_cast<unsigned long long>(frame.AddrPC.Offset));
        }

        if (n > 0)
        {
            auto size = static_cast<size_t>(n);
            if (size >= sizeof(line))
                size = sizeof(line) - 1;

            write_bytes(line, size);
        }
    }
}

void fb::crash::dump(const char* kind, size_t kind_len, EXCEPTION_POINTERS* info)
{
    write_bytes(_header, _header_len);
    write_bytes(kind, kind_len);
    write_dump(info);
    write_bytes(_end, sizeof(_end) - 1);
    auto file = _file.load();
    if (file != INVALID_HANDLE_VALUE)
        FlushFileBuffers(file);

    if (_err != INVALID_HANDLE_VALUE)
        FlushFileBuffers(_err);
}
#else
void fb::crash::write_dump()
{
    // Runs inside signal handlers: only async-signal-safe calls (no allocation, no in-process symbolizer).
    void* frames[64] = {};
    auto  count      = backtrace(frames, 64);
    if (count <= 0)
        return;

    auto begin  = reinterpret_cast<uintptr_t>(&__ehdr_start);
    auto end    = reinterpret_cast<uintptr_t>(_end);
    auto is_pie = __ehdr_start.e_type == ET_DYN;
    write_bytes("frames:\n", 8);
    for (int i = 0; i < count; i++)
    {
        auto address = reinterpret_cast<uintptr_t>(frames[i]);
        if (address < begin || address >= end)
            continue;

        auto value = address - (i > 0 ? 1 : 0) - (is_pie ? begin : 0);
        char text[20];
        auto pos    = sizeof(text);
        text[--pos] = '\n';
        do
        {
            text[--pos]   = "0123456789abcdef"[value & 0xF];
            value       >>= 4;
        } while (value != 0);

        text[--pos] = 'x';
        text[--pos] = '0';
        write_bytes(text + pos, sizeof(text) - pos);
    }

    write_bytes("raw:\n", 5);
    backtrace_symbols_fd(frames, count, STDERR_FILENO);
    auto fd = _file_fd.load();
    if (fd >= 0)
        backtrace_symbols_fd(frames, count, fd);
}

void fb::crash::dump(const char* kind, size_t kind_len)
{
    write_bytes(_header, _header_len);
    write_bytes(kind, kind_len);
    write_dump();
    write_bytes(_end, sizeof(_end) - 1);
    auto fd = _file_fd.load();
    if (fd >= 0)
        ::fsync(fd);

    ::fsync(STDERR_FILENO);
}
#endif

#ifndef _WIN32
void fb::crash::on_signal(int sig)
{
    if (sig == SIGSEGV)
        dump("signal=SIGSEGV\n", sizeof("signal=SIGSEGV\n") - 1);
    else if (sig == SIGABRT)
        dump("signal=SIGABRT\n", sizeof("signal=SIGABRT\n") - 1);
    else if (sig == SIGBUS)
        dump("signal=SIGBUS\n", sizeof("signal=SIGBUS\n") - 1);
    else if (sig == SIGFPE)
        dump("signal=SIGFPE\n", sizeof("signal=SIGFPE\n") - 1);
    else if (sig == SIGILL)
        dump("signal=SIGILL\n", sizeof("signal=SIGILL\n") - 1);
    else
        dump("signal=unknown\n", sizeof("signal=unknown\n") - 1);

    std::_Exit(128 + sig);
}
#else
LONG WINAPI fb::crash::on_unhandled(EXCEPTION_POINTERS* info)
{
    char kind[64];
    auto code = 0ul;
    if (info != nullptr && info->ExceptionRecord != nullptr)
        code = static_cast<unsigned long>(info->ExceptionRecord->ExceptionCode);

    auto n = std::snprintf(kind, sizeof(kind), "unhandled_exception code=0x%08lX\n", code);
    if (n < 0)
        dump("unhandled_exception\n", sizeof("unhandled_exception\n") - 1, info);
    else
        dump(kind, static_cast<size_t>(n), info);

    return EXCEPTION_CONTINUE_SEARCH;
}

void fb::crash::on_abrt(int)
{
    dump("signal=SIGABRT\n", sizeof("signal=SIGABRT\n") - 1);
    std::_Exit(3);
}

BOOL WINAPI fb::crash::on_console_ctrl(DWORD type)
{
    auto reason = static_cast<const char*>(nullptr);
    if (type == CTRL_CLOSE_EVENT)
        reason = "console window closed";
    else if (type == CTRL_LOGOFF_EVENT)
        reason = "user logoff";
    else if (type == CTRL_SHUTDOWN_EVENT)
        reason = "system shutdown";

    if (reason != nullptr)
    {
        fb::logger::fatal("process terminating: {}", reason);
        fb::logger::flush(std::chrono::seconds(2));
    }

    return FALSE;
}
#endif

void fb::crash::on_terminate()
{
    auto what = std::string{};
    try
    {
        auto e = std::current_exception();
        if (e)
            std::rethrow_exception(e);
    }
    catch (const std::exception& e)
    {
        what = e.what();
    }
    catch (...)
    {
        what = "unknown";
    }

    fb::logger::fatal("terminate: {}", what);
    fb::logger::flush(std::chrono::seconds(1));

    auto kind = std::format("terminate: {}\n", what);
#ifdef _WIN32
    kind = fb::utf8(kind);
#endif
    dump(kind.c_str(), kind.size());
    std::_Exit(1);
}

void fb::crash::open_daily()
{
    auto path = fb::logger::daily_path(_kind);
    if (path == _path)
        return;

#ifdef _WIN32
    auto file = CreateFileA(path.c_str(), FILE_APPEND_DATA, FILE_SHARE_READ | FILE_SHARE_WRITE, nullptr, OPEN_ALWAYS, FILE_ATTRIBUTE_NORMAL, nullptr);
    if (file == INVALID_HANDLE_VALUE)
        return;

    auto old = _file.exchange(file);
    if (_previous_file != INVALID_HANDLE_VALUE)
        CloseHandle(_previous_file);

    _previous_file = old;
#else
    auto fd = ::open(path.c_str(), O_CREAT | O_WRONLY | O_APPEND, 0644);
    if (fd < 0)
        return;

    auto old = _file_fd.exchange(fd);
    if (_previous_fd >= 0)
        ::close(_previous_fd);

    _previous_fd = old;
#endif
    _path = std::move(path);
}

void fb::crash::rotate()
{
    auto lock = std::lock_guard(_rotate_mutex);
    if (_kind.empty())
        return;

    open_daily();
}

std::string fb::crash::build_id()
{
#ifndef _WIN32
    auto base    = reinterpret_cast<const char*>(&__ehdr_start);
    auto headers = reinterpret_cast<const ElfW(Phdr)*>(base + __ehdr_start.e_phoff);
    auto bias    = __ehdr_start.e_type == ET_DYN ? base : nullptr;
    for (int i = 0; i < __ehdr_start.e_phnum; i++)
    {
        if (headers[i].p_type != PT_NOTE)
            continue;

        auto padding = headers[i].p_align == 8 ? size_t{7} : size_t{3};
        auto current = bias + headers[i].p_vaddr;
        auto end     = current + headers[i].p_memsz;
        while (current + sizeof(ElfW(Nhdr)) <= end)
        {
            auto note        = reinterpret_cast<const ElfW(Nhdr)*>(current);
            auto owner       = current + sizeof(ElfW(Nhdr));
            auto description = current + ((sizeof(ElfW(Nhdr)) + note->n_namesz + padding) & ~padding);
            if (note->n_type == NT_GNU_BUILD_ID && note->n_namesz == 4 && std::memcmp(owner, "GNU", 4) == 0)
            {
                auto result = std::string{};
                for (size_t j = 0; j < note->n_descsz; j++)
                {
                    result += std::format("{:02x}", static_cast<unsigned char>(description[j]));
                }

                return result;
            }

            current = description + ((note->n_descsz + padding) & ~padding);
        }
    }
#endif
    return "unknown";
}

void fb::crash::install(const char* service)
{
    static std::once_flag flag;
    std::call_once(flag, [service] {
        auto kind = service != nullptr ? service : "unknown";
        auto name = fb::config<std::string>("name", std::string{kind});
        if (name.empty())
            name = kind;
#ifdef _WIN32
        auto pid = static_cast<unsigned long>(GetCurrentProcessId());
        _err     = GetStdHandle(STD_ERROR_HANDLE);
#else
        auto pid = static_cast<long>(::getpid());
#endif
        try
        {
            std::filesystem::create_directories("logs");
        }
        catch (...)
        { }
        {
            auto lock = std::lock_guard(_rotate_mutex);
            _kind     = kind;
            open_daily();
        }

        auto build  = build_id();
        _header_len = static_cast<size_t>(std::snprintf(_header,
                                                        sizeof(_header),
                                                        "*** FB CRASH ***\nservice=%s name=%s pid=%lu\nbuild=%s\n",
                                                        kind,
                                                        name.c_str(),
                                                        static_cast<unsigned long>(pid),
                                                        build.c_str()));
        if (_header_len >= sizeof(_header))
            _header_len = sizeof(_header) - 1;

#ifndef _WIN32
        // backtrace() loads libgcc and allocates on first use; do it here, not in the signal handler.
        void* warmup[1] = {};
        backtrace(warmup, 1);

        struct sigaction sa{};
        sa.sa_handler = on_signal;
        sigemptyset(&sa.sa_mask);
        sa.sa_flags = SA_RESETHAND;
        sigaction(SIGSEGV, &sa, nullptr);
        sigaction(SIGABRT, &sa, nullptr);
        sigaction(SIGBUS, &sa, nullptr);
        sigaction(SIGFPE, &sa, nullptr);
        sigaction(SIGILL, &sa, nullptr);
#else
        SetUnhandledExceptionFilter(on_unhandled);
        std::signal(SIGABRT, on_abrt);
        SetConsoleCtrlHandler(on_console_ctrl, TRUE);
#endif
        std::set_terminate(on_terminate);
    });
}
