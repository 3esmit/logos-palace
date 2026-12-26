#pragma once

#include <cstdint>
#include <optional>
#include <string>

namespace palace {
class PalaceDeliveryIdentity;

struct WhisperAddress {
    std::string recipient;
    std::int64_t epoch = 0;
    std::size_t boxOffset = 0;
};

struct DeliveryPrivateSpeech {
    std::string id, senderId, recipientId, text, context;
    std::int64_t createdAt = 0;
    std::int64_t expiresAt = 0;
};

std::optional<WhisperAddress> parseWhisperAddress(const std::string& payload);
} // namespace palace
