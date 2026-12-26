#include <logos_test.h>

#include <algorithm>
#include <string>
#include <vector>

#include "palace_community.h"
#include "palace_delivery_acceptance_fixture.h"
#include "palace_delivery_session.h"

namespace {

using palace::DeliveryKind;

constexpr std::int64_t kNow = 1050;

palace::DeliveryPolicy roomPolicy(const palace::AuthorityProjection& authority,
                                  const std::string& room = "atrium")
{
    palace::DeliveryPolicy policy;
    policy.authority = &authority;
    policy.networkId = "logos.test";
    policy.palaceId = authority.palaceId();
    policy.roomId = room;
    policy.roomEpoch = authority.roomEpoch(room);
    policy.now = kNow;
    return policy;
}

struct Peer {
    palace::DeliveryAcceptanceIdentity identity;
    palace::PalaceDeliverySession session;
    std::string topic;
    unsigned next = 0;

    Peer(palace::AuthorityProjection& authority, const std::string& user,
         const std::string& room = "atrium")
        : session(authority)
    {
        LOGOS_ASSERT_TRUE(palace::deliveryAcceptanceIdentity(user, identity));
        const auto policy = roomPolicy(authority, room);
        const palace::DeliverySessionConfigV1 config{
            policy.networkId, policy.palaceId, policy.roomId, policy.roomEpoch,
            identity.userId, identity.keyEpoch};
        topic = palace::deriveRoomTopic(
            policy.networkId, policy.palaceId, policy.roomId, policy.roomEpoch);
        LOGOS_ASSERT_TRUE(session.configure(config));
        LOGOS_ASSERT_TRUE(session.start().accepted);
        LOGOS_ASSERT_TRUE(session.callbacksRegistered(true).accepted);
        LOGOS_ASSERT_TRUE(session.nodeStarted(true).accepted);
        const auto connected = session.connectionStateChanged(
            palace::DeliveryConnectionState::Connected);
        LOGOS_ASSERT_TRUE(connected.accepted);
        LOGOS_ASSERT_EQ(connected.commands.at(0).contentTopic, topic);
        LOGOS_ASSERT_TRUE(session.subscriptionResult(true).accepted);
    }

    void send(Peer& destination, DeliveryKind kind, const std::string& payload)
    {
        const std::string request = "send-" + std::to_string(++next);
        palace::Ed25519EnvelopeVerifier verifier;
        const auto outgoing = session.publish(request, kind, payload, kNow + next,
                                              60, identity.signer, verifier);
        LOGOS_ASSERT_TRUE(outgoing.accepted);
        LOGOS_ASSERT_EQ(outgoing.commands.size(), std::size_t(1));
        const auto& message = outgoing.commands.front();
        LOGOS_ASSERT_EQ(message.contentTopic, destination.topic);
        LOGOS_ASSERT_TRUE(destination.session.receive(
            message.contentTopic, message.payload, kNow + next, verifier).accepted);
        LOGOS_ASSERT_TRUE(session.messagePropagated(request));
    }

    palace::DeliveryParticipantProjectionV1 participant(const std::string& user) const
    {
        const auto projection = session.participantSnapshot();
        const auto found = std::find_if(projection.begin(), projection.end(),
            [&](const auto& entry) { return entry.userId == user; });
        LOGOS_ASSERT_TRUE(found != projection.end());
        return *found;
    }
};

palace::CommunityRoom createRoom(const palace::DeliveryPolicy& policy, const Peer& owner,
                                 const std::string& name, const std::string& theme)
{
    return palace::CommunityRoom::create(policy, owner.identity.userId, owner.identity.keyEpoch,
                                        name, theme, owner.identity.signer);
}

palace::DeliverySessionReceive receiveHello(Peer& receiver, const Peer& sender,
                                            const palace::DeliveryPolicy& scope,
                                            const std::string& payload)
{
    palace::PalaceDeliveryEnvelopeV1 message;
    message.networkId = scope.networkId;
    message.palaceId = scope.palaceId;
    message.roomId = scope.roomId;
    message.roomEpoch = scope.roomEpoch;
    message.senderUserId = sender.identity.userId;
    message.senderKeyEpoch = sender.identity.keyEpoch;
    message.senderSequence = 1;
    message.kind = DeliveryKind::PresenceHello;
    message.createdAt = kNow;
    message.expiresAt = kNow + 60;
    message.payload = payload;
    message.signature = sender.identity.signer.sign(palace::canonicalDeliveryEnvelope(message));
    const std::string encoded = palace::encodeDeliveryEnvelope(message);
    palace::Ed25519EnvelopeVerifier verifier;
    return receiver.session.receive(receiver.topic,
        std::vector<std::uint8_t>(encoded.begin(), encoded.end()), kNow, verifier);
}

} // namespace

LOGOS_TEST(community_room_signed_presence_and_avatar_layers_round_trip) {
    palace::AuthorityProjection authority;
    LOGOS_ASSERT_TRUE(palace::bootstrapDeliveryAcceptanceAuthority(authority));
    Peer alice(authority, "alice");
    Peer bob(authority, "bob");
    palace::SocialPresence presence;
    presence.displayName = "Alice";
    presence.room = createRoom(roomPolicy(authority), alice, "Night garden", "forest");
    LOGOS_ASSERT_EQ(presence.room.id.size(), std::size_t(64));
    for (std::size_t index = 0; index < palace::kAvatarLayers.size(); ++index) {
        LOGOS_ASSERT_TRUE(presence.avatar.set(palace::kAvatarLayers[index],
            std::string(256, "1359"[index]), true));
    }
    alice.send(bob, DeliveryKind::PresenceHello, presence.encode());
    const auto initial = bob.participant("alice");
    LOGOS_ASSERT_EQ(initial.displayName, "Alice");
    LOGOS_ASSERT_EQ(initial.community.id, presence.room.id);
    LOGOS_ASSERT_EQ(initial.community.ownerId, "alice");
    LOGOS_ASSERT_EQ(initial.community.name, "Night garden");
    LOGOS_ASSERT_EQ(initial.community.theme, "forest");
    LOGOS_ASSERT_TRUE(initial.avatar.pixels == presence.avatar.pixels);
    LOGOS_ASSERT_EQ(initial.avatar.hidden, 0U);

    LOGOS_ASSERT_TRUE(presence.avatar.set("head", presence.avatar.pixels[1], false));
    alice.send(bob, DeliveryKind::PresenceHello, presence.encode());
    LOGOS_ASSERT_EQ(bob.participant("alice").avatar.hidden, 2U);
    LOGOS_ASSERT_EQ(bob.participant("alice").avatar.pixels[1], std::string(256, '3'));
    LOGOS_ASSERT_TRUE(presence.avatar.set("head", "", false));
    alice.send(bob, DeliveryKind::PresenceHello, presence.encode());
    LOGOS_ASSERT_EQ(bob.participant("alice").avatar.hidden, 0U);
    LOGOS_ASSERT_TRUE(bob.participant("alice").avatar.pixels[1].empty());
    LOGOS_ASSERT_EQ(bob.participant("alice").avatar.pixels[2], std::string(256, '5'));
}

LOGOS_TEST(community_room_accepts_relay_after_creator_leaves_and_rejects_wrong_parent) {
    palace::AuthorityProjection authority;
    LOGOS_ASSERT_TRUE(palace::bootstrapDeliveryAcceptanceAuthority(authority));
    Peer alice(authority, "alice");
    Peer bob(authority, "bob");
    Peer carol(authority, "carol");
    const auto scope = roomPolicy(authority);
    palace::SocialPresence presence;
    presence.displayName = "Alice";
    presence.room = createRoom(scope, alice, "Independent room", "ocean");
    alice.send(bob, DeliveryKind::PresenceHello, presence.encode());
    const auto descriptor = bob.participant("alice").community;
    alice.send(bob, DeliveryKind::PresenceBye, "");
    LOGOS_ASSERT_TRUE(bob.session.participantSnapshot().empty());

    presence.displayName = "Bob";
    presence.room = descriptor;
    bob.send(carol, DeliveryKind::PresenceHello, presence.encode());
    LOGOS_ASSERT_EQ(carol.session.participantSnapshot().size(), std::size_t(1));
    LOGOS_ASSERT_EQ(carol.participant("bob").community.id, descriptor.id);
    LOGOS_ASSERT_EQ(carol.participant("bob").community.ownerId, "alice");

    Peer fresh(authority, "carol");
    presence.room.name = "Renamed without owner";
    LOGOS_ASSERT_FALSE(receiveHello(fresh, bob, scope, presence.encode()).accepted);
    LOGOS_ASSERT_TRUE(fresh.session.participantSnapshot().empty());

    Peer wrongParent(authority, "carol", "lounge");
    presence.room = descriptor;
    LOGOS_ASSERT_FALSE(receiveHello(wrongParent, bob, roomPolicy(authority, "lounge"),
                                   presence.encode()).accepted);
    LOGOS_ASSERT_TRUE(wrongParent.session.participantSnapshot().empty());
}

LOGOS_TEST(community_room_membership_change_clears_old_live_projection) {
    palace::AuthorityProjection authority;
    LOGOS_ASSERT_TRUE(palace::bootstrapDeliveryAcceptanceAuthority(authority));
    Peer alice(authority, "alice");
    Peer bob(authority, "bob");

    alice.send(bob, DeliveryKind::PresenceHello, "Alice <plain>");
    alice.send(bob, DeliveryKind::Motion, "x=100;y=90");
    alice.send(bob, DeliveryKind::Speech, "Public from the parent room");
    alice.send(bob, DeliveryKind::Speech, "/draw pen 1 5 100200");
    const auto before = bob.participant("alice");
    LOGOS_ASSERT_EQ(before.displayName, "Alice <plain>");
    LOGOS_ASSERT_TRUE(before.community.id.empty());
    LOGOS_ASSERT_TRUE(before.hasMotion);
    LOGOS_ASSERT_FALSE(before.speech.empty());
    LOGOS_ASSERT_EQ(before.drawings.size(), std::size_t(1));

    palace::SocialPresence presence;
    presence.displayName = "Alice";
    presence.room = createRoom(roomPolicy(authority), alice, "Another room", "plum");
    alice.send(bob, DeliveryKind::PresenceHello, presence.encode());
    const auto joined = bob.participant("alice");
    LOGOS_ASSERT_EQ(joined.community.id, presence.room.id);
    LOGOS_ASSERT_FALSE(joined.hasMotion);
    LOGOS_ASSERT_TRUE(joined.speech.empty());
    LOGOS_ASSERT_TRUE(joined.speechId.empty());
    LOGOS_ASSERT_TRUE(joined.recentSpeech.empty());
    LOGOS_ASSERT_TRUE(joined.drawings.empty());

    alice.send(bob, DeliveryKind::Speech, "In the community room");
    alice.send(bob, DeliveryKind::PresenceHello, "Alice");
    const auto returned = bob.participant("alice");
    LOGOS_ASSERT_TRUE(returned.community.id.empty());
    LOGOS_ASSERT_TRUE(returned.speech.empty());
    LOGOS_ASSERT_TRUE(returned.recentSpeech.empty());
}

LOGOS_TEST(community_room_and_avatar_reject_invalid_inputs_without_partial_mutation) {
    palace::AuthorityProjection authority;
    LOGOS_ASSERT_TRUE(palace::bootstrapDeliveryAcceptanceAuthority(authority));
    const Peer alice(authority, "alice");
    const auto scope = roomPolicy(authority);
    for (const auto& name : {std::string{}, std::string(37, 'x'), std::string(" leading"),
                            std::string("trailing "), std::string("line\nbreak"),
                            std::string("broken\xc3")}) {
        LOGOS_ASSERT_TRUE(createRoom(scope, alice, name, "classic").id.empty());
    }
    LOGOS_ASSERT_TRUE(createRoom(scope, alice, "Valid name", "unknown").id.empty());
    LOGOS_ASSERT_FALSE(createRoom(scope, alice, std::string(36, 'x'), "dusk").id.empty());

    palace::AvatarLayers avatar;
    const std::string pixels(256, 'f');
    LOGOS_ASSERT_TRUE(avatar.set("face", pixels, false));
    const auto previous = avatar.encode();
    LOGOS_ASSERT_FALSE(avatar.set("hair", pixels, true));
    LOGOS_ASSERT_FALSE(avatar.set("face", std::string(257, 'f'), true));
    LOGOS_ASSERT_FALSE(avatar.set("face", std::string(256, 'z'), true));
    LOGOS_ASSERT_FALSE(palace::AvatarLayers::decode("0\x1f" "bad", avatar));
    LOGOS_ASSERT_EQ(avatar.encode(), previous);

    palace::SocialPresence presence;
    LOGOS_ASSERT_TRUE(palace::SocialPresence::decode("Legacy nickname :)", scope, presence));
    LOGOS_ASSERT_EQ(presence.displayName, "Legacy nickname :)");
    LOGOS_ASSERT_FALSE(palace::SocialPresence::decode(
        std::string(palace::kMaxSocialPresence + 1, 'x'), scope, presence));
    LOGOS_ASSERT_FALSE(palace::SocialPresence::decode("\x1f" "LP9\x1f" "Unknown", scope, presence));
    LOGOS_ASSERT_EQ(presence.displayName, "Legacy nickname :)");
}

LOGOS_TEST(community_projection_rebinds_participant_on_delivery_key_rotation) {
    palace::AuthorityProjection authority;
    LOGOS_ASSERT_TRUE(palace::bootstrapDeliveryAcceptanceAuthority(authority));
    Peer alice(authority, "alice");
    Peer bob(authority, "bob");
    Peer charlie(authority, "carol");
    const auto scope = roomPolicy(authority);
    alice.send(bob, DeliveryKind::PresenceHello, "Alice");
    alice.send(bob, DeliveryKind::Motion, "x=100;y=90");
    // This observer joins at a later signed presence checkpoint.
    alice.send(charlie, DeliveryKind::PresenceHello, "Alice");
    alice.send(charlie, DeliveryKind::Speech, "/face angry blue");
    alice.send(charlie, DeliveryKind::Speech, "Old key");
    LOGOS_ASSERT_TRUE(bob.participant("alice").hasMotion);
    LOGOS_ASSERT_EQ(charlie.participant("alice").face, "angry");
    LOGOS_ASSERT_EQ(charlie.participant("alice").speech, "Old key");

    palace::Ed25519KeyPair rotated;
    LOGOS_ASSERT_TRUE(palace::Ed25519KeyPair::generate(rotated));
    palace::AuthoritySnapshotV1 snapshot;
    snapshot.palaceId = scope.palaceId;
    snapshot.ownerUserId = "alice";
    snapshot.entryRoomId = scope.roomId;
    snapshot.rooms = {{scope.roomId, false, "", scope.roomEpoch}};
    snapshot.users = {
        {"alice", rotated.publicKey(), alice.identity.keyEpoch + 1},
        {"bob", bob.identity.signer.publicKey(), bob.identity.keyEpoch},
        {"carol", charlie.identity.signer.publicKey(), charlie.identity.keyEpoch}
    };
    LOGOS_ASSERT_TRUE(authority.replaceFinalized(snapshot, kNow));
    LOGOS_ASSERT_TRUE(bob.session.reconcileAuthority());
    LOGOS_ASSERT_TRUE(bob.session.participantSnapshot().empty());

    // The signed hello also rebinds the projection when it arrives before
    // the observer explicitly reconciles the new authority snapshot.
    alice.identity.signer = std::move(rotated);
    ++alice.identity.keyEpoch;
    LOGOS_ASSERT_TRUE(receiveHello(charlie, alice, scope, "Alice rotated").accepted);
    const auto current = charlie.participant("alice");
    LOGOS_ASSERT_EQ(current.keyEpoch, alice.identity.keyEpoch);
    LOGOS_ASSERT_EQ(current.displayName, "Alice rotated");
    LOGOS_ASSERT_EQ(current.face, "happy");
    LOGOS_ASSERT_EQ(current.faceColor, "yellow");
    LOGOS_ASSERT_TRUE(current.speech.empty());
    LOGOS_ASSERT_TRUE(current.recentSpeech.empty());
}

LOGOS_TEST(community_invitation_works_offline_in_the_same_verified_parent_only) {
    palace::AuthorityProjection authority;
    LOGOS_ASSERT_TRUE(palace::bootstrapDeliveryAcceptanceAuthority(authority));
    Peer bob(authority, "bob");
    const auto scope = roomPolicy(authority);
    const auto room = createRoom(scope, bob, "Café 🌙", "plum");
    const auto code = room.invite();
    palace::Ed25519EnvelopeVerifier verifier;
    LOGOS_ASSERT_TRUE(code.rfind("palace-room:", 0) == 0);
    LOGOS_ASSERT_EQ(palace::CommunityRoom::fromInvite(code, scope, verifier).id, room.id);
    auto forged = room;
    forged.name = "Another room";
    LOGOS_ASSERT_TRUE(palace::CommunityRoom::fromInvite(forged.invite(), scope, verifier).id.empty());
    LOGOS_ASSERT_TRUE(palace::CommunityRoom::fromInvite(code, roomPolicy(authority, "lounge"), verifier).id.empty());
    LOGOS_ASSERT_TRUE(palace::CommunityRoom::fromInvite(code + "!", scope, verifier).id.empty());
    LOGOS_ASSERT_TRUE(palace::CommunityRoom::fromInvite(std::string(901, 'x'), scope, verifier).id.empty());
}
