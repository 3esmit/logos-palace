#pragma once

#include "palace_delivery.h"

#include <array>
#include <optional>
#include <set>
#include <string>

namespace palace {

inline constexpr std::size_t kMaxSocialPresence = 1792U;
inline constexpr std::array<const char*, 4> kAvatarLayers = {"face", "head", "eyes", "body"};

struct AvatarLayers {
    std::array<std::string, 4> pixels;
    unsigned hidden = 0;

    bool set(const std::string& layer, const std::string& art, bool visible);
    std::string encode() const;
    static bool decode(const std::string& encoded, AvatarLayers& avatar);
};

// The creator signs a public room once. Every visitor can subsequently
// advertise that descriptor without being able to rename or transplant it.
struct CommunityRoom {
    std::string id;
    std::string ownerId;
    std::int64_t keyEpoch = 0;
    std::string name;
    std::string theme;
    std::string signature;

    std::string encode() const;
    std::string invite() const;
    static CommunityRoom fromInvite(const std::string& code, const DeliveryPolicy& scope,
                                    const DeliverySignatureVerifier& verifier);
    bool verified(const DeliveryPolicy& scope, const DeliverySignatureVerifier& verifier) const;
    static CommunityRoom create(const DeliveryPolicy& scope, const std::string& ownerId,
                                std::int64_t keyEpoch, const std::string& name,
                                const std::string& theme, const DeliverySignatureSigner& signer);
    static bool decode(const std::string& descriptor, const DeliveryPolicy& scope, CommunityRoom& room);
};

struct SocialPresence {
    std::string displayName;
    AvatarLayers avatar;
    CommunityRoom room;
    // An absent snapshot preserves legacy incremental wear/remove behavior.
    std::optional<std::set<std::string>> wornProps = std::nullopt;

    std::string encode() const;
    // Parsing alone never authorizes a room. Ingress verifies its signature
    // under the same finalized authority as the enclosing presence.
    static bool decode(const std::string& payload, const DeliveryPolicy& scope, SocialPresence& result);
};

} // namespace palace
