#include <logos_test.h>

#include <filesystem>
#include <fstream>
#include <string>
#include <vector>

#include "palace_authority.h"
#include "palace_delivery.h"
#include "palace_delivery_session.h"

namespace {

palace::AuthoritySnapshotV1 authoritySnapshot()
{
    palace::AuthoritySnapshotV1 snapshot;
    snapshot.palaceId = "palace-1";
    snapshot.ownerUserId = "alice";
    snapshot.entryRoomId = "atrium";
    snapshot.users = {
        {"alice", "alice-key", 1},
        {"bob", "bob-key", 2},
        {"carol", "carol-key", 3},
    };
    snapshot.rooms = {
        {"atrium", false, "", 9},
        {"lounge", false, "", 4},
    };
    return snapshot;
}

palace::DeliverySessionConfigV1 sessionConfig()
{
    palace::DeliverySessionConfigV1 config;
    config.networkId = "logos.test";
    config.palaceId = "palace-1";
    config.roomId = "atrium";
    config.roomEpoch = 9;
    config.senderUserId = "carol";
    config.senderKeyEpoch = 3;
    return config;
}

class CanonicalVerifier final : public palace::DeliverySignatureVerifier {
public:
    bool verify(const std::string& publicKey,
                const std::string& canonicalEnvelope,
                const std::string& signature) const override
    {
        return signature == publicKey + ":" + canonicalEnvelope;
    }
};

class CanonicalSigner final : public palace::DeliverySignatureSigner {
public:
    explicit CanonicalSigner(std::string key)
        : m_key(std::move(key))
    {
    }

    std::string publicKey() const override { return m_key; }
    std::string sign(const std::string& canonicalEnvelope) const override
    {
        return m_key + ":" + canonicalEnvelope;
    }

private:
    std::string m_key;
};

palace::PalaceDeliveryEnvelopeV1 envelope(
    const std::string& userId,
    const std::string& key,
    std::int64_t keyEpoch,
    std::uint64_t sequence,
    palace::DeliveryKind kind,
    const std::string& payload,
    std::int64_t createdAt = 1040,
    std::int64_t expiresAt = 1100)
{
    palace::PalaceDeliveryEnvelopeV1 message;
    message.networkId = "logos.test";
    message.palaceId = "palace-1";
    message.roomId = "atrium";
    message.roomEpoch = 9;
    message.kind = kind;
    message.senderUserId = userId;
    message.senderKeyEpoch = keyEpoch;
    message.senderSequence = sequence;
    message.createdAt = createdAt;
    message.expiresAt = expiresAt;
    message.payload = payload;
    message.signature = key + ":" + palace::canonicalDeliveryEnvelope(message);
    return message;
}

palace::PalaceDeliveryEnvelopeV1 roomEnvelope(
    const std::string& roomId,
    std::int64_t roomEpoch,
    const std::string& userId,
    const std::string& key,
    std::int64_t keyEpoch,
    std::uint64_t sequence,
    palace::DeliveryKind kind,
    const std::string& payload)
{
    palace::PalaceDeliveryEnvelopeV1 message = envelope(
        userId, key, keyEpoch, sequence, kind, payload);
    message.roomId = roomId;
    message.roomEpoch = roomEpoch;
    message.signature = key + ":" + palace::canonicalDeliveryEnvelope(message);
    return message;
}

std::vector<std::uint8_t> wire(const palace::PalaceDeliveryEnvelopeV1& message)
{
    const std::string encoded = palace::encodeDeliveryEnvelope(message);
    return std::vector<std::uint8_t>(encoded.begin(), encoded.end());
}

std::string roomTopic()
{
    return palace::deriveRoomTopic("logos.test", "palace-1", "atrium", 9);
}

std::string loungeTopic()
{
    return palace::deriveRoomTopic("logos.test", "palace-1", "lounge", 4);
}

void bringOnline(palace::PalaceDeliverySession& session,
                 const std::string& expectedTopic = roomTopic())
{
    const palace::DeliverySessionTransition begin = session.start();
    LOGOS_ASSERT_TRUE(begin.accepted);
    LOGOS_ASSERT_EQ(begin.commands.size(), static_cast<std::size_t>(1));
    LOGOS_ASSERT_EQ(static_cast<int>(begin.commands.front().kind),
                    static_cast<int>(palace::DeliverySessionCommandKind::RegisterCallbacks));

    const palace::DeliverySessionTransition callbacks =
        session.callbacksRegistered(true);
    LOGOS_ASSERT_TRUE(callbacks.accepted);
    LOGOS_ASSERT_EQ(static_cast<int>(callbacks.commands.front().kind),
                    static_cast<int>(palace::DeliverySessionCommandKind::StartNode));

    LOGOS_ASSERT_TRUE(session.nodeStarted(true).accepted);
    const palace::DeliverySessionTransition connected =
        session.connectionStateChanged(
            palace::DeliveryConnectionState::Connected);
    LOGOS_ASSERT_TRUE(connected.accepted);
    LOGOS_ASSERT_EQ(connected.commands.size(), static_cast<std::size_t>(1));
    LOGOS_ASSERT_EQ(static_cast<int>(connected.commands.front().kind),
                    static_cast<int>(palace::DeliverySessionCommandKind::Subscribe));
    LOGOS_ASSERT_EQ(connected.commands.front().contentTopic, expectedTopic);
    LOGOS_ASSERT_TRUE(session.subscriptionResult(true).accepted);
    LOGOS_ASSERT_EQ(palace::deliverySessionStateName(session.state()),
                    std::string("online"));
}

} // namespace

LOGOS_TEST(delivery_session_orders_callbacks_start_connection_and_subscription) {
    palace::AuthorityProjection authority;
    LOGOS_ASSERT_TRUE(authority.replaceFinalized(authoritySnapshot(), 1000));
    palace::PalaceDeliverySession session(authority);
    palace::DeliverySessionConfigV1 unbound = sessionConfig();
    unbound.senderKeyEpoch = 4;
    LOGOS_ASSERT_FALSE(session.configure(unbound));
    LOGOS_ASSERT_TRUE(session.configure(sessionConfig()));

    const palace::DeliverySessionTransition begin = session.start();
    LOGOS_ASSERT_EQ(begin.commands.size(), static_cast<std::size_t>(1));
    LOGOS_ASSERT_EQ(static_cast<int>(begin.commands.front().kind),
                    static_cast<int>(palace::DeliverySessionCommandKind::RegisterCallbacks));

    const palace::DeliverySessionTransition earlyConnection =
        session.connectionStateChanged(
            palace::DeliveryConnectionState::Connected);
    LOGOS_ASSERT_TRUE(earlyConnection.accepted);
    LOGOS_ASSERT_TRUE(earlyConnection.commands.empty());
    LOGOS_ASSERT_EQ(palace::deliverySessionStateName(session.state()),
                    std::string("awaiting_callbacks"));

    const palace::DeliverySessionTransition callbacks =
        session.callbacksRegistered(true);
    LOGOS_ASSERT_EQ(callbacks.commands.size(), static_cast<std::size_t>(1));
    LOGOS_ASSERT_EQ(static_cast<int>(callbacks.commands.front().kind),
                    static_cast<int>(palace::DeliverySessionCommandKind::StartNode));

    const palace::DeliverySessionTransition started = session.nodeStarted(true);
    LOGOS_ASSERT_EQ(started.commands.size(), static_cast<std::size_t>(1));
    LOGOS_ASSERT_EQ(static_cast<int>(started.commands.front().kind),
                    static_cast<int>(palace::DeliverySessionCommandKind::Subscribe));
    LOGOS_ASSERT_TRUE(session.subscriptionResult(true).accepted);

    session.interrupt(true);
    LOGOS_ASSERT_EQ(palace::deliverySessionStateName(session.state()),
                    std::string("recovering"));
    session.interrupt(false);
    LOGOS_ASSERT_EQ(palace::deliverySessionStateName(session.state()),
                    std::string("offline"));
}

LOGOS_TEST(delivery_session_maps_signed_sends_to_bounded_correlated_outbox) {
    palace::AuthorityProjection authority;
    LOGOS_ASSERT_TRUE(authority.replaceFinalized(authoritySnapshot(), 1000));
    palace::DeliverySessionConfigV1 config = sessionConfig();
    config.maxOutboxEntries = 1;
    palace::PalaceDeliverySession session(authority);
    LOGOS_ASSERT_TRUE(session.configure(config));
    bringOnline(session);

    CanonicalVerifier verifier;
    CanonicalSigner signer("carol-key");
    const palace::DeliverySessionTransition published = session.publish(
        "request-1", palace::DeliveryKind::Speech, "hello", 1050, 30,
        signer, verifier);
    LOGOS_ASSERT_TRUE(published.accepted);
    LOGOS_ASSERT_EQ(published.commands.size(), static_cast<std::size_t>(1));
    LOGOS_ASSERT_EQ(published.commands.front().requestId,
                    std::string("request-1"));
    const palace::DeliveryEnvelopeDecode decoded =
        palace::decodeDeliveryEnvelope(std::string(
            published.commands.front().payload.begin(),
            published.commands.front().payload.end()));
    LOGOS_ASSERT_TRUE(decoded.accepted);
    LOGOS_ASSERT_EQ(decoded.envelope.senderSequence,
                    static_cast<std::uint64_t>(1));
    LOGOS_ASSERT_EQ(decoded.envelope.signature,
                    std::string("carol-key:")
                        + palace::canonicalDeliveryEnvelope(decoded.envelope));

    LOGOS_ASSERT_FALSE(session.messageSent("unknown"));
    LOGOS_ASSERT_FALSE(session.messagePropagated("unknown"));
    LOGOS_ASSERT_FALSE(session.messageError("unknown", 1051));
    LOGOS_ASSERT_TRUE(session.messagePropagated("request-1"));
    LOGOS_ASSERT_FALSE(session.outboxStatus("request-1").found);
    LOGOS_ASSERT_FALSE(session.messageError("request-1", 1051));
    LOGOS_ASSERT_TRUE(session.eligibleOutboxCommands(1051).empty());
    LOGOS_ASSERT_FALSE(session.messageSent("request-1"));
    LOGOS_ASSERT_FALSE(session.messagePropagated("request-1"));

    const palace::DeliverySessionTransition second = session.publish(
        "request-2", palace::DeliveryKind::Speech, "again", 1052, 30,
        signer, verifier);
    LOGOS_ASSERT_TRUE(second.accepted);
    const palace::DeliveryEnvelopeDecode secondDecoded =
        palace::decodeDeliveryEnvelope(std::string(
            second.commands.front().payload.begin(),
            second.commands.front().payload.end()));
    LOGOS_ASSERT_EQ(secondDecoded.envelope.senderSequence,
                    static_cast<std::uint64_t>(2));
}

LOGOS_TEST(delivery_session_applies_local_publication_once_through_signed_ingress) {
    palace::AuthorityProjection authority;
    LOGOS_ASSERT_TRUE(authority.replaceFinalized(authoritySnapshot(), 1000));
    palace::PalaceDeliverySession session(authority);
    LOGOS_ASSERT_TRUE(session.configure(sessionConfig()));
    bringOnline(session);

    CanonicalVerifier verifier;
    CanonicalSigner signer("carol-key");
    const palace::DeliverySessionTransition published = session.publish(
        "presence-local", palace::DeliveryKind::PresenceHello, "Carol",
        1050, 30, signer, verifier);
    LOGOS_ASSERT_TRUE(published.accepted);
    LOGOS_ASSERT_EQ(published.commands.size(), static_cast<std::size_t>(1));
    const palace::DeliverySessionReceive local = session.receive(
        published.commands.front().contentTopic,
        published.commands.front().payload,
        1050,
        verifier);
    LOGOS_ASSERT_TRUE(local.accepted);
    LOGOS_ASSERT_TRUE(local.projectionChanged);
    LOGOS_ASSERT_EQ(session.participantSnapshot().size(),
                    static_cast<std::size_t>(1));

    const palace::DeliverySessionReceive networkEcho = session.receive(
        published.commands.front().contentTopic,
        published.commands.front().payload,
        1050,
        verifier);
    LOGOS_ASSERT_FALSE(networkEcho.accepted);
    LOGOS_ASSERT_EQ(networkEcho.reason,
                    std::string("duplicate-or-replayed-sequence"));
}

LOGOS_TEST(delivery_session_switch_room_requires_empty_outbox) {
    palace::AuthorityProjection authority;
    LOGOS_ASSERT_TRUE(authority.replaceFinalized(authoritySnapshot(), 1000));
    palace::PalaceDeliverySession session(authority);
    LOGOS_ASSERT_TRUE(session.configure(sessionConfig()));
    bringOnline(session);

    CanonicalVerifier verifier;
    CanonicalSigner signer("carol-key");
    LOGOS_ASSERT_TRUE(session.publish(
        "pending", palace::DeliveryKind::Speech, "pending", 1050, 30,
        signer, verifier).accepted);

    const palace::DeliverySessionTransition rejected =
        session.switchRoom("lounge", 4);
    LOGOS_ASSERT_FALSE(rejected.accepted);
    LOGOS_ASSERT_EQ(
        rejected.reason, std::string("room-switch-outbox-not-empty"));
    LOGOS_ASSERT_EQ(session.configuration().roomId, std::string("atrium"));
    LOGOS_ASSERT_EQ(
        palace::deliverySessionStateName(session.state()),
        std::string("online"));
}

LOGOS_TEST(delivery_session_switches_online_room_and_persists_canonical_room) {
    const std::filesystem::path directory =
        std::filesystem::temp_directory_path()
        / "logos-palace-delivery-room-switch-contract";
    std::filesystem::remove_all(directory);

    palace::AuthorityProjection authority;
    LOGOS_ASSERT_TRUE(authority.replaceFinalized(authoritySnapshot(), 1000));
    palace::PalaceDeliverySession session(authority);
    LOGOS_ASSERT_TRUE(session.configure(sessionConfig()));
    bringOnline(session);
    CanonicalVerifier verifier;
    CanonicalSigner signer("carol-key");

    LOGOS_ASSERT_TRUE(session.receive(
        roomTopic(), wire(envelope(
            "bob", "bob-key", 2, 1,
            palace::DeliveryKind::PresenceHello, "Bob")),
        1050, verifier).accepted);
    LOGOS_ASSERT_EQ(
        session.participantSnapshot().size(), static_cast<std::size_t>(1));
    LOGOS_ASSERT_FALSE(session.switchRoom("lounge", 5).accepted);
    LOGOS_ASSERT_FALSE(session.switchRoom("outside", 1).accepted);

    const palace::DeliverySessionTransition switched =
        session.switchRoom("lounge", 4);
    LOGOS_ASSERT_TRUE(switched.accepted);
    LOGOS_ASSERT_EQ(switched.commands.size(), static_cast<std::size_t>(1));
    LOGOS_ASSERT_EQ(
        static_cast<int>(switched.commands.front().kind),
        static_cast<int>(palace::DeliverySessionCommandKind::Subscribe));
    LOGOS_ASSERT_EQ(switched.commands.front().contentTopic, loungeTopic());
    LOGOS_ASSERT_EQ(session.configuration().roomId, std::string("lounge"));
    LOGOS_ASSERT_EQ(
        session.configuration().roomEpoch, static_cast<std::int64_t>(4));
    LOGOS_ASSERT_TRUE(session.participantSnapshot().empty());
    LOGOS_ASSERT_TRUE(session.subscriptionResult(true).accepted);

    const palace::DeliverySessionReceive oldRoom = session.receive(
        roomTopic(), wire(envelope(
            "bob", "bob-key", 2, 2,
            palace::DeliveryKind::Speech, "old room")),
        1050, verifier);
    LOGOS_ASSERT_FALSE(oldRoom.accepted);
    LOGOS_ASSERT_EQ(
        oldRoom.reason, std::string("wrong-palace-room-or-epoch"));
    LOGOS_ASSERT_TRUE(session.receive(
        loungeTopic(), wire(roomEnvelope(
            "lounge", 4, "bob", "bob-key", 2, 1,
            palace::DeliveryKind::PresenceHello, "Bob")),
        1050, verifier).accepted);

    const palace::DeliverySessionTransition published = session.publish(
        "lounge-message", palace::DeliveryKind::Speech, "hello", 1050, 30,
        signer, verifier);
    LOGOS_ASSERT_TRUE(published.accepted);
    const palace::DeliveryEnvelopeDecode decoded =
        palace::decodeDeliveryEnvelope(std::string(
            published.commands.front().payload.begin(),
            published.commands.front().payload.end()));
    LOGOS_ASSERT_TRUE(decoded.accepted);
    LOGOS_ASSERT_EQ(decoded.envelope.roomId, std::string("lounge"));
    LOGOS_ASSERT_EQ(decoded.envelope.roomEpoch, static_cast<std::int64_t>(4));
    LOGOS_ASSERT_EQ(
        decoded.envelope.senderSequence, static_cast<std::uint64_t>(1));
    LOGOS_ASSERT_TRUE(session.messagePropagated("lounge-message"));

    palace::DeliverySessionStore store(directory.string());
    LOGOS_ASSERT_TRUE(store.save(session));
    palace::PalaceDeliverySession restored(authority);
    LOGOS_ASSERT_TRUE(store.load(restored));
    LOGOS_ASSERT_EQ(restored.configuration().roomId, std::string("lounge"));
    LOGOS_ASSERT_EQ(
        restored.configuration().roomEpoch, static_cast<std::int64_t>(4));
    bringOnline(restored, loungeTopic());
    std::filesystem::remove_all(directory);
}

LOGOS_TEST(delivery_session_validates_before_live_projection_mutation) {
    palace::AuthorityProjection authority;
    LOGOS_ASSERT_TRUE(authority.replaceFinalized(authoritySnapshot(), 1000));
    palace::PalaceDeliverySession session(authority);
    LOGOS_ASSERT_TRUE(session.configure(sessionConfig()));
    session.replaceAllowedProps({{"test-prop", "cid-test-prop"}});
    bringOnline(session);
    CanonicalVerifier verifier;
    CanonicalSigner signer("carol-key");

    LOGOS_ASSERT_TRUE(session.receive(
        roomTopic(), wire(envelope(
            "carol", "carol-key", 3, 1,
            palace::DeliveryKind::PresenceHello, "Carol")),
        1050, verifier).projectionChanged);
    LOGOS_ASSERT_TRUE(session.receive(
        roomTopic(), wire(envelope(
            "carol", "carol-key", 3, 2,
            palace::DeliveryKind::Motion, "x=25;y=50")),
        1050, verifier).projectionChanged);
    LOGOS_ASSERT_TRUE(session.receive(
        roomTopic(), wire(envelope(
            "carol", "carol-key", 3, 3,
            palace::DeliveryKind::Speech, "hello")),
        1050, verifier).projectionChanged);
    LOGOS_ASSERT_TRUE(session.receive(
        roomTopic(), wire(envelope(
            "carol", "carol-key", 3, 4,
            palace::DeliveryKind::WearProp, "test-prop")),
        1050, verifier).projectionChanged);
    LOGOS_ASSERT_TRUE(session.receive(
        roomTopic(), wire(envelope(
            "carol", "carol-key", 3, 5,
            palace::DeliveryKind::RemoveProp, "test-prop")),
        1050, verifier).projectionChanged);

    std::vector<palace::DeliveryParticipantProjectionV1> snapshot =
        session.participantSnapshot();
    LOGOS_ASSERT_EQ(snapshot.size(), static_cast<std::size_t>(1));
    LOGOS_ASSERT_TRUE(snapshot.front().present);
    LOGOS_ASSERT_TRUE(snapshot.front().hasMotion);
    LOGOS_ASSERT_EQ(snapshot.front().motionX, static_cast<std::int64_t>(25));
    LOGOS_ASSERT_EQ(snapshot.front().motionY, static_cast<std::int64_t>(50));
    LOGOS_ASSERT_EQ(snapshot.front().speech, std::string("hello"));
    LOGOS_ASSERT_TRUE(snapshot.front().propIds.empty());

    LOGOS_ASSERT_EQ(session.receive(
        roomTopic(), wire(envelope(
            "carol", "carol-key", 3, 5,
            palace::DeliveryKind::Speech, "duplicate")),
        1050, verifier).reason, std::string("duplicate-or-replayed-sequence"));

    palace::PalaceDeliveryEnvelopeV1 expired = envelope(
        "carol", "carol-key", 3, 6, palace::DeliveryKind::Speech,
        "expired", 1000, 1049);
    LOGOS_ASSERT_EQ(session.receive(
        roomTopic(), wire(expired), 1050, verifier).reason,
        std::string("expired-or-invalid-time"));

    palace::PalaceDeliveryEnvelopeV1 badSignature = envelope(
        "carol", "carol-key", 3, 6, palace::DeliveryKind::Speech,
        "forged");
    badSignature.signature = "forged";
    LOGOS_ASSERT_EQ(session.receive(
        roomTopic(), wire(badSignature), 1050, verifier).reason,
        std::string("bad-signature-or-key-binding"));

    palace::PalaceDeliveryEnvelopeV1 wrongEpoch = envelope(
        "carol", "carol-key", 3, 6, palace::DeliveryKind::Speech,
        "wrong epoch");
    wrongEpoch.roomEpoch = 8;
    wrongEpoch.signature = "carol-key:"
        + palace::canonicalDeliveryEnvelope(wrongEpoch);
    LOGOS_ASSERT_EQ(session.receive(
        roomTopic(), wire(wrongEpoch), 1050, verifier).reason,
        std::string("wrong-palace-room-or-epoch"));

    palace::PalaceDeliveryEnvelopeV1 outOfBounds = envelope(
        "carol", "carol-key", 3, 6, palace::DeliveryKind::Motion,
        "x=10001;y=50");
    LOGOS_ASSERT_EQ(session.receive(
        roomTopic(), wire(outOfBounds), 1050, verifier).reason,
        std::string("invalid-or-banned-payload"));

    snapshot = session.participantSnapshot();
    LOGOS_ASSERT_EQ(snapshot.front().motionX, static_cast<std::int64_t>(25));
    LOGOS_ASSERT_EQ(snapshot.front().speech, std::string("hello"));
    LOGOS_ASSERT_TRUE(session.receive(
        roomTopic(), wire(envelope(
            "carol", "carol-key", 3, 6,
            palace::DeliveryKind::Speech, "accepted after rejects")),
        1050, verifier).accepted);

    session.expireTransient(1101);
    LOGOS_ASSERT_TRUE(session.participantSnapshot().empty());
}

LOGOS_TEST(delivery_session_peers_project_face_changes_from_authenticated_room_speech) {
    using palace::DeliveryKind;
    palace::AuthorityProjection authority;
    LOGOS_ASSERT_TRUE(authority.replaceFinalized(authoritySnapshot(), 1000));
    palace::PalaceDeliverySession sender(authority), peer(authority);
    auto peerConfig = sessionConfig();
    peerConfig.senderUserId = "bob";
    peerConfig.senderKeyEpoch = 2;
    LOGOS_ASSERT_TRUE(sender.configure(sessionConfig()));
    LOGOS_ASSERT_TRUE(peer.configure(peerConfig));
    bringOnline(sender);
    bringOnline(peer);
    CanonicalSigner signer("carol-key");
    CanonicalVerifier verifier;
    unsigned requestIndex = 0;
    const auto publish = [&](DeliveryKind kind, const std::string& payload) {
        const auto id = "send-" + std::to_string(++requestIndex);
        const std::int64_t now = 1050 + requestIndex;
        const auto result = sender.publish(id, kind, payload, now, 60, signer, verifier);
        LOGOS_ASSERT_EQ(result.reason, "send-message");
        LOGOS_ASSERT_EQ(result.commands.size(), std::size_t(1));
        const auto& message = result.commands.front();
        LOGOS_ASSERT_TRUE(sender.receive(message.contentTopic, message.payload, now, verifier).accepted);
        LOGOS_ASSERT_TRUE(peer.receive(message.contentTopic, message.payload, now, verifier).accepted);
        LOGOS_ASSERT_TRUE(sender.messagePropagated(id));
    };

    publish(DeliveryKind::PresenceHello, "Carol");
    LOGOS_ASSERT_EQ(peer.participantSnapshot().at(0).face, "happy");
    LOGOS_ASSERT_EQ(peer.participantSnapshot().at(0).faceColor, "yellow");
    publish(DeliveryKind::Speech, "hello");
    publish(DeliveryKind::Speech, "/face sad lilac");
    LOGOS_ASSERT_EQ(peer.participantSnapshot().at(0).face, "sad");
    const std::pair<const char*, const char*> emoticons[] = {
        {":)", "happy"}, {")", "happy"}, {":(", "sad"}, {"(", "sad"},
        {":|", "neutral"}, {"|", "neutral"}, {";)", "wink"}, {";", "wink"},
        {":[", "angry"}, {"[", "angry"}};
    for (const auto& [symbol, face] : emoticons) {
        publish(DeliveryKind::Speech, symbol);
        const auto participant = peer.participantSnapshot().at(0);
        LOGOS_ASSERT_EQ(participant.face, face);
        LOGOS_ASSERT_EQ(participant.face, sender.participantSnapshot().at(0).face);
        LOGOS_ASSERT_EQ(participant.faceColor, "lilac");
        LOGOS_ASSERT_EQ(participant.speech, "hello");
        LOGOS_ASSERT_EQ(participant.recentSpeech.size(), std::size_t(1));
    }
    for (const auto& text : {"/face wink red", "/face grin blue", "/face sad",
                             "/face sad  lilac", "/face sad blue ", ":) hello"}) {
        publish(DeliveryKind::Speech, text);
        const auto participant = peer.participantSnapshot().at(0);
        LOGOS_ASSERT_EQ(participant.speech, text);
        LOGOS_ASSERT_EQ(participant.face, "angry");
        LOGOS_ASSERT_EQ(participant.faceColor, "lilac");
    }
    publish(DeliveryKind::Motion, "x=100;y=90");
    LOGOS_ASSERT_EQ(peer.participantSnapshot().at(0).speech, ":) hello");
    publish(DeliveryKind::Speech, "^BRB");
    publish(DeliveryKind::Motion, "x=100;y=90");
    const auto moved = peer.participantSnapshot().at(0);
    LOGOS_ASSERT_TRUE(moved.speech.empty());
    LOGOS_ASSERT_TRUE(moved.speechId.empty());
    LOGOS_ASSERT_EQ(moved.recentSpeech.back().text, "^BRB");

    publish(DeliveryKind::PresenceBye, "");
    LOGOS_ASSERT_TRUE(peer.participantSnapshot().empty());
    publish(DeliveryKind::PresenceHello, "Carol");
    const auto returned = peer.participantSnapshot().at(0);
    LOGOS_ASSERT_EQ(returned.face, "happy");
    LOGOS_ASSERT_EQ(returned.faceColor, "yellow");
    LOGOS_ASSERT_TRUE(returned.recentSpeech.empty());
}

LOGOS_TEST(delivery_session_peers_share_only_live_author_owned_drawings) {
    using palace::DeliveryKind;
    palace::AuthorityProjection authority;
    LOGOS_ASSERT_TRUE(authority.replaceFinalized(authoritySnapshot(), 1000));
    palace::PalaceDeliverySession carol(authority), bob(authority);
    auto config = sessionConfig();
    LOGOS_ASSERT_TRUE(carol.configure(config));
    config.senderUserId = "bob";
    config.senderKeyEpoch = 2;
    LOGOS_ASSERT_TRUE(bob.configure(config));
    bringOnline(carol);
    bringOnline(bob);
    std::int64_t now = 1050;
    unsigned request = 0;
    CanonicalVerifier verifier;
    const auto send = [&](palace::PalaceDeliverySession& sender, DeliveryKind kind,
                          const std::string& text, std::int64_t ttl = 60) {
        const CanonicalSigner signer(sender.configuration().senderUserId + "-key");
        const auto id = "drawing-" + std::to_string(++request);
        const auto published = sender.publish(id, kind, text, now, ttl, signer, verifier);
        LOGOS_ASSERT_EQ(published.reason, "send-message");
        const auto& message = published.commands.at(0);
        for (auto* peer : {&carol, &bob})
            LOGOS_ASSERT_TRUE(peer->receive(message.contentTopic, message.payload, now, verifier).accepted);
        LOGOS_ASSERT_TRUE(sender.messagePropagated(id));
    };
    send(carol, DeliveryKind::PresenceHello, "Carol", 90);
    send(bob, DeliveryKind::PresenceHello, "Bob", 90);
    send(carol, DeliveryKind::Speech, "look here");
    send(carol, DeliveryKind::Speech, "/draw pen 7 9 000999");
    send(bob, DeliveryKind::Speech, "/draw fill 0 2 000000999000999999");
    send(carol, DeliveryKind::Speech, "/draw pen 2 5 999000", 2);
    for (auto* peer : {&carol, &bob}) {
        const auto people = peer->participantSnapshot();
        const auto& polygon = people.at(0).drawings.at(0);
        const auto& artist = people.at(1);
        LOGOS_ASSERT_EQ(artist.userId, "carol");
        LOGOS_ASSERT_EQ(artist.speech, "look here");
        LOGOS_ASSERT_EQ(artist.recentSpeech.size(), std::size_t(1));
        LOGOS_ASSERT_TRUE(people.at(0).recentSpeech.empty());
        LOGOS_ASSERT_EQ(polygon.mode, "fill");
        LOGOS_ASSERT_EQ(polygon.color, 0);
        LOGOS_ASSERT_EQ(polygon.width, 2);
        LOGOS_ASSERT_EQ(polygon.points, "000000999000999999");
        LOGOS_ASSERT_EQ(artist.drawings.at(0).mode, "pen");
        LOGOS_ASSERT_EQ(artist.drawings.at(0).points, "000999");
        LOGOS_ASSERT_TRUE(artist.drawings.at(0).order < polygon.order);
        LOGOS_ASSERT_TRUE(polygon.order < artist.drawings.at(1).order);
        palace::PalaceDeliverySession restarted(authority);
        LOGOS_ASSERT_TRUE(restarted.restoreCanonicalState(peer->canonicalState()));
        LOGOS_ASSERT_TRUE(restarted.participantSnapshot().empty());
    }
    now += 3;
    send(carol, DeliveryKind::Speech, "/draw undo");
    LOGOS_ASSERT_TRUE(bob.participantSnapshot().at(1).drawings.empty());
    LOGOS_ASSERT_EQ(bob.participantSnapshot().at(0).drawings.size(), std::size_t(1));
    send(carol, DeliveryKind::Speech, "/draw pen 2 5 999000", 1);
    send(bob, DeliveryKind::Speech, "/draw clear");
    LOGOS_ASSERT_TRUE(carol.participantSnapshot().at(0).drawings.empty());
    LOGOS_ASSERT_EQ(carol.participantSnapshot().at(1).drawings.size(), std::size_t(1));
    now += 2;
    carol.expireTransient(now);
    LOGOS_ASSERT_TRUE(carol.participantSnapshot().at(1).drawings.empty());
    for (int index = 0; index < 17; ++index)
        send(carol, DeliveryKind::Speech, "/draw pen 1 5 " + std::to_string(100000 + index));
    const auto strokes = bob.participantSnapshot().at(1).drawings;
    LOGOS_ASSERT_EQ(strokes.size(), std::size_t(16));
    LOGOS_ASSERT_EQ(strokes.front().points, "100001");
    LOGOS_ASSERT_EQ(strokes.back().points, "100016");
    send(carol, DeliveryKind::PresenceBye, "");
    LOGOS_ASSERT_EQ(bob.participantSnapshot().size(), std::size_t(1));
    send(carol, DeliveryKind::PresenceHello, "Carol", 1);
    LOGOS_ASSERT_TRUE(bob.participantSnapshot().at(1).drawings.empty());
    send(carol, DeliveryKind::Speech, "/draw pen 1 5 000000");
    now += 2;
    send(carol, DeliveryKind::PresenceHello, "Carol", 60);
    LOGOS_ASSERT_TRUE(bob.participantSnapshot().at(1).drawings.empty());
    send(carol, DeliveryKind::Speech, "/draw pen 1 5 000000");
    LOGOS_ASSERT_TRUE(bob.switchRoom("lounge", 4).accepted);
    LOGOS_ASSERT_TRUE(bob.participantSnapshot().empty());
}

LOGOS_TEST(delivery_session_requires_exact_drawing_syntax_and_signed_author) {
    using palace::DeliveryKind;
    palace::AuthorityProjection authority;
    LOGOS_ASSERT_TRUE(authority.replaceFinalized(authoritySnapshot(), 1000));
    palace::PalaceDeliverySession peer(authority);
    LOGOS_ASSERT_TRUE(peer.configure(sessionConfig()));
    bringOnline(peer);
    CanonicalVerifier verifier;
    std::uint64_t sequence = 0;
    const auto send = [&](DeliveryKind kind, const std::string& text) {
        return peer.receive(roomTopic(), wire(envelope("bob", "bob-key", 2, ++sequence,
                            kind, text)), 1050, verifier);
    };
    LOGOS_ASSERT_TRUE(send(DeliveryKind::PresenceHello, "Bob").accepted);
    const std::vector<std::string> malformed = {
        "/draw", "/draw remove", "/draw clear bob", "/draw undo ", "/draw  pen 0 2 000000",
        "/draw pen 8 2 000000", "/draw pen 00 2 000000", "/draw pen 1 3 000000",
        "/draw pen 1 09 000000", "/draw pen 0 5", "/draw pen 0 5 12345",
        "/draw pen 1 2 99999a", "/draw fill 1 5 111111222222", "/draw PEN 1 2 000000",
        "/draw pen 1 2 " + std::string(246, '0'), "before /draw clear", "ordinary speech"};
    for (const auto& text : malformed) {
        LOGOS_ASSERT_TRUE(send(DeliveryKind::Speech, text).projectionChanged);
        const auto author = peer.participantSnapshot().at(0);
        LOGOS_ASSERT_EQ(author.speech, text);
        LOGOS_ASSERT_EQ(author.recentSpeech.back().text, text);
        LOGOS_ASSERT_TRUE(author.drawings.empty());
    }
    const auto maxPoints = std::string(240, '9');
    LOGOS_ASSERT_TRUE(send(DeliveryKind::Speech, "/draw pen 7 9 " + maxPoints).projectionChanged);
    auto forged = envelope("bob", "wrong-key", 2, sequence + 1, DeliveryKind::Speech, "/draw clear");
    LOGOS_ASSERT_FALSE(peer.receive(roomTopic(), wire(forged), 1050, verifier).accepted);
    LOGOS_ASSERT_EQ(peer.participantSnapshot().at(0).drawings.at(0).points, maxPoints);
    LOGOS_ASSERT_EQ(peer.participantSnapshot().at(0).speech, "ordinary speech");
}

LOGOS_TEST(delivery_session_keeps_bounded_ordered_unexpired_speech_between_reads) {
    using palace::DeliveryKind;
    palace::AuthorityProjection authority;
    LOGOS_ASSERT_TRUE(authority.replaceFinalized(authoritySnapshot(), 1000));
    palace::PalaceDeliverySession session(authority);
    LOGOS_ASSERT_TRUE(session.configure(sessionConfig()));
    bringOnline(session);
    CanonicalVerifier verifier;
    const auto receive = [&](const std::string& sender, std::uint64_t sequence,
                             DeliveryKind kind, const std::string& payload,
                             std::int64_t expiresAt) {
        auto message = envelope(sender, sender + "-key", sender == "alice" ? 1 : 2,
                                sequence, kind, payload, 1040, expiresAt);
        return session.receive(roomTopic(), wire(message), 1050, verifier);
    };
    LOGOS_ASSERT_TRUE(receive("alice", 1, DeliveryKind::PresenceHello, "Alice", 1150).accepted);
    LOGOS_ASSERT_TRUE(receive("bob", 1, DeliveryKind::PresenceHello, "Bob", 1150).accepted);
    for (unsigned seq = 2; seq <= 11; ++seq) {
        if (seq == 8)
            LOGOS_ASSERT_TRUE(receive("bob", 2, DeliveryKind::Speech, "also here", 1110).projectionChanged);
        LOGOS_ASSERT_TRUE(receive("alice", seq, DeliveryKind::Speech, "again",
                                  seq == 6 ? 1110 : 1100).projectionChanged);
    }
    const auto participants = session.participantSnapshot();
    const auto& alice = participants.at(0);
    const auto& bob = participants.at(1);
    LOGOS_ASSERT_EQ(alice.recentSpeech.size(), std::size_t(8));
    LOGOS_ASSERT_EQ(alice.recentSpeech.front().id, "atrium@9/alice@1:4");
    LOGOS_ASSERT_EQ(alice.speechId, "atrium@9/alice@1:11");
    LOGOS_ASSERT_EQ(alice.recentSpeech.back().id, alice.speechId);
    LOGOS_ASSERT_EQ(alice.recentSpeech.back().createdAt, static_cast<std::int64_t>(1040));
    LOGOS_ASSERT_TRUE(alice.recentSpeech.at(3).order < bob.recentSpeech.at(0).order);
    LOGOS_ASSERT_TRUE(bob.recentSpeech.at(0).order < alice.recentSpeech.at(4).order);
    LOGOS_ASSERT_FALSE(receive("alice", 11, DeliveryKind::Speech, "again", 1100).accepted);
    session.expireTransient(1101);
    const auto expired = session.participantSnapshot().at(0);
    LOGOS_ASSERT_TRUE(expired.speech.empty());
    LOGOS_ASSERT_TRUE(expired.speechId.empty());
    LOGOS_ASSERT_EQ(expired.recentSpeech.size(), std::size_t(1));
    LOGOS_ASSERT_EQ(expired.recentSpeech.front().id, "atrium@9/alice@1:6");
    session.expireTransient(1111);
    LOGOS_ASSERT_TRUE(session.participantSnapshot().at(0).recentSpeech.empty());
    LOGOS_ASSERT_TRUE(session.participantSnapshot().at(1).recentSpeech.empty());
    LOGOS_ASSERT_TRUE(session.switchRoom("lounge", 4).accepted);
    LOGOS_ASSERT_TRUE(session.participantSnapshot().empty());
}

LOGOS_TEST(delivery_session_reconciles_finalized_user_ban_from_live_projection) {
    palace::AuthorityProjection authority;
    LOGOS_ASSERT_TRUE(authority.replaceFinalized(authoritySnapshot(), 1000));
    palace::PalaceDeliverySession session(authority);
    LOGOS_ASSERT_TRUE(session.configure(sessionConfig()));
    bringOnline(session);
    CanonicalVerifier verifier;
    CanonicalSigner signer("carol-key");

    LOGOS_ASSERT_TRUE(session.receive(
        roomTopic(), wire(envelope(
            "carol", "carol-key", 3, 1,
            palace::DeliveryKind::PresenceHello, "Carol")),
        1050, verifier).projectionChanged);
    LOGOS_ASSERT_EQ(
        session.participantSnapshot().size(), static_cast<std::size_t>(1));
    const palace::DeliverySessionReceive buffered = session.receive(
        roomTopic(), wire(envelope(
            "carol", "carol-key", 3, 3,
            palace::DeliveryKind::Speech, "stale")),
        1050, verifier);
    LOGOS_ASSERT_TRUE(buffered.accepted);
    LOGOS_ASSERT_FALSE(buffered.projectionChanged);
    LOGOS_ASSERT_TRUE(session.publish(
        "queued-before-authority-rebuild", palace::DeliveryKind::Speech,
        "queued", 1050, 30, signer, verifier).accepted);
    LOGOS_ASSERT_EQ(session.outboxSize(), static_cast<std::size_t>(1));

    palace::AuthoritySnapshotV1 banned = authoritySnapshot();
    banned.bans.push_back({
        "ban-carol", "palace-1", "atrium", "carol", "", "alice", true});
    LOGOS_ASSERT_TRUE(authority.replaceFinalized(banned, 1051));

    LOGOS_ASSERT_TRUE(session.reconcileAuthority());
    LOGOS_ASSERT_TRUE(session.participantSnapshot().empty());
    LOGOS_ASSERT_EQ(session.outboxSize(), static_cast<std::size_t>(0));
    const palace::DeliverySessionTransition bannedPublish = session.publish(
        "rejected-after-authority-rebuild", palace::DeliveryKind::Speech,
        "blocked", 1051, 30, signer, verifier);
    LOGOS_ASSERT_FALSE(bannedPublish.accepted);
    LOGOS_ASSERT_EQ(bannedPublish.reason, std::string("sender-banned"));
    LOGOS_ASSERT_FALSE(session.reconcileAuthority());

    LOGOS_ASSERT_TRUE(authority.replaceFinalized(authoritySnapshot(), 1052));
    LOGOS_ASSERT_TRUE(session.receive(
        roomTopic(), wire(envelope(
            "carol", "carol-key", 3, 2,
            palace::DeliveryKind::PresenceHello, "Carol")),
        1052, verifier).projectionChanged);
    const auto reentered = session.participantSnapshot();
    LOGOS_ASSERT_EQ(reentered.size(), static_cast<std::size_t>(1));
    LOGOS_ASSERT_TRUE(reentered.front().speech.empty());
}

LOGOS_TEST(delivery_session_reconciles_removed_prop_mapping_from_live_projection) {
    palace::AuthorityProjection authority;
    LOGOS_ASSERT_TRUE(authority.replaceFinalized(authoritySnapshot(), 1000));
    palace::PalaceDeliverySession session(authority);
    LOGOS_ASSERT_TRUE(session.configure(sessionConfig()));
    session.replaceAllowedProps({{"test-prop", "cid-test-prop"}});
    bringOnline(session);
    CanonicalVerifier verifier;

    LOGOS_ASSERT_TRUE(session.receive(
        roomTopic(), wire(envelope(
            "carol", "carol-key", 3, 1,
            palace::DeliveryKind::PresenceHello, "Carol")),
        1050, verifier).projectionChanged);
    LOGOS_ASSERT_TRUE(session.receive(
        roomTopic(), wire(envelope(
            "carol", "carol-key", 3, 2,
            palace::DeliveryKind::WearProp, "test-prop")),
        1050, verifier).projectionChanged);

    session.replaceAllowedProps({});
    LOGOS_ASSERT_TRUE(session.reconcileAuthority());
    const auto snapshot = session.participantSnapshot();
    LOGOS_ASSERT_EQ(snapshot.size(), static_cast<std::size_t>(1));
    LOGOS_ASSERT_TRUE(snapshot.front().propIds.empty());
    LOGOS_ASSERT_FALSE(session.reconcileAuthority());
}

LOGOS_TEST(delivery_session_hello_repairs_missed_wear_and_remove_with_verified_props_only) {
    palace::AuthorityProjection authority;
    LOGOS_ASSERT_TRUE(authority.replaceFinalized(authoritySnapshot(), 1000));
    palace::PalaceDeliverySession sender(authority), late(authority);
    for (auto* session : {&sender, &late}) {
        LOGOS_ASSERT_TRUE(session->configure(sessionConfig()));
        session->replaceAllowedProps({{"test-prop", "cid-test-prop"}});
        bringOnline(*session);
    }
    CanonicalVerifier verifier;
    const auto deliver = [&](palace::PalaceDeliverySession& session, int sequence,
                             palace::DeliveryKind kind, const std::string& payload) {
        return session.receive(roomTopic(), wire(envelope(
            "carol", "carol-key", 3, sequence, kind, payload)), 1050, verifier).projectionChanged;
    };
    using Kind = palace::DeliveryKind;
    palace::SocialPresence profile;
    profile.displayName = "Carol";
    LOGOS_ASSERT_TRUE(deliver(sender, 1, Kind::PresenceHello, profile.encode()));
    LOGOS_ASSERT_TRUE(deliver(sender, 2, Kind::WearProp, "test-prop"));
    LOGOS_ASSERT_TRUE(deliver(late, 3, Kind::PresenceHello, sender.encodePresence(profile)));
    LOGOS_ASSERT_TRUE(late.participantSnapshot().front().propIds.count("test-prop") == 1);
    deliver(late, 4, Kind::PresenceHello, profile.encode());
    LOGOS_ASSERT_TRUE(late.participantSnapshot().front().propIds.count("test-prop") == 1);
    LOGOS_ASSERT_TRUE(deliver(sender, 3, Kind::RemoveProp, "test-prop"));
    LOGOS_ASSERT_TRUE(deliver(late, 6, Kind::PresenceHello, sender.encodePresence(profile)));
    LOGOS_ASSERT_TRUE(late.participantSnapshot().front().propIds.empty());
    profile.wornProps.emplace().insert("unknown");
    profile.displayName = "Carol2";
    LOGOS_ASSERT_TRUE(deliver(late, 7, Kind::PresenceHello, profile.encode()));
    LOGOS_ASSERT_TRUE(late.participantSnapshot().front().propIds.empty());
}

LOGOS_TEST(delivery_session_reconciles_finalized_asset_ban_from_worn_props) {
    palace::AuthorityProjection authority;
    LOGOS_ASSERT_TRUE(authority.replaceFinalized(authoritySnapshot(), 1000));
    palace::PalaceDeliverySession session(authority);
    LOGOS_ASSERT_TRUE(session.configure(sessionConfig()));
    session.replaceAllowedProps({{"test-prop", "cid-test-prop"}});
    bringOnline(session);
    CanonicalVerifier verifier;

    LOGOS_ASSERT_TRUE(session.receive(
        roomTopic(), wire(envelope(
            "carol", "carol-key", 3, 1,
            palace::DeliveryKind::PresenceHello, "Carol")),
        1050, verifier).projectionChanged);
    LOGOS_ASSERT_TRUE(session.receive(
        roomTopic(), wire(envelope(
            "carol", "carol-key", 3, 2,
            palace::DeliveryKind::WearProp, "test-prop")),
        1050, verifier).projectionChanged);
    LOGOS_ASSERT_TRUE(
        session.participantSnapshot().front().propIds.find("test-prop")
        != session.participantSnapshot().front().propIds.end());

    palace::AuthoritySnapshotV1 banned = authoritySnapshot();
    banned.bans.push_back({
        "ban-test-prop", "palace-1", "atrium", "", "cid-test-prop", "alice", true});
    LOGOS_ASSERT_TRUE(authority.replaceFinalized(banned, 1051));

    LOGOS_ASSERT_TRUE(session.reconcileAuthority());
    const auto snapshot = session.participantSnapshot();
    LOGOS_ASSERT_EQ(snapshot.size(), static_cast<std::size_t>(1));
    LOGOS_ASSERT_TRUE(snapshot.front().propIds.empty());
    LOGOS_ASSERT_FALSE(session.reconcileAuthority());
}

LOGOS_TEST(delivery_session_drains_cross_kind_reordering_in_sender_sequence) {
    palace::AuthorityProjection authority;
    LOGOS_ASSERT_TRUE(authority.replaceFinalized(authoritySnapshot(), 1000));
    palace::PalaceDeliverySession session(authority);
    LOGOS_ASSERT_TRUE(session.configure(sessionConfig()));
    session.replaceAllowedProps({{"test-prop", "cid-test-prop"}});
    bringOnline(session);
    CanonicalVerifier verifier;

    LOGOS_ASSERT_TRUE(session.receive(
        roomTopic(), wire(envelope(
            "carol", "carol-key", 3, 41,
            palace::DeliveryKind::PresenceHello, "Carol")),
        1050, verifier).accepted);
    const palace::DeliverySessionReceive bufferedProp = session.receive(
        roomTopic(), wire(envelope(
            "carol", "carol-key", 3, 43,
            palace::DeliveryKind::WearProp, "test-prop")),
        1050, verifier);
    LOGOS_ASSERT_TRUE(bufferedProp.accepted);
    LOGOS_ASSERT_FALSE(bufferedProp.projectionChanged);
    LOGOS_ASSERT_TRUE(session.participantSnapshot().front().propIds.empty());

    const palace::DeliverySessionReceive drained = session.receive(
        roomTopic(), wire(envelope(
            "carol", "carol-key", 3, 42,
            palace::DeliveryKind::Motion, "x=25;y=50")),
        1050, verifier);
    LOGOS_ASSERT_TRUE(drained.accepted);
    LOGOS_ASSERT_TRUE(drained.projectionChanged);
    const auto snapshot = session.participantSnapshot();
    LOGOS_ASSERT_EQ(snapshot.size(), static_cast<std::size_t>(1));
    LOGOS_ASSERT_TRUE(snapshot.front().hasMotion);
    LOGOS_ASSERT_EQ(snapshot.front().motionX, static_cast<std::int64_t>(25));
    LOGOS_ASSERT_EQ(snapshot.front().motionY, static_cast<std::int64_t>(50));
    LOGOS_ASSERT_TRUE(
        snapshot.front().propIds.find("test-prop")
        != snapshot.front().propIds.end());
}

LOGOS_TEST(delivery_session_buffers_initial_delta_until_presence_checkpoint) {
    palace::AuthorityProjection authority;
    LOGOS_ASSERT_TRUE(authority.replaceFinalized(authoritySnapshot(), 1000));
    palace::PalaceDeliverySession session(authority);
    LOGOS_ASSERT_TRUE(session.configure(sessionConfig()));
    bringOnline(session);
    CanonicalVerifier verifier;

    const palace::DeliverySessionReceive buffered = session.receive(
        roomTopic(), wire(envelope(
            "bob", "bob-key", 2, 42,
            palace::DeliveryKind::Motion, "x=125;y=250")),
        1050, verifier);
    LOGOS_ASSERT_TRUE(buffered.accepted);
    LOGOS_ASSERT_FALSE(buffered.projectionChanged);
    LOGOS_ASSERT_TRUE(session.participantSnapshot().empty());
    LOGOS_ASSERT_TRUE(
        session.canonicalState().find("ingress;") == std::string::npos);

    const palace::DeliverySessionReceive checkpoint = session.receive(
        roomTopic(), wire(envelope(
            "bob", "bob-key", 2, 41,
            palace::DeliveryKind::PresenceHello, "Bob")),
        1050, verifier);
    LOGOS_ASSERT_TRUE(checkpoint.accepted);
    LOGOS_ASSERT_TRUE(checkpoint.projectionChanged);
    const auto snapshot = session.participantSnapshot();
    LOGOS_ASSERT_EQ(snapshot.size(), static_cast<std::size_t>(1));
    LOGOS_ASSERT_TRUE(snapshot.front().present);
    LOGOS_ASSERT_TRUE(snapshot.front().hasMotion);
    LOGOS_ASSERT_EQ(snapshot.front().motionX, static_cast<std::int64_t>(125));
    LOGOS_ASSERT_EQ(snapshot.front().motionY, static_cast<std::int64_t>(250));
}

LOGOS_TEST(delivery_session_rejects_duplicate_buffer_and_oversized_gap) {
    palace::AuthorityProjection authority;
    LOGOS_ASSERT_TRUE(authority.replaceFinalized(authoritySnapshot(), 1000));
    palace::PalaceDeliverySession session(authority);
    LOGOS_ASSERT_TRUE(session.configure(sessionConfig()));
    session.replaceAllowedProps({{"test-prop", "cid-test-prop"}});
    bringOnline(session);
    CanonicalVerifier verifier;

    LOGOS_ASSERT_TRUE(session.receive(
        roomTopic(), wire(envelope(
            "carol", "carol-key", 3, 41,
            palace::DeliveryKind::PresenceHello, "Carol")),
        1050, verifier).accepted);
    const std::vector<std::uint8_t> pending = wire(envelope(
        "carol", "carol-key", 3, 43,
        palace::DeliveryKind::WearProp, "test-prop"));
    LOGOS_ASSERT_TRUE(
        session.receive(roomTopic(), pending, 1050, verifier).accepted);
    LOGOS_ASSERT_EQ(
        session.receive(roomTopic(), pending, 1050, verifier).reason,
        std::string("duplicate-or-replayed-sequence"));
    LOGOS_ASSERT_EQ(
        session.receive(
            roomTopic(), wire(envelope(
                "carol", "carol-key", 3, 74,
                palace::DeliveryKind::Speech, "too far")),
            1050, verifier).reason,
        std::string("reorder-gap-exceeded"));
}

LOGOS_TEST(delivery_session_bounds_pending_reorder_count_and_bytes) {
    palace::AuthorityProjection authority;
    LOGOS_ASSERT_TRUE(authority.replaceFinalized(authoritySnapshot(), 1000));
    CanonicalVerifier verifier;

    palace::PalaceDeliverySession countBounded(authority);
    LOGOS_ASSERT_TRUE(countBounded.configure(sessionConfig()));
    bringOnline(countBounded);
    for (std::uint64_t sequence = 1; sequence <= 256; ++sequence) {
        LOGOS_ASSERT_TRUE(countBounded.receive(
            roomTopic(), wire(envelope(
                "bob", "bob-key", 2, sequence,
                palace::DeliveryKind::Speech, "x")),
            1050, verifier).accepted);
    }
    LOGOS_ASSERT_EQ(
        countBounded.receive(
            roomTopic(), wire(envelope(
                "bob", "bob-key", 2, 257,
                palace::DeliveryKind::Speech, "x")),
            1050, verifier).reason,
        std::string("reorder-buffer-count-exceeded"));

    palace::PalaceDeliverySession byteBounded(authority);
    LOGOS_ASSERT_TRUE(byteBounded.configure(sessionConfig()));
    bringOnline(byteBounded);
    const std::string largeSpeech(280, 'x');
    std::string rejection;
    std::uint64_t accepted = 0;
    for (std::uint64_t sequence = 1; sequence <= 256; ++sequence) {
        const palace::DeliverySessionReceive received = byteBounded.receive(
            roomTopic(), wire(envelope(
                "bob", "bob-key", 2, sequence,
                palace::DeliveryKind::Speech, largeSpeech)),
            1050, verifier);
        if (!received.accepted) {
            rejection = received.reason;
            break;
        }
        ++accepted;
    }
    LOGOS_ASSERT_TRUE(accepted > 0U);
    LOGOS_ASSERT_TRUE(accepted < 256U);
    LOGOS_ASSERT_EQ(
        rejection, std::string("reorder-buffer-bytes-exceeded"));
}

LOGOS_TEST(delivery_session_prunes_expired_pending_reorder_entries) {
    palace::AuthorityProjection authority;
    LOGOS_ASSERT_TRUE(authority.replaceFinalized(authoritySnapshot(), 1000));
    palace::PalaceDeliverySession session(authority);
    LOGOS_ASSERT_TRUE(session.configure(sessionConfig()));
    bringOnline(session);
    CanonicalVerifier verifier;

    LOGOS_ASSERT_TRUE(session.receive(
        roomTopic(), wire(envelope(
            "bob", "bob-key", 2, 41,
            palace::DeliveryKind::PresenceHello, "Bob")),
        1050, verifier).accepted);
    LOGOS_ASSERT_TRUE(session.receive(
        roomTopic(), wire(envelope(
            "bob", "bob-key", 2, 43,
            palace::DeliveryKind::Speech, "expires", 1040, 1051)),
        1050, verifier).accepted);
    session.expireTransient(1052);
    LOGOS_ASSERT_TRUE(session.receive(
        roomTopic(), wire(envelope(
            "bob", "bob-key", 2, 42,
            palace::DeliveryKind::Motion, "x=25;y=50", 1051, 1100)),
        1052, verifier).accepted);
    LOGOS_ASSERT_TRUE(session.participantSnapshot().front().speech.empty());
    LOGOS_ASSERT_TRUE(session.receive(
        roomTopic(), wire(envelope(
            "bob", "bob-key", 2, 43,
            palace::DeliveryKind::Speech, "replacement", 1052, 1100)),
        1052, verifier).accepted);
    LOGOS_ASSERT_EQ(
        session.participantSnapshot().front().speech,
        std::string("replacement"));
}

LOGOS_TEST(delivery_session_bounds_replay_senders_without_advancing_on_rejection) {
    palace::AuthorityProjection authority;
    LOGOS_ASSERT_TRUE(authority.replaceFinalized(authoritySnapshot(), 1000));
    palace::DeliverySessionConfigV1 config = sessionConfig();
    config.maxTrackedSenders = 1;
    palace::PalaceDeliverySession session(authority);
    LOGOS_ASSERT_TRUE(session.configure(config));
    bringOnline(session);
    CanonicalVerifier verifier;

    LOGOS_ASSERT_TRUE(session.receive(
        roomTopic(), wire(envelope(
            "carol", "carol-key", 3, 1,
            palace::DeliveryKind::PresenceHello, "Carol")),
        1050, verifier).accepted);
    LOGOS_ASSERT_EQ(session.receive(
        roomTopic(), wire(envelope(
            "bob", "bob-key", 2, 1,
            palace::DeliveryKind::PresenceHello, "Bob")),
        1050, verifier).reason, std::string("replay-state-capacity-exceeded"));
    LOGOS_ASSERT_EQ(session.participantSnapshot().size(),
                    static_cast<std::size_t>(1));
}

LOGOS_TEST(delivery_session_restart_restores_sequences_outbox_not_live_presence) {
    const std::filesystem::path directory =
        std::filesystem::temp_directory_path()
        / "logos-palace-delivery-session-contract";
    std::filesystem::remove_all(directory);

    palace::AuthorityProjection authority;
    LOGOS_ASSERT_TRUE(authority.replaceFinalized(authoritySnapshot(), 1000));
    palace::PalaceDeliverySession original(authority);
    LOGOS_ASSERT_TRUE(original.configure(sessionConfig()));
    bringOnline(original);
    CanonicalVerifier verifier;
    CanonicalSigner signer("carol-key");

    LOGOS_ASSERT_TRUE(original.receive(
        roomTopic(), wire(envelope(
            "bob", "bob-key", 2, 1,
            palace::DeliveryKind::PresenceHello, "Bob")),
        1050, verifier).accepted);
    LOGOS_ASSERT_TRUE(original.publish(
        "request-1", palace::DeliveryKind::Speech, "one", 1050, 100,
        signer, verifier).accepted);
    LOGOS_ASSERT_TRUE(original.messagePropagated("request-1"));
    LOGOS_ASSERT_TRUE(original.publish(
        "request-2", palace::DeliveryKind::Speech, "two", 1051, 100,
        signer, verifier).accepted);

    palace::DeliverySessionStore store(directory.string());
    LOGOS_ASSERT_TRUE(store.save(original));
    LOGOS_ASSERT_TRUE(store.exists());

    palace::PalaceDeliverySession restored(authority);
    LOGOS_ASSERT_TRUE(store.load(restored));
    LOGOS_ASSERT_EQ(palace::deliverySessionStateName(restored.state()),
                    std::string("recovering"));
    LOGOS_ASSERT_EQ(restored.configuration().roomId, std::string("atrium"));
    LOGOS_ASSERT_EQ(restored.configuration().roomEpoch,
                    static_cast<std::int64_t>(9));
    LOGOS_ASSERT_TRUE(restored.participantSnapshot().empty());
    LOGOS_ASSERT_EQ(restored.outboxSize(), static_cast<std::size_t>(1));
    LOGOS_ASSERT_FALSE(restored.outboxStatus("request-1").found);

    bringOnline(restored);
    LOGOS_ASSERT_EQ(restored.eligibleOutboxCommands(1060).size(),
                    static_cast<std::size_t>(1));
    LOGOS_ASSERT_EQ(restored.receive(
        roomTopic(), wire(envelope(
            "bob", "bob-key", 2, 1,
            palace::DeliveryKind::PresenceHello, "Bob")),
        1060, verifier).reason, std::string("duplicate-or-replayed-sequence"));

    const palace::DeliverySessionTransition third = restored.publish(
        "request-3", palace::DeliveryKind::Speech, "three", 1060, 100,
        signer, verifier);
    LOGOS_ASSERT_TRUE(third.accepted);
    const palace::DeliveryEnvelopeDecode decoded =
        palace::decodeDeliveryEnvelope(std::string(
            third.commands.front().payload.begin(),
            third.commands.front().payload.end()));
    LOGOS_ASSERT_EQ(decoded.envelope.senderSequence,
                    static_cast<std::uint64_t>(3));
    std::filesystem::remove_all(directory);
}

LOGOS_TEST(delivery_room_binding_waits_for_the_projected_room_and_authority) {
    palace::AuthorityProjection authority;
    auto snapshot = authoritySnapshot();
    LOGOS_ASSERT_TRUE(authority.replaceFinalized(snapshot, 1000));
    palace::PalaceDeliverySession session(authority);
    LOGOS_ASSERT_FALSE(session.matchesRoomAlias("atrium"));
    LOGOS_ASSERT_TRUE(session.configure(sessionConfig()));
    bringOnline(session);
    LOGOS_ASSERT_TRUE(session.matchesRoomAlias("atrium"));
    LOGOS_ASSERT_FALSE(session.matchesRoomAlias("lounge"));
    LOGOS_ASSERT_TRUE(session.switchRoom("lounge", 4).accepted);
    LOGOS_ASSERT_FALSE(session.matchesRoomAlias("atrium"));
    LOGOS_ASSERT_TRUE(session.matchesRoomAlias("lounge"));
    snapshot.rooms[1].roomEpoch = 5;
    LOGOS_ASSERT_TRUE(authority.replaceFinalized(snapshot, 1001));
    LOGOS_ASSERT_FALSE(session.rebindRoom("lounge", 5).accepted);
    LOGOS_ASSERT_FALSE(session.matchesRoomAlias("lounge"));
    LOGOS_ASSERT_TRUE(session.subscriptionResult(true).accepted);
    LOGOS_ASSERT_TRUE(session.rebindRoom("lounge", 5).accepted);
    LOGOS_ASSERT_TRUE(session.matchesRoomAlias("lounge"));
    snapshot.palaceId = "palace-2";
    LOGOS_ASSERT_TRUE(authority.replaceFinalized(snapshot, 1002));
    LOGOS_ASSERT_FALSE(session.matchesRoomAlias("lounge"));
}

LOGOS_TEST(delivery_presence_and_chat_resume_immediately_after_returning_to_a_room) {
    using palace::DeliveryKind;
    palace::AuthorityProjection authority;
    LOGOS_ASSERT_TRUE(authority.replaceFinalized(authoritySnapshot(), 1000));
    auto peerConfig = sessionConfig();
    peerConfig.senderUserId = "bob";
    peerConfig.senderKeyEpoch = 2;
    palace::PalaceDeliverySession sender(authority), observer(authority);
    LOGOS_ASSERT_TRUE(sender.configure(sessionConfig()));
    LOGOS_ASSERT_TRUE(observer.configure(peerConfig));
    bringOnline(sender);
    bringOnline(observer);
    CanonicalVerifier verifier;
    CanonicalSigner signer("carol-key");
    const auto send = [&](palace::PalaceDeliverySession& participant,
                          const std::string& id, DeliveryKind kind,
                          const std::string& text, std::int64_t now) {
        auto result = participant.publish(id, kind, text, now, 120, signer, verifier);
        LOGOS_ASSERT_TRUE(result.accepted);
        LOGOS_ASSERT_EQ(result.commands.size(), std::size_t(1));
        LOGOS_ASSERT_TRUE(participant.messagePropagated(id));
        return result.commands.front();
    };
    const auto hello = send(sender, "hello", DeliveryKind::PresenceHello, "Carol", 1050);
    LOGOS_ASSERT_TRUE(observer.receive(roomTopic(), hello.payload, 1050, verifier).accepted);
    const auto before = send(sender, "before", DeliveryKind::Speech, "hello", 1051);
    LOGOS_ASSERT_TRUE(observer.receive(roomTopic(), before.payload, 1051, verifier).accepted);
    const auto originalId = observer.participantSnapshot().at(0).speechId;
    LOGOS_ASSERT_TRUE(sender.switchRoom("lounge", 4).accepted);
    LOGOS_ASSERT_TRUE(sender.subscriptionResult(true).accepted);
    const auto away = send(sender, "away", DeliveryKind::PresenceHello, "Carol", 1052);
    LOGOS_ASSERT_FALSE(observer.receive(away.contentTopic, away.payload, 1052, verifier).accepted);

    // Even a restart in Lounge must not reuse the Atrium sender's sequence.
    palace::PalaceDeliverySession returning(authority);
    LOGOS_ASSERT_TRUE(returning.restoreCanonicalState(sender.canonicalState()));
    bringOnline(returning, loungeTopic());
    LOGOS_ASSERT_TRUE(returning.switchRoom("atrium", 9).accepted);
    LOGOS_ASSERT_TRUE(returning.subscriptionResult(true).accepted);
    const auto back = send(returning, "back", DeliveryKind::PresenceHello, "Carol", 1053);
    LOGOS_ASSERT_TRUE(observer.receive(roomTopic(), back.payload, 1053, verifier).accepted);
    const auto after = send(returning, "after", DeliveryKind::Speech, "hello", 1054);
    LOGOS_ASSERT_TRUE(observer.receive(roomTopic(), after.payload, 1054, verifier).accepted);
    const auto person = observer.participantSnapshot().at(0);
    LOGOS_ASSERT_TRUE(person.speechId != originalId);
    LOGOS_ASSERT_EQ(person.recentSpeech.size(), std::size_t(2));
    LOGOS_ASSERT_FALSE(observer.receive(roomTopic(), before.payload, 1055, verifier).accepted);
}

LOGOS_TEST(delivery_session_rebinds_when_finalized_room_epoch_advances) {
    palace::AuthorityProjection authority;
    LOGOS_ASSERT_TRUE(authority.replaceFinalized(authoritySnapshot(), 1000));
    palace::PalaceDeliverySession session(authority);
    LOGOS_ASSERT_TRUE(session.configure(sessionConfig()));
    bringOnline(session);

    palace::AuthoritySnapshotV1 advanced = authoritySnapshot();
    advanced.rooms[0].roomEpoch = 11;
    LOGOS_ASSERT_TRUE(authority.replaceFinalized(advanced, 1001));

    const palace::DeliverySessionTransition rebound =
        session.rebindRoom("atrium", 11);
    LOGOS_ASSERT_TRUE(rebound.accepted);
    LOGOS_ASSERT_EQ(rebound.commands.size(), static_cast<std::size_t>(1));
    LOGOS_ASSERT_EQ(
        static_cast<int>(rebound.commands.front().kind),
        static_cast<int>(palace::DeliverySessionCommandKind::Subscribe));
    LOGOS_ASSERT_EQ(
        rebound.commands.front().contentTopic,
        palace::deriveRoomTopic("logos.test", "palace-1", "atrium", 11));
    LOGOS_ASSERT_EQ(session.configuration().roomEpoch,
                    static_cast<std::int64_t>(11));
    LOGOS_ASSERT_TRUE(session.subscriptionResult(true).accepted);
    LOGOS_ASSERT_EQ(palace::deliverySessionStateName(session.state()),
                    std::string("online"));
}

LOGOS_TEST(delivery_session_restart_can_wait_for_authority_before_rebinding) {
    const std::filesystem::path directory =
        std::filesystem::temp_directory_path()
        / "logos-palace-delivery-session-authority-rebind";
    std::filesystem::remove_all(directory);

    palace::AuthorityProjection authority;
    LOGOS_ASSERT_TRUE(authority.replaceFinalized(authoritySnapshot(), 1000));
    palace::PalaceDeliverySession original(authority);
    LOGOS_ASSERT_TRUE(original.configure(sessionConfig()));
    palace::DeliverySessionStore store(directory.string());
    LOGOS_ASSERT_TRUE(store.save(original));

    palace::AuthorityProjection pendingAuthority;
    palace::PalaceDeliverySession restored(pendingAuthority);
    LOGOS_ASSERT_TRUE(store.load(restored));
    LOGOS_ASSERT_TRUE(restored.hasConfiguration());
    LOGOS_ASSERT_FALSE(restored.configurationMatchesAuthority());

    LOGOS_ASSERT_TRUE(
        pendingAuthority.replaceFinalized(authoritySnapshot(), 1001));
    LOGOS_ASSERT_TRUE(restored.configurationMatchesAuthority());
    std::filesystem::remove_all(directory);
}

LOGOS_TEST(delivery_session_restart_rebuilds_placeholder_and_presence_checkpoint) {
    const std::filesystem::path directory =
        std::filesystem::temp_directory_path()
        / "logos-palace-delivery-reorder-restart-contract";
    std::filesystem::remove_all(directory);

    palace::AuthorityProjection authority;
    LOGOS_ASSERT_TRUE(authority.replaceFinalized(authoritySnapshot(), 1000));
    CanonicalVerifier verifier;

    palace::PalaceDeliverySession original(authority);
    LOGOS_ASSERT_TRUE(original.configure(sessionConfig()));
    bringOnline(original);
    LOGOS_ASSERT_TRUE(original.receive(
        roomTopic(), wire(envelope(
            "bob", "bob-key", 2, 38,
            palace::DeliveryKind::PresenceHello, "Bob")),
        1050, verifier).accepted);
    palace::DeliverySessionStore store(directory.string());
    LOGOS_ASSERT_TRUE(store.save(original));

    palace::PalaceDeliverySession placeholderRestore(authority);
    LOGOS_ASSERT_TRUE(store.load(placeholderRestore));
    bringOnline(placeholderRestore);
    LOGOS_ASSERT_TRUE(placeholderRestore.receive(
        roomTopic(), wire(envelope(
            "bob", "bob-key", 2, 39,
            palace::DeliveryKind::Motion, "x=125;y=250")),
        1060, verifier).accepted);
    auto placeholder = placeholderRestore.participantSnapshot();
    LOGOS_ASSERT_EQ(placeholder.size(), static_cast<std::size_t>(1));
    LOGOS_ASSERT_FALSE(placeholder.front().present);
    LOGOS_ASSERT_TRUE(placeholder.front().hasMotion);
    LOGOS_ASSERT_TRUE(placeholderRestore.receive(
        roomTopic(), wire(envelope(
            "bob", "bob-key", 2, 40,
            palace::DeliveryKind::PresenceHello, "Bob")),
        1060, verifier).accepted);
    placeholder = placeholderRestore.participantSnapshot();
    LOGOS_ASSERT_TRUE(placeholder.front().present);
    LOGOS_ASSERT_TRUE(placeholder.front().hasMotion);
    LOGOS_ASSERT_EQ(
        placeholder.front().motionX, static_cast<std::int64_t>(125));

    palace::PalaceDeliverySession checkpointRestore(authority);
    LOGOS_ASSERT_TRUE(store.load(checkpointRestore));
    bringOnline(checkpointRestore);
    LOGOS_ASSERT_TRUE(checkpointRestore.receive(
        roomTopic(), wire(envelope(
            "bob", "bob-key", 2, 40,
            palace::DeliveryKind::PresenceHello, "Bob")),
        1060, verifier).accepted);
    LOGOS_ASSERT_EQ(
        checkpointRestore.receive(
            roomTopic(), wire(envelope(
                "bob", "bob-key", 2, 39,
                palace::DeliveryKind::Motion, "x=125;y=250")),
            1060, verifier).reason,
        std::string("duplicate-or-replayed-sequence"));

    std::filesystem::remove_all(directory);
}

LOGOS_TEST(delivery_session_corrupt_restore_fails_without_partial_mutation) {
    const std::filesystem::path directory =
        std::filesystem::temp_directory_path()
        / "logos-palace-delivery-session-corrupt-contract";
    std::filesystem::remove_all(directory);

    palace::AuthorityProjection authority;
    LOGOS_ASSERT_TRUE(authority.replaceFinalized(authoritySnapshot(), 1000));
    palace::PalaceDeliverySession session(authority);
    LOGOS_ASSERT_TRUE(session.configure(sessionConfig()));
    const std::string safeState = session.canonicalState();
    LOGOS_ASSERT_FALSE(session.restoreCanonicalState(
        safeState + "ingress;zz;1\n"));
    LOGOS_ASSERT_EQ(session.canonicalState(), safeState);
    LOGOS_ASSERT_EQ(palace::deliverySessionStateName(session.state()),
                    std::string("offline"));

    palace::DeliverySessionStore store(directory.string());
    LOGOS_ASSERT_TRUE(store.save(session));
    {
        std::ofstream output(
            directory / "delivery-session-v1",
            std::ios::binary | std::ios::trunc);
        output << std::string(64U, '0') << '\n' << safeState;
    }
    LOGOS_ASSERT_FALSE(store.load(session));
    LOGOS_ASSERT_EQ(session.canonicalState(), safeState);
    LOGOS_ASSERT_EQ(palace::deliverySessionStateName(session.state()),
                    std::string("offline"));
    std::filesystem::remove_all(directory);
}
