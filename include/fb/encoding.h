#ifndef __ENCODING_H__
#define __ENCODING_H__

#include <string>
#include <string_view>
#include <utility>

#ifndef _WIN32
#include <iconv.h>
#endif

namespace fb {

std::string  cp949(std::string_view utf8);
std::string  utf8(std::string_view cp949);
std::wstring W(std::string_view m);
std::string  M(const std::wstring& w);
bool         assert_korean(std::string_view cp949, bool completed = true);
size_t       text_length(std::string_view text);
std::string  delirious(std::string_view message);
std::string  url_encode(std::string_view value);

} // namespace fb

#endif