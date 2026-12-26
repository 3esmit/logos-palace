#include "palace_whisper.h"
#include "palace_delivery_identity_store.h"
#include "palace_delivery_session.h"
#include "palace_utf8.h"

#include <sodium.h>
#include <algorithm>
#include <array>
#include <charconv>
#include <limits>
#include <vector>

namespace palace {
namespace {
constexpr std::size_t kMaxText = 280;
constexpr std::size_t kMaxContext = 64;
constexpr std::size_t kBindingSize = crypto_hash_sha256_BYTES;
constexpr std::size_t kBoxOverhead = crypto_box_NONCEBYTES + crypto_box_MACBYTES;
constexpr std::size_t kMaxPlain = kBindingSize + 1 + kMaxContext + kMaxText;

// Secret buffers are wiped on every exit, including errors.
template <std::size_t N> struct Secret {
    std::array<unsigned char, N> bytes { };
    ~Secret() { sodium_memzero(bytes.data(), bytes.size()); }
};

bool boxKeys(const unsigned char* seed, const std::string& peerHex, unsigned char* secret,
    unsigned char* peer)
{
    if (sodium_init() < 0 || peerHex.size() != 2 * crypto_sign_PUBLICKEYBYTES)
        return false;
    std::array<unsigned char, crypto_sign_PUBLICKEYBYTES> edPeer { }, edPublic { };
    Secret<crypto_sign_SECRETKEYBYTES> edSecret;
    return sodium_hex2bin(edPeer.data(), edPeer.size(), peerHex.data(), peerHex.size(), nullptr,
               nullptr, nullptr)
        == 0
        && crypto_sign_seed_keypair(edPublic.data(), edSecret.bytes.data(), seed) == 0
        && crypto_sign_ed25519_sk_to_curve25519(secret, edSecret.bytes.data()) == 0
        && crypto_sign_ed25519_pk_to_curve25519(peer, edPeer.data()) == 0;
}

bool validText(const std::string& text)
{
    if (text.empty() || text.size() > kMaxText)
        return false;
    for (std::size_t cursor = 0; cursor < text.size();) {
        std::uint32_t point;
        if (!decodeUtf8CodePoint(text, cursor, point)
            || point < 0x20 || (point >= 0x7f && point <= 0x9f)
            || (point >= 0x2028 && point <= 0x202e)
            || (point >= 0x2066 && point <= 0x2069))
            return false;
    }
    return true;
}

bool validContext(const std::string& context)
{
    return context.empty() || (context.size() == kMaxContext
        && std::all_of(context.begin(), context.end(), [](char c) {
            return (c >= '0' && c <= '9') || (c >= 'a' && c <= 'f');
        }));
}

// Bind the box to the exact signed header, including its sequence and TTL.
// The routing prefix replaces the ciphertext field to avoid self-reference.
std::string binding(PalaceDeliveryEnvelopeV1 envelope, const std::string& address)
{
    envelope.payload = address;
    const auto header = canonicalDeliveryEnvelope(envelope);
    std::string digest(kBindingSize, 0);
    crypto_hash_sha256(reinterpret_cast<unsigned char*>(digest.data()),
        reinterpret_cast<const unsigned char*>(header.data()), header.size());
    return digest;
}
}

std::optional<WhisperAddress> parseWhisperAddress(const std::string& payload)
{
    const auto at = payload.find('@');
    const auto colon = payload.find(':');
    if (at == std::string::npos || at == 0 || at > 64 || colon == std::string::npos
        || colon <= at + 1 || colon > at + 20)
        return { };
    const auto id = payload.substr(0, at);
    if (!std::all_of(id.begin(), id.end(), [](unsigned char c) {
            return (c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z') || (c >= '0' && c <= '9')
                || c == '_' || c == '-';
        }))
        return { };
    std::int64_t epoch = -1;
    const auto parsed = std::from_chars(payload.data() + at + 1, payload.data() + colon, epoch);
    if (parsed.ec != std::errc() || parsed.ptr != payload.data() + colon || epoch < 0
        || std::to_string(epoch) != payload.substr(at + 1, colon - at - 1))
        return { };
    const auto length = payload.size() - colon - 1;
    if (length % 2 || length < 2 * (kBoxOverhead + kBindingSize + 2)
        || length > 2 * (kBoxOverhead + kMaxPlain)
        || !std::all_of(payload.begin() + colon + 1, payload.end(),
            [](char c) { return (c >= '0' && c <= '9') || (c >= 'a' && c <= 'f'); }))
        return { };
    return WhisperAddress { id, epoch, colon + 1 };
}

std::string PalaceDeliveryIdentity::encryptWhisperBox(
    const std::string& peerKey, const std::string& plaintext) const
{
    Secret<crypto_box_SECRETKEYBYTES> secret;
    std::array<unsigned char, crypto_box_PUBLICKEYBYTES> peer { };
    if (!valid() || plaintext.empty() || plaintext.size() > kMaxPlain
        || !boxKeys(m_privateSeed.data(), peerKey, secret.bytes.data(), peer.data()))
        return { };
    std::vector<unsigned char> box(kBoxOverhead + plaintext.size());
    randombytes_buf(box.data(), crypto_box_NONCEBYTES);
    if (crypto_box_easy(box.data() + crypto_box_NONCEBYTES,
            reinterpret_cast<const unsigned char*>(plaintext.data()), plaintext.size(), box.data(),
            peer.data(), secret.bytes.data())
        != 0)
        return { };
    std::string hex(2 * box.size() + 1, 0);
    sodium_bin2hex(hex.data(), hex.size(), box.data(), box.size());
    hex.pop_back();
    return hex;
}

std::optional<std::string> PalaceDeliveryIdentity::decryptWhisperBox(
    const std::string& peerKey, const std::string& ciphertext) const
{
    Secret<crypto_box_SECRETKEYBYTES> secret;
    std::array<unsigned char, crypto_box_PUBLICKEYBYTES> peer { };
    if (!valid() || ciphertext.size() % 2 || ciphertext.size() <= 2 * kBoxOverhead
        || ciphertext.size() > 2 * (kBoxOverhead + kMaxPlain)
        || !boxKeys(m_privateSeed.data(), peerKey, secret.bytes.data(), peer.data()))
        return { };
    std::vector<unsigned char> box(ciphertext.size() / 2);
    if (sodium_hex2bin(
            box.data(), box.size(), ciphertext.data(), ciphertext.size(), nullptr, nullptr, nullptr)
        != 0)
        return { };
    std::string clear(box.size() - kBoxOverhead, 0);
    if (crypto_box_open_easy(reinterpret_cast<unsigned char*>(clear.data()),
            box.data() + crypto_box_NONCEBYTES, box.size() - crypto_box_NONCEBYTES, box.data(),
            peer.data(), secret.bytes.data())
        != 0)
        return { };
    return clear;
}

DeliverySessionTransition PalaceDeliverySession::publishWhisper(const std::string& requestId,
    const std::string& recipientId, const std::string& text, const std::string& context,
    std::int64_t now, std::int64_t lifetimeSeconds, const PalaceDeliveryIdentity& identity,
    const DeliverySignatureVerifier& verifier)
{
    if (!m_configured || !identity.valid() || identity.accountId() != m_config.senderUserId
        || identity.deliveryKeyEpoch() != m_config.senderKeyEpoch
        || recipientId == identity.accountId() || !validText(text)
        || !validContext(context) || now <= 0 || lifetimeSeconds <= 0
        || lifetimeSeconds > 300
        || now > std::numeric_limits<std::int64_t>::max() - lifetimeSeconds)
        return { false, "invalid-whisper-request", { } };
    const auto person = m_participants.find(recipientId);
    if (person == m_participants.end() || !person->second.present
        || person->second.presenceExpiresAt < now
        || m_authority.isUserBanned(recipientId, m_config.roomId))
        return { false, "whisper-recipient-unavailable", { } };
    const auto epoch = person->second.keyEpoch;
    const auto peerKey = m_authority.deliveryKeyFor(recipientId, epoch);
    if (peerKey.empty()
        || m_authority.deliveryKeyFor(identity.accountId(), identity.deliveryKeyEpoch())
            != identity.publicKey())
        return { false, "whisper-identity-unavailable", { } };
    auto previous = m_egress.sequenceState();
    const auto seq = previous.lastSequence[identity.accountId() + "@"
        + std::to_string(identity.deliveryKeyEpoch())];
    if (seq == std::numeric_limits<std::uint64_t>::max())
        return { false, "sequence-exhausted", { } };
    const std::string address = recipientId + "@" + std::to_string(epoch);
    PalaceDeliveryEnvelopeV1 header { 1, m_config.networkId, m_config.palaceId, m_config.roomId,
        m_config.roomEpoch, DeliveryKind::Whisper, identity.accountId(),
        identity.deliveryKeyEpoch(), seq + 1, now, now + lifetimeSeconds, { }, { } };
    auto clear = binding(header, address);
    clear.push_back(static_cast<char>(context.size()));
    clear.append(context);
    clear.append(text);
    const auto box = identity.encryptWhisperBox(peerKey, clear);
    sodium_memzero(clear.data(), clear.size());
    if (box.empty())
        return { false, "whisper-encryption-failed", { } };
    return publish(requestId, DeliveryKind::Whisper, address + ":" + box, now, lifetimeSeconds,
        identity, verifier);
}

std::vector<DeliveryPrivateSpeech> PalaceDeliverySession::privateInbox(
    const PalaceDeliveryIdentity& identity, std::int64_t now) const
{
    std::vector<DeliveryPrivateSpeech> result;
    if (now <= 0 || !m_configured || !identity.valid()
        || identity.accountId() != m_config.senderUserId
        || identity.deliveryKeyEpoch() != m_config.senderKeyEpoch
        || m_authority.deliveryKeyFor(identity.accountId(), identity.deliveryKeyEpoch())
            != identity.publicKey())
        return result;
    for (const auto& message : m_whispers) {
        auto address = parseWhisperAddress(message.payload);
        if (!address || message.expiresAt < now
            || m_authority.isUserBanned(message.senderUserId, message.roomId)
            || m_authority.isUserBanned(address->recipient, message.roomId))
            continue;
        const bool sent = message.senderUserId == identity.accountId()
            && message.senderKeyEpoch == identity.deliveryKeyEpoch();
        const bool received = address->recipient == identity.accountId()
            && address->epoch == identity.deliveryKeyEpoch();
        if (!sent && !received)
            continue;
        const auto peerKey = sent
            ? m_authority.deliveryKeyFor(address->recipient, address->epoch)
            : m_authority.deliveryKeyFor(message.senderUserId, message.senderKeyEpoch);
        auto clear
            = identity.decryptWhisperBox(peerKey, message.payload.substr(address->boxOffset));
        if (!clear || clear->size() <= kBindingSize + 1
            || clear->compare(0, kBindingSize,
                   binding(message, message.payload.substr(0, address->boxOffset - 1)))
                != 0)
            continue;
        const auto length = static_cast<unsigned char>((*clear)[kBindingSize]);
        if (length > kMaxContext || clear->size() <= kBindingSize + 1 + length)
            continue;
        auto context = clear->substr(kBindingSize + 1, length);
        auto text = clear->substr(kBindingSize + 1 + length);
        sodium_memzero(clear->data(), clear->size());
        if (!validText(text) || !validContext(context))
            continue;
        result.push_back({ message.roomId + "@" + std::to_string(message.roomEpoch) + "/"
                + message.senderUserId + "@" + std::to_string(message.senderKeyEpoch) + ":"
                + std::to_string(message.senderSequence),
            message.senderUserId, address->recipient, std::move(text), std::move(context),
            message.createdAt, message.expiresAt });
    }
    return result;
}
} // namespace palace
