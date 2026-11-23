#ifndef __SOCKET_H__
#define __SOCKET_H__

#include <async/task.h>
#include <async/task_completion_source.h>
#include <fb/actor/ref.h>
#include <fb/asio_task.h>
#include <fb/async_executor.h>
#include <fb/context.h>
#include <fb/encryption.h>
#include <fb/logger.h>
#include <fb/model/datetime.h>
#include <fb/protocol/header.h>
#include <fb/tcp_socket.h>
#include <fb/thread.h>

#include <boost/asio.hpp>
#include <boost/bind/bind.hpp>
#include <boost/system/error_code.hpp>

#include <array>
#include <atomic>
#include <chrono>
#include <cstddef>
#include <cstdint>
#include <exception>
#include <functional>
#include <memory>
#include <mutex>
#include <stdexcept>
#include <string>
#include <tuple>
#include <type_traits>
#include <unordered_map>

namespace fb {

template <typename T = void*>
class socket : public fb::tcp_socket, public thread_switchable
{
public:
    static constexpr uint32_t MAX_BUFFER_SIZE = 4096;

    // 5.50 and 6.51 clients copy each frame (opcode + sequence + body, at most 40001 bytes) into a fixed receive
    // buffer without a bounds check, so the plain payload (opcode + body) must not exceed 40000 bytes.
    static constexpr size_t MAX_PAYLOAD_SIZE = 40000;

public:
    using handle_read_event = std::function<async::task<void>(fb::socket<T>&, fb::stream&)>;
    using handler_event     = std::function<async::task<void>(fb::socket<T>&)>;

    class rate_limiter
    {
    private:
        struct tracker
        {
            fb::model::datetime last = fb::model::datetime::utc_now(); ///< Last reset time for rate limiting window
            uint32_t            transitions = 0;                       ///< Current number of transitions in the window
        };

        tracker                              _global;   ///< Global TPS tracker for all requests
        std::unordered_map<uint8_t, tracker> _commands; ///< Per-command TPS trackers

    public:
        rate_limiter() = default;

        ~rate_limiter() = default;

        // Delete copy constructor and copy assignment operator
        rate_limiter(const rate_limiter&)             = delete;
        rate_limiter& operator= (const rate_limiter&) = delete;

        // Delete move constructor and move assignment operator
        rate_limiter(rate_limiter&&)             = delete;
        rate_limiter& operator= (rate_limiter&&) = delete;

        bool update(uint32_t limit)
        {
            auto elapsed_time = fb::model::datetime::utc_now() - this->_global.last;
            if (elapsed_time > 1s)
            {
                this->_global.last        = fb::model::datetime::utc_now();
                this->_global.transitions = 0;
            }

            if (++this->_global.transitions > limit)
                return false;

            return true;
        }

        bool update(uint8_t opcode, const std::chrono::steady_clock::duration& duration, uint32_t limit)
        {
            if (!this->_commands.contains(opcode))
                this->_commands[opcode] = tracker{};

            auto& tracker = this->_commands[opcode];

            auto elapsed_time = fb::model::datetime::utc_now() - tracker.last;
            if (elapsed_time > duration)
            {
                tracker.last        = fb::model::datetime::utc_now();
                tracker.transitions = 0;
            }

            if (++tracker.transitions > limit)
                return false;

            return true;
        }
    };

private:
    mutable std::once_flag _fd_once;
    mutable uint32_t       _fd = 0xFFFFFFFF;
    fb::async_executor&    _executor;
    fb::encryption         _encryption;
    handle_read_event      _handle_received;
    handler_event          _handle_closed;
    fb::stream             _stream;
    fb::model::datetime    _last_packet_time;
    std::atomic<bool>      _disconnected = false;

protected:
    std::array<char, MAX_BUFFER_SIZE> _buffer;
    mutable std::mutex                _data_mutex;
    std::shared_ptr<T>                _data;
    std::atomic<T*>                   _data_raw = nullptr;
    fb::actor::ref<T>                 _actor;

public:
    rate_limiter limiter;

public:
    socket(fb::async_executor& executor, const handle_read_event& handle_received, const handler_event& handle_closed) :
        fb::tcp_socket(static_cast<boost::asio::io_context&>(executor)),
        _executor(executor),
        _handle_received(handle_received),
        _handle_closed(handle_closed),
        _last_packet_time(fb::model::datetime::utc_now())
    { }

public:
    socket(fb::async_executor&      executor,
           const fb::encryption&    encryption,
           const handle_read_event& handle_received,
           const handler_event&     handle_closed) :
        fb::tcp_socket(static_cast<boost::asio::io_context&>(executor)),
        _executor(executor),
        _handle_received(handle_received),
        _handle_closed(handle_closed),
        _encryption(encryption),
        _last_packet_time(fb::model::datetime::utc_now())
    { }

public:
    ~socket() = default;

protected:
    virtual bool on_encrypt(fb::stream& out)
    {
        return this->_encryption.encrypt(out) != static_cast<uint32_t>(-1);
    }

protected:
    virtual bool on_wrap(fb::stream& out)
    {
        return this->_encryption.wrap(out) != static_cast<uint32_t>(-1);
    }

public:
    [[nodiscard]] bool prepare_outbound(fb::stream& out, bool encrypt = true, bool wrap = true)
    {
        if (out.size() > MAX_PAYLOAD_SIZE)
        {
            fb::logger::warn("socket::prepare_outbound: drop opcode 0x{:02X}, {} bytes exceeds {}",
                             out[0],
                             out.size(),
                             MAX_PAYLOAD_SIZE);
            return false;
        }

        if (encrypt && this->on_encrypt(out) == false)
            return false;

        if (wrap && this->on_wrap(out) == false)
            return false;

        return true;
    }

public:
    async::task<size_t> send(const fb::stream& stream, bool encrypt = true, bool wrap = true)
    {
        auto promise = std::make_shared<async::task_completion_source<size_t>>();

        if (stream.empty())
        {
            promise->set_value(0);
            return promise->task();
        }

        // Packets buffered earlier in this context already consumed encryption sequences; send them first.
        if (auto* ctx = context::local::try_get(); ctx != nullptr)
            ctx->outbound.flush();

        auto clone = fb::stream(stream);
        if (this->prepare_outbound(clone, encrypt, wrap) == false)
        {
            promise->set_value(0);
            return promise->task();
        }

        auto self = this->template shared_from_this_as<fb::socket<T>>();
        fb::tcp_socket::write(self,
                              std::move(clone),
                              [promise](const boost::system::error_code& ec, size_t transferred) {
                                  if (ec)
                                      promise->set_exception(std::make_exception_ptr(std::runtime_error(ec.message())));
                                  else
                                      promise->set_value(transferred);
                              });

        return promise->task();
    }

    void close()
    {
        auto self = this->weak_from_this().lock();
        if (self == nullptr)
            return;

        fb::tcp_socket::close(std::static_pointer_cast<fb::socket<T>>(self));
    }

public:
    std::string ip() const
    {
        return this->remote_endpoint().address().to_string();
    }

    uint32_t ip_raw() const
    {
        try
        {
            auto addr = this->remote_endpoint().address();
            if (addr.is_v4())
                return addr.to_v4().to_uint();
            else
                return 0;
        }
        catch (...)
        {
            return 0;
        }
    }

    uint16_t port() const
    {
        return this->remote_endpoint().port();
    }

public:
    async::task<size_t> send(const fb::protocol::header& response, bool encrypt = true, bool wrap = true)
    {
        auto stream = fb::stream();
        auto writer = fb::stream_writer<big_endian>(stream);
        response.serialize(writer);
        co_return co_await this->send(stream, encrypt, wrap);
    }

public:
    boost::asio::awaitable<void> recv()
    {
        try
        {
            while (true)
            {
                auto bytes_transferred =
                    co_await this->async_read_some(boost::asio::buffer(this->_buffer), boost::asio::use_awaitable);

                auto writer = fb::stream_writer<big_endian>(this->_stream);
                writer.write(this->_buffer.data(), bytes_transferred);

                co_await fb::async_await_task(this->_handle_received(*this, this->_stream), boost::asio::use_awaitable);
                if (this->is_open() == false)
                    break;
            }
        }
        catch (boost::system::system_error&)
        {
            // Disconnects and shutdown cancellation surface here.
        }
        catch (std::exception& e)
        {
            fb::logger::fatal(e.what());
        }
        catch (...)
        {
            fb::logger::fatal("unknown error in socket::recv");
        }

        try
        {
            // Keep this socket alive across close handling so map erase cannot destroy
            // the object while recv is still suspended in async_await_task.
            auto keep_alive = this->template shared_from_this_as<fb::socket<T>>();
            co_await fb::async_await_task(this->_handle_closed(*this), boost::asio::use_awaitable);
            std::ignore = keep_alive;
        }
        catch (std::exception& e)
        {
            fb::logger::fatal("handle_closed exception: {}", e.what());
        }
        catch (...)
        {
            fb::logger::fatal("handle_closed exception: unknown");
        }
    }

public:
    void data(std::shared_ptr<T> value)
    {
        this->data(std::move(value), fb::actor::ref<T>{});
    }

    void data(std::shared_ptr<T> value, fb::actor::ref<T> actor)
    {
        auto lock    = std::lock_guard(this->_data_mutex);
        this->_data  = std::move(value);
        this->_actor = std::move(actor);
        this->_data_raw.store(this->_data.get());
    }

    fb::actor::ref<T> actor() const
    {
        auto lock = std::lock_guard(this->_data_mutex);
        return this->_actor;
    }

public:
    std::shared_ptr<T> data_ptr() const
    {
        auto lock = std::lock_guard(this->_data_mutex);
        return this->_data;
    }

    // Non-owning; callers off the session thread or across co_await must hold data_ptr() instead.
    T* data() const
    {
        return this->_data_raw.load();
    }

public:
    uint32_t fd() const
    {
        std::call_once(this->_fd_once, [this]() {
            this->_fd = (uint32_t)const_cast<fb::socket<T>*>(this)->native_handle();
        });

        return this->_fd;
    }

public:
    fb::encryption& encryption()
    {
        return this->_encryption;
    }

public:
    void encryption(const fb::encryption& encryption)
    {
        this->_encryption = encryption;
    }

public:
    void encryption(uint8_t enctype, const uint8_t* enckey)
    {
        this->_encryption = fb::encryption(enctype, enckey);
    }

public:
    virtual fb::thread* thread() const override
    {
        if constexpr (std::is_base_of_v<fb::thread_switchable, T>)
        {
            auto data = this->data_ptr();
            if (data != nullptr)
                return data->thread();
            else
                return this->_executor.threads.modular(this->fd());
        }
        else
        {
            return this->_executor.threads.modular(this->fd());
        }
    }

public:
    void update_last_packet_time(const fb::model::datetime& now)
    {
        this->_last_packet_time = now;
    }

public:
    const fb::model::datetime& last_packet_time() const
    {
        return this->_last_packet_time;
    }

public:
    // Returns true only for the first caller so on_disconnected runs once per socket.
    bool mark_disconnected()
    {
        return this->_disconnected.exchange(true) == false;
    }

    bool disconnected() const
    {
        return this->_disconnected.load();
    }
};

} // namespace fb

#endif // !__SOCKET_H__
