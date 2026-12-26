#pragma once

#include <cstdint>
#include <string>

namespace palace {

inline bool decodeUtf8CodePoint(
    const std::string& value,
    std::size_t& cursor,
    std::uint32_t& codePoint)
{
    if (cursor >= value.size())
        return false;
    const auto first = static_cast<unsigned char>(value[cursor]);
    if (first <= 0x7fU) {
        codePoint = first;
        ++cursor;
        return true;
    }

    std::size_t continuationCount = 0U;
    std::uint32_t minimum = 0U;
    if (first >= 0xc2U && first <= 0xdfU) {
        continuationCount = 1U;
        codePoint = first & 0x1fU;
        minimum = 0x80U;
    } else if (first >= 0xe0U && first <= 0xefU) {
        continuationCount = 2U;
        codePoint = first & 0x0fU;
        minimum = 0x800U;
    } else if (first >= 0xf0U && first <= 0xf4U) {
        continuationCount = 3U;
        codePoint = first & 0x07U;
        minimum = 0x10000U;
    } else {
        return false;
    }
    if (continuationCount > value.size() - cursor - 1U)
        return false;
    for (std::size_t index = 0U; index < continuationCount; ++index) {
        const auto continuation =
            static_cast<unsigned char>(value[cursor + index + 1U]);
        if ((continuation & 0xc0U) != 0x80U)
            return false;
        codePoint = (codePoint << 6U) | (continuation & 0x3fU);
    }
    cursor += continuationCount + 1U;
    return codePoint >= minimum && codePoint <= 0x10ffffU
        && !(codePoint >= 0xd800U && codePoint <= 0xdfffU);
}

} // namespace palace
