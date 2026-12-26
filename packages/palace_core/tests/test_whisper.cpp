#include <logos_test.h>

#include "palace_delivery_identity_store.h"
#include "palace_delivery_session.h"
#include "palace_identity.h"

#include <chrono>
#include <filesystem>

namespace {
using namespace palace;

struct Peer {
    PalaceDeliveryIdentity identity;
    PalaceDeliverySession session;
    std::filesystem::path path;

    Peer(AuthorityProjection& authority, std::string name)
        : session(authority)
    {
        path = std::filesystem::temp_directory_path()
            / ("palace-whisper-" + name
                + std::to_string(std::chrono::steady_clock::now().time_since_epoch().count()));
        LOGOS_ASSERT_TRUE(PalaceDeliveryIdentity::create(path.string(), { name, name, 1 }, identity)
            == DeliveryIdentityOpenStatus::Created);
    }
    ~Peer()
    {
        std::error_code error;
        std::filesystem::remove_all(path, error);
    }

    void connect()
    {
        LOGOS_ASSERT_TRUE(
            session.configure({ "network", "palace", "atrium", 9, identity.accountId(), 1 }));
        LOGOS_ASSERT_TRUE(session.start().accepted);
        LOGOS_ASSERT_TRUE(session.callbacksRegistered(true).accepted);
        LOGOS_ASSERT_TRUE(session.nodeStarted(true).accepted);
        LOGOS_ASSERT_TRUE(
            session.connectionStateChanged(DeliveryConnectionState::Connected).accepted);
        LOGOS_ASSERT_TRUE(session.subscriptionResult(true).accepted);
    }
};
}

LOGOS_TEST(whisper_only_endpoints_read_authenticated_room_bound_private_text)
{
    using namespace palace;
    AuthorityProjection authority;
    Peer alice(authority, "alice"), bob(authority, "bob"), carol(authority, "carol");
    AuthoritySnapshotV1 snapshot;
    snapshot.palaceId = "palace";
    snapshot.ownerUserId = "alice";
    snapshot.entryRoomId = "atrium";
    snapshot.rooms = { { "atrium", false, "", 9 }, { "lounge", false, "", 4 } };
    for (auto* peer : { &alice, &bob, &carol })
        snapshot.users.push_back({ peer->identity.accountId(), peer->identity.publicKey(), 1 });
    LOGOS_ASSERT_TRUE(authority.replaceFinalized(snapshot, 1000));
    Ed25519EnvelopeVerifier verifier;
    for (auto* peer : { &alice, &bob, &carol })
        peer->connect();

    const auto publish = [&](Peer& peer, const std::string& request, DeliveryKind kind,
                             const std::string& payload) {
        auto action
            = peer.session.publish(request, kind, payload, 1050, 120, peer.identity, verifier);
        LOGOS_ASSERT_TRUE(action.accepted);
        LOGOS_ASSERT_TRUE(peer.session.messagePropagated(request));
        return action.commands.at(0);
    };
    const auto receive = [&](Peer& peer, const DeliverySessionCommand& cmd) {
        return peer.session.receive(cmd.contentTopic, cmd.payload, 1051, verifier);
    };
    for (auto* source : { &alice, &bob, &carol }) {
        auto hello = publish(
            *source, "hello", DeliveryKind::PresenceHello, source->identity.displayName());
        for (auto* target : { &alice, &bob, &carol })
            LOGOS_ASSERT_TRUE(receive(*target, hello).accepted);
    }
    const std::string text = "quiet café";
    const std::string context(64, 'e');
    auto send = alice.session.publishWhisper(
        "whisper", "bob", text, context, 1051, 10, alice.identity, verifier);
    LOGOS_ASSERT_TRUE(send.accepted);
    const auto& whisper = send.commands.at(0);
    const std::string wire(whisper.payload.begin(), whisper.payload.end());
    LOGOS_ASSERT_TRUE(wire.find(text) == std::string::npos);
    LOGOS_ASSERT_TRUE(wire.find(context) == std::string::npos);
    LOGOS_ASSERT_TRUE(alice.session.canonicalState().find(text) == std::string::npos);
    LOGOS_ASSERT_TRUE(alice.session.messagePropagated("whisper"));
    auto publicChat = publish(alice, "speech", DeliveryKind::Speech, "public");
    for (auto* target : { &alice, &bob, &carol }) {
        LOGOS_ASSERT_TRUE(receive(*target, publicChat).accepted);
        LOGOS_ASSERT_TRUE(receive(*target, whisper).accepted);
        LOGOS_ASSERT_FALSE(receive(*target, whisper).accepted);
        const auto person = target->session.participantSnapshot().at(0);
        LOGOS_ASSERT_EQ(person.speech, "public");
        LOGOS_ASSERT_EQ(person.recentSpeech.size(), std::size_t(1));
    }
    for (auto* entitled : { &alice, &bob }) {
        const auto inbox = entitled->session.privateInbox(entitled->identity, 1051);
        LOGOS_ASSERT_EQ(inbox.size(), std::size_t(1));
        LOGOS_ASSERT_EQ(inbox.at(0).senderId, "alice");
        LOGOS_ASSERT_EQ(inbox.at(0).recipientId, "bob");
        LOGOS_ASSERT_EQ(inbox.at(0).text, text);
        LOGOS_ASSERT_EQ(inbox.at(0).context, context);
        LOGOS_ASSERT_TRUE(entitled->session.privateInbox(carol.identity, 1051).empty());
        LOGOS_ASSERT_TRUE(entitled->session.privateInbox(entitled->identity, 1062).empty());
    }
    LOGOS_ASSERT_TRUE(carol.session.privateInbox(carol.identity, 1051).empty());
    auto envelope = decodeDeliveryEnvelope(wire).envelope;
    const auto address = parseWhisperAddress(envelope.payload).value();
    LOGOS_ASSERT_FALSE(carol.identity
            .decryptWhisperBox(
                alice.identity.publicKey(), envelope.payload.substr(address.boxOffset))
            .has_value());

    // The outer envelope is properly signed, but the box is bound to its original sequence.
    envelope.senderSequence = 4;
    envelope.signature = alice.identity.sign(canonicalDeliveryEnvelope(envelope));
    auto altered = encodeDeliveryEnvelope(envelope);
    LOGOS_ASSERT_TRUE(bob.session
            .receive(whisper.contentTopic, { altered.begin(), altered.end() }, 1051, verifier)
            .accepted);
    LOGOS_ASSERT_EQ(bob.session.privateInbox(bob.identity, 1051).size(), std::size_t(1));
    envelope.senderSequence = 5;
    envelope.payload.back() = envelope.payload.back() == '7' ? '8' : '7';
    envelope.signature = alice.identity.sign(canonicalDeliveryEnvelope(envelope));
    altered = encodeDeliveryEnvelope(envelope);
    LOGOS_ASSERT_TRUE(bob.session
            .receive(whisper.contentTopic, { altered.begin(), altered.end() }, 1051, verifier)
            .accepted);
    LOGOS_ASSERT_EQ(bob.session.privateInbox(bob.identity, 1051).size(), std::size_t(1));

    LOGOS_ASSERT_FALSE(
        alice.session.publishWhisper("bad", "bob", text, "", 1051, 10, carol.identity, verifier)
            .accepted);
    LOGOS_ASSERT_FALSE(
        alice.session.publishWhisper("bad", "nobody", text, "", 1051, 10, alice.identity, verifier)
            .accepted);
    LOGOS_ASSERT_FALSE(alice.session
            .publishWhisper(
                "bad", "bob", std::string(281, 'a'), "", 1051, 10, alice.identity, verifier)
            .accepted);
    LOGOS_ASSERT_FALSE(alice.session
            .publishWhisper(
                "bad", "bob", text, std::string(65, 'z'), 1051, 10, alice.identity, verifier)
            .accepted);
    for (const auto& malformed : {std::string("broken\xc3"), std::string("overlong\xc0\x81"),
                                  std::string("control\xc2\x85"),
                                  std::string("override\xe2\x80\xae"),
                                  std::string("contains\nnewline")}) {
        LOGOS_ASSERT_FALSE(alice.session.publishWhisper(
            "malformed", "bob", malformed, context, 1051, 10, alice.identity, verifier).accepted);
    }
    LOGOS_ASSERT_FALSE(alice.session.publishWhisper(
        "invalid-context", "bob", text, std::string(64, 'G'), 1051, 10, alice.identity, verifier).accepted);
    std::string unicodeBoundary;
    for (int index = 0; index < 70; ++index)
        unicodeBoundary += "\xf0\x9f\x8c\xba";
    LOGOS_ASSERT_TRUE(alice.session.publishWhisper(
        "unicode-boundary", "bob", unicodeBoundary, "", 1051, 10, alice.identity, verifier).accepted);
    LOGOS_ASSERT_FALSE(alice.session.publishWhisper(
        "beyond-boundary", "bob", unicodeBoundary + "a", context, 1051, 10, alice.identity, verifier).accepted);
    LOGOS_ASSERT_TRUE(bob.session.switchRoom("lounge", 4).accepted);
    LOGOS_ASSERT_TRUE(bob.session.privateInbox(bob.identity, 1051).empty());
    alice.session.expireTransient(1062);
    LOGOS_ASSERT_TRUE(alice.session.privateInbox(alice.identity, 1062).empty());
}
