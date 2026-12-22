#ifndef __RANDOM_H__
#define __RANDOM_H__

#include <random>

template <typename T = int>
T random(T min, T max)
{
    static thread_local auto gen = std::mt19937(std::random_device{}());

    auto dist = std::uniform_int_distribution<>(min, max);
    return dist(gen);
}

inline bool bernoulli(double probability)
{
    static thread_local auto gen = std::mt19937(std::random_device{}());

    auto dist = std::bernoulli_distribution(probability);
    return dist(gen);
}

#endif // !__RANDOM_H__