#ifndef __ACTOR_BATCH_H__
#define __ACTOR_BATCH_H__

#include <async/awaitable_resume_t.h>
#include <async/awaitable_then.h>
#include <async/propagation.h>
#include <async/task.h>
#include <async/task_completion_source.h>
#include <fb/actor/ref.h>
#include <fb/execution_context.h>
#include <fb/thread.h>

#include <atomic>
#include <cstddef>
#include <exception>
#include <memory>
#include <mutex>
#include <optional>
#include <stdexcept>
#include <utility>
#include <vector>

namespace fb::actor {

template <typename T, typename F>
using batch_answer = async::awaitable_resume_t<decltype(std::declval<const ref<T>&>().call(std::declval<F>()))>;

using batch_groups = std::vector<std::pair<fb::thread*, std::vector<size_t>>>;

template <typename T>
batch_groups group(const std::vector<ref<T>>& targets)
{
    auto groups = batch_groups{};
    for (auto i = size_t{0}; i < targets.size(); ++i)
    {
        auto executor = targets[i].executor();
        if (executor == nullptr)
            continue;

        auto found = static_cast<std::vector<size_t>*>(nullptr);
        for (auto& entry : groups)
        {
            if (entry.first == executor)
                found = &entry.second;
        }

        if (found == nullptr)
            groups.push_back({executor, {i}});
        else
            found->push_back(i);
    }

    return groups;
}

template <typename T, typename F>
async::task<void> call_group(const std::vector<ref<T>>&                      targets,
                             const std::vector<size_t>&                      indices,
                             F&                                              fn,
                             std::vector<std::optional<batch_answer<T, F>>>& answers)
{
    for (auto i : indices)
    {
        answers[i] = co_await targets[i].call(fn);
    }
}

template <typename T, typename F>
async::task<void> tour(std::shared_ptr<execution_context>              frame,
                       const batch_groups&                             groups,
                       const std::vector<ref<T>>&                      targets,
                       F&                                              fn,
                       std::vector<std::optional<batch_answer<T, F>>>& answers)
{
    for (auto& entry : groups)
    {
        auto child = frame->fork(nullptr);
        child->home(entry.first);
        if (entry.first == fb::thread::current())
        {
            auto started = std::optional<async::task<void>>{};
            {
                auto guard = async::propagation::scoped_guard{execution_context::token(child)};
                started.emplace(call_group(targets, entry.second, fn, answers));
            }

            co_await std::move(started.value());
        }
        else
        {
            co_await entry.first->dispatch(
                [&](fb::thread&) {
                    return call_group(targets, entry.second, fn, answers);
                },
                execution_context::token(child));
        }
    }
}

template <typename T, typename F>
[[nodiscard]] async::task<std::vector<batch_answer<T, F>>> call_all(std::vector<ref<T>> targets, F fn)
{
    struct gathering
    {
        std::atomic<size_t>                 remaining = 0;
        std::mutex                          mutex;
        std::exception_ptr                  error;
        async::task_completion_source<void> done;

        void finish(std::exception_ptr failure)
        {
            if (failure != nullptr)
            {
                auto lock = std::lock_guard(this->mutex);
                if (this->error == nullptr)
                    this->error = failure;
            }

            if (this->remaining.fetch_sub(1) == 1)
                this->done.set_value();
        }
    };

    auto frame = execution_context::active();
    if (frame == nullptr || (frame->actor() == nullptr && frame->home() == nullptr))
        throw std::logic_error("a flow without a home cannot call actors");

    execution_context::checkpoint();
    auto answers = std::vector<std::optional<batch_answer<T, F>>>(targets.size());
    auto groups  = group(targets);
    auto here    = fb::thread::current();
    auto pending = std::make_shared<gathering>();
    for (auto& entry : groups)
    {
        if (entry.first != here)
            ++pending->remaining;
    }

    auto remote = pending->remaining.load();
    for (auto& entry : groups)
    {
        if (entry.first == here)
            continue;

        auto child = frame->fork(nullptr);
        child->home(entry.first);

        auto guard = async::propagation::scoped_guard{async::propagation::token{}};
        async::awaitable_then(entry.first->dispatch(
                                  [&targets, &entry, &fn, &answers](fb::thread&) {
                                      return call_group(targets, entry.second, fn, answers);
                                  },
                                  execution_context::token(child)),
                              [pending](async::awaitable_result<void> result) {
                                  try
                                  {
                                      result();
                                      pending->finish(nullptr);
                                  }
                                  catch (...)
                                  {
                                      pending->finish(std::current_exception());
                                  }
                              });
    }

    auto failure = std::exception_ptr{};
    for (auto& entry : groups)
    {
        if (entry.first != here)
            continue;

        try
        {
            co_await call_group(targets, entry.second, fn, answers);
        }
        catch (...)
        {
            failure = std::current_exception();
        }
    }

    if (remote > 0)
        co_await pending->done.task();

    execution_context::checkpoint();
    if (failure == nullptr)
        failure = pending->error;

    if (failure != nullptr)
        std::rethrow_exception(failure);

    auto result = std::vector<batch_answer<T, F>>{};
    result.reserve(answers.size());
    for (auto& answer : answers)
    {
        result.push_back(std::move(answer).value_or(batch_answer<T, F>{}));
    }

    co_return result;
}

template <typename T, typename F>
[[nodiscard]] async::task<std::vector<batch_answer<T, F>>> call_each(std::vector<ref<T>> targets, F fn)
{
    auto frame = execution_context::active();
    if (frame == nullptr || (frame->actor() == nullptr && frame->home() == nullptr))
        throw std::logic_error("a flow without a home cannot call actors");

    execution_context::checkpoint();
    auto answers = std::vector<std::optional<batch_answer<T, F>>>(targets.size());
    auto groups  = group(targets);
    auto failure = std::exception_ptr{};
    auto done    = async::task_completion_source<void>{};
    {
        auto guard = async::propagation::scoped_guard{async::propagation::token{}};
        async::awaitable_then(tour(frame, groups, targets, fn, answers), [&](async::awaitable_result<void> result) {
            try
            {
                result();
            }
            catch (...)
            {
                failure = std::current_exception();
            }

            done.set_value();
        });
    }

    co_await done.task();
    execution_context::checkpoint();
    if (failure != nullptr)
        std::rethrow_exception(failure);

    auto result = std::vector<batch_answer<T, F>>{};
    result.reserve(answers.size());
    for (auto& answer : answers)
    {
        result.push_back(std::move(answer).value_or(batch_answer<T, F>{}));
    }

    co_return result;
}

} // namespace fb::actor

#endif // !__ACTOR_BATCH_H__
