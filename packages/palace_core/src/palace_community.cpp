#include "palace_community.h"
#include "palace_sha256.h"
#include "palace_utf8.h"

#include <algorithm>
#include <charconv>
#include <sodium.h>
#include <string_view>

namespace palace {
namespace {

// Unit separator was illegal in legacy display names. It avoids a reserved
// nickname prefix and leaves UTF-8 names, punctuation and spaces intact.
constexpr char sep = '\x1f';
constexpr char invitePrefix[] = "palace-room:";
constexpr int inviteEncoding = sodium_base64_VARIANT_URLSAFE_NO_PADDING;
constexpr char inks[] = "0123456789abcdef";

bool take(std::string_view& input, std::string& field)
{
    const auto end = input.find(sep);
    if (end == input.npos)
        return false;
    field = std::string(input.substr(0, end));
    input.remove_prefix(end + 1);
    return true;
}

bool hex(const std::string& value, std::size_t length)
{
    return value.size() == length && value.find_first_not_of(inks) == value.npos;
}

bool validName(const std::string& name, bool room)
{
    if (name.empty() || name.size() > (room ? 144U : 48U)
        || (room && (name.front() == ' ' || name.back() == ' ')))
        return false;
    std::size_t count = 0;
    std::size_t cursor = 0;
    while (cursor < name.size()) {
        std::uint32_t point;
        if (!decodeUtf8CodePoint(name, cursor, point)
            || point < 32 || (point >= 127 && point < 160)
            || (room && ((point >= 0x2028 && point <= 0x202e)
                         || (point >= 0x2066 && point <= 0x2069) || ++count > 36U)))
            return false;
    }
    return true;
}

bool validRoom(const CommunityRoom& room)
{
    return !room.ownerId.empty() && room.ownerId.size() <= 64U
        && room.ownerId.find_first_not_of(
            "0123456789abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ_-") == std::string::npos
        && room.keyEpoch > 0 && validName(room.name, true)
        && (room.theme == "classic" || room.theme == "dusk" || room.theme == "ocean"
            || room.theme == "forest" || room.theme == "plum");
}

std::string canonical(const DeliveryPolicy& scope, const CommunityRoom& room)
{
    std::string bytes = "logos-palace-community-room/v1";
    auto append = [&](const std::string& value) {
        bytes += std::to_string(value.size()) + ":" + value;
    };
    append(scope.networkId);
    append(scope.palaceId);
    append(scope.roomId);
    append(room.ownerId);
    append(std::to_string(room.keyEpoch));
    append(room.theme);
    append(room.name);
    return bytes;
}

} // namespace

bool AvatarLayers::set(const std::string& layer, const std::string& art, bool visible)
{
    const auto found = std::find(kAvatarLayers.begin(), kAvatarLayers.end(), layer);
    if (found == kAvatarLayers.end() || (!art.empty() && !hex(art, 256)))
        return false;
    const auto index = found - kAvatarLayers.begin();
    pixels[index] = art;
    if (visible || art.empty())
        hidden &= ~(1U << index);
    else
        hidden |= 1U << index;
    return true;
}

std::string AvatarLayers::encode() const
{
    std::string result(1, inks[hidden & 15U]);
    for (const auto& art : pixels)
        result += sep + art;
    return result;
}

bool AvatarLayers::decode(const std::string& encoded, AvatarLayers& avatar)
{
    std::string_view input(encoded);
    std::string mask;
    if (!take(input, mask) || !hex(mask, 1))
        return false;
    AvatarLayers parsed;
    const auto bits = std::string_view(inks).find(mask);
    for (unsigned i = 0; i < kAvatarLayers.size(); ++i) {
        std::string art;
        if (i + 1 == kAvatarLayers.size())
            art = std::string(input);
        else if (!take(input, art))
            return false;
        if (!parsed.set(kAvatarLayers[i], art, !(bits & (1U << i))))
            return false;
    }
    if (parsed.hidden != bits)
        return false;
    avatar = std::move(parsed);
    return true;
}

CommunityRoom CommunityRoom::create(const DeliveryPolicy& scope, const std::string& ownerId,
    std::int64_t keyEpoch, const std::string& name, const std::string& theme,
    const DeliverySignatureSigner& signer)
{
    CommunityRoom room{"", ownerId, keyEpoch, name, theme, ""};
    if (!validRoom(room))
        return {};
    const auto bytes = canonical(scope, room);
    room.id = crypto::sha256Hex(bytes);
    room.signature = signer.sign(bytes);
    return room;
}

std::string CommunityRoom::encode() const
{
    if (id.empty())
        return {};
    return ownerId + sep + std::to_string(keyEpoch) + sep + theme + sep + signature + sep + name;
}

std::string CommunityRoom::invite() const
{
    if (id.empty())
        return {};
    const auto descriptor = encode();
    std::string code(sodium_base64_encoded_len(descriptor.size(), inviteEncoding), '\0');
    sodium_bin2base64(code.data(), code.size(),
        reinterpret_cast<const unsigned char*>(descriptor.data()), descriptor.size(), inviteEncoding);
    code.pop_back(); // trailing NUL
    return invitePrefix + code;
}

CommunityRoom CommunityRoom::fromInvite(const std::string& code, const DeliveryPolicy& scope,
                                         const DeliverySignatureVerifier& verifier)
{
    if (code.size() > 900 || code.rfind(invitePrefix, 0) != 0)
        return {};
    const auto encoded = code.substr(sizeof(invitePrefix) - 1);
    std::array<unsigned char, 640> buffer;
    std::size_t size = 0;
    if (sodium_base642bin(buffer.data(), buffer.size(), encoded.data(), encoded.size(),
            nullptr, &size, nullptr, inviteEncoding) != 0)
        return {};
    CommunityRoom room;
    if (!decode(std::string(reinterpret_cast<const char*>(buffer.data()), size), scope, room)
        || room.invite() != code || !room.verified(scope, verifier))
        return {};
    return room;
}

bool CommunityRoom::decode(const std::string& descriptor, const DeliveryPolicy& scope, CommunityRoom& room)
{
    std::string_view input(descriptor);
    CommunityRoom parsed;
    std::string epoch;
    if (descriptor.size() > 640U || !take(input, parsed.ownerId) || !take(input, epoch)
        || !take(input, parsed.theme) || !take(input, parsed.signature)
        || !hex(parsed.signature, 128))
        return false;
    const auto converted = std::from_chars(epoch.data(), epoch.data() + epoch.size(), parsed.keyEpoch);
    if (converted.ec != std::errc() || std::to_string(parsed.keyEpoch) != epoch)
        return false;
    parsed.name = std::string(input);
    if (!validRoom(parsed))
        return false;
    parsed.id = crypto::sha256Hex(canonical(scope, parsed));
    room = std::move(parsed);
    return true;
}

bool CommunityRoom::verified(const DeliveryPolicy& scope, const DeliverySignatureVerifier& verifier) const
{
    if (!scope.authority || !validRoom(*this) || scope.authority->isUserBanned(ownerId, scope.roomId))
        return false;
    const auto key = scope.authority->deliveryKeyFor(ownerId, keyEpoch);
    const auto bytes = canonical(scope, *this);
    return !key.empty() && id == crypto::sha256Hex(bytes) && verifier.verify(key, bytes, signature);
}

std::string SocialPresence::encode() const
{
    if (wornProps) {
        std::string encoded(1, sep);
        encoded += "LP3" + std::string(1, sep) + displayName + sep;
        for (const auto& prop : *wornProps)
            encoded += prop + sep;
        return encoded + sep + avatar.encode() + sep + room.encode();
    }
    if (room.id.empty() && avatar.pixels == AvatarLayers{}.pixels)
        return displayName;
    return std::string(1, sep) + "LP2" + sep + displayName + sep + avatar.encode() + sep + room.encode();
}

bool SocialPresence::decode(const std::string& payload, const DeliveryPolicy& scope, SocialPresence& result)
{
    if (payload.empty() || payload.size() > kMaxSocialPresence)
        return false;
    SocialPresence parsed;
    if (payload.front() != sep) {
        if (payload.size() > 256U || std::any_of(payload.begin(), payload.end(),
            [](unsigned char c) { return c < 32 || c == 127; }))
            return false;
        parsed.displayName = payload;
    } else {
        std::string_view input(payload);
        input.remove_prefix(1);
        std::string version;
        if (!take(input, version) || (version != "LP2" && version != "LP3")
            || !take(input, parsed.displayName) || !validName(parsed.displayName, false))
            return false;
        if (version == "LP3") {
            parsed.wornProps.emplace();
            std::string prop;
            for (;;) {
                if (!take(input, prop))
                    return false;
                if (prop.empty())
                    break;
                if (prop.size() > 64 || prop.find_first_not_of(
                        "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789_-") != prop.npos
                    || !parsed.wornProps->insert(prop).second)
                    return false;
            }
        }
        const auto avatar = input;
        std::string field;
        for (unsigned i = 0; i <= kAvatarLayers.size(); ++i)
            if (!take(input, field))
                return false;
        if (!AvatarLayers::decode(std::string(avatar.substr(0, avatar.size() - input.size() - 1)), parsed.avatar)
            || (!input.empty() && !CommunityRoom::decode(std::string(input), scope, parsed.room)))
            return false;
    }
    result = std::move(parsed);
    return true;
}

} // namespace palace
