#ifndef __FB_MODEL_STRING_DECLARE_H__
#define __FB_MODEL_STRING_DECLARE_H__

#include <json/json.h>

#include <functional>
#include <map>
#include <string>

#define DECLARE_STRING_FIELDS                                  \
                                                               \
public:                                                        \
    const std::string                                     key; \
    const std::map<std::string, std::string, std::less<>> texts;

#define DECLARE_STRING_CUSTOM_CONSTRUCTOR                                    \
                                                                             \
public:                                                                      \
    string(const Json::Value& json) :                                        \
        key(fb::model::build<std::string>(json["key"])),                     \
        texts([&json] {                                                      \
            auto result = std::map<std::string, std::string, std::less<>>{}; \
            for (auto i = json.begin(); i != json.end(); ++i)                \
            {                                                                \
                auto name = i.key().asString();                              \
                if (name != "key" && i->isString())                          \
                    result.emplace(name, fb::model::build<std::string>(*i)); \
            }                                                                \
            return result;                                                   \
        }())                                                                 \
    {                                                                        \
    }                                                                        \
    string(const string&) = delete;                                          \
    virtual ~string()     = default;

#endif
