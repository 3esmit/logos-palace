import assert from "node:assert/strict";

// Run against the active Basecamp windows. Never copy an invitation,
// participant ID or message body into the public result.
export async function exerciseSocialUi(sessions, roots) {
  const { creator, bob, carol } = sessions;
  const peers = [creator, bob, carol];
  const root = (peer) => roots[peer.label];
  const state = (peer) => peer.properties(root(peer));
  const wait = (peer, check, label) => peer.waitForProperty(root(peer), check, label, 45_000);
  const click = (peer, name) => peer.clickNamed("palace" + name, name);
  async function fill(peer, name, value) {
    const id = await peer.findOne("objectName", "palace" + name, name);
    await peer.setProperty(id, "text", value);
  }
  async function inspect(peer, expression) {
    const reply = await peer.inspector.send("evaluate", { objectId: root(peer), expression });
    assert.equal(reply.ok, true);
    return reply.result;
  }
  async function rooms(peer) {
    if (!(await state(peer)).roomListOpen) await click(peer, "ToolboxRooms");
  }
  const initial = await Promise.all(peers.map(state));
  assert.equal(new Set(initial.map((s) => s.localUserId)).size, 3);
  assert.equal(new Set(initial.map((s) => s.palaceId)).size, 1);
  for (const peer of peers) {
    await wait(peer, (s) => s.roomUsable && s.participantCount === 3 && !s.communityRoomId,
      "three distinct participants in the parent");
  }
  const fromId = initial[0].localUserId;
  const recipientId = initial[1].localUserId;
  const marker = "Private " + Date.now();
  const contains = "privateMessages.some(m => m.text === " + JSON.stringify(marker) + ")";
  await creator.invokeRootMethod(root(creator), "openWhisper", [recipientId]);
  await fill(creator, "WhisperInput", marker);
  await click(creator, "WhisperSend");
  await bob.app.waitFor(async () => {
    assert.equal(await inspect(bob, contains), true);
  }, { timeout: 30_000, description: "private delivery" });
  assert.equal(await inspect(creator, contains), true);
  assert.equal(await inspect(carol, contains), false);
  for (const peer of peers) assert.ok(!(await state(peer)).participantProjection.includes(marker));
  await bob.invokeRootMethod(root(bob), "openWhisper", [fromId]);
  assert.equal(await inspect(bob, "unreadWhispers.length"), 0);
  await bob.screenshot("social-private.png");
  for (const peer of [creator, bob]) await click(peer, "WhisperClose");

  const avatar = (s) => JSON.parse(s.participantProjection).find(
    (person) => person.userId === initial[2].localUserId,
  );
  await click(carol, "AvatarToggle");
  for (const layer of ["head", "eyes", "body", "face"]) {
    await click(carol, "AvatarLayer-" + layer);
    const before = avatar(await state(carol)).avatarLayers?.[layer];
    if (!before) {
      await click(carol, "AvatarStarter");
      await click(carol, "AvatarPublish");
    }
    await wait(carol, (s) => avatar(s)?.avatarLayers?.[layer]?.length === 256, "publish " + layer);
  }
  const expected = avatar(await state(carol)).avatarLayers;
  for (const peer of [creator, bob]) {
    await wait(peer, (s) => Object.entries(expected).every(
      ([layer, art]) => avatar(s)?.avatarLayers?.[layer] === art,
    ), "matching remote layers");
  }
  await click(carol, "AvatarLayer-eyes");
  const hidden = (s) => avatar(s)?.hiddenLayers?.includes("eyes");
  const wasHidden = hidden(await state(carol));
  for (const target of [!wasHidden, wasHidden]) {
    await click(carol, "AvatarWearToggle");
    for (const peer of peers) {
      await wait(peer, (s) => hidden(s) === target, "synchronized accessory visibility");
    }
  }
  await carol.screenshot("social-avatar.png");
  await click(carol, "AvatarEditorClose");

  await rooms(bob);
  await fill(bob, "CommunityName", "Jardim " + Date.now());
  await click(bob, "CommunityCreate");
  const room = await wait(bob, (s) => !!s.communityInvite && !!s.communityRoomId, "room creation");
  const enter = "CommunityEnter-" + room.communityRoomId;
  await rooms(creator);
  await click(creator, enter);
  await wait(creator, (s) => s.communityRoomId === room.communityRoomId && s.participantCount === 2,
    "two visitors in community room");
  await wait(carol, (s) => !s.communityRoomId && s.participantCount === 1, "parent roster isolation");
  await creator.screenshot("social-room.png");
  for (const peer of [creator, bob]) {
    assert.equal(await inspect(peer, contains), false);
    await rooms(peer);
    await click(peer, "CommunityLeave");
  }
  for (const peer of peers) {
    await wait(peer, (s) => !s.communityRoomId && s.participantCount === 3, "return to parent");
  }
  assert.equal(await inspect(bob, contains), true);
  assert.equal(await inspect(bob, "unreadWhispers.length"), 0);
  await rooms(creator);
  const existingButton = await creator.findOne("objectName", "palace" + enter, "saved room");
  await rooms(carol);
  await click(carol, "CommunityInviteToggle");
  const code = room.communityInvite;
  const changed = code.slice(0, -12) + (code.at(-12) === "A" ? "B" : "A") + code.slice(-11);
  await fill(carol, "CommunityInviteInput", changed);
  await click(carol, "CommunityInviteEnter");
  await wait(carol, (s) => !!s.communityRoomError && !s.communityRoomId, "reject altered room code");
  await fill(carol, "CommunityInviteInput", room.communityInvite);
  await click(carol, "CommunityInviteEnter");
  await wait(carol, (s) => s.communityRoomId === room.communityRoomId, "reopen empty room by code");
  // The same control must survive a live occupancy change between finding
  // the bookmark and clicking it.
  await wait(creator, (s) => s.participantCount === 2, "received room occupancy change");
  await creator.clickObject(existingButton, "enter after live occupancy update");
  await wait(creator, (s) => s.communityRoomId === room.communityRoomId, "enter saved room");
  for (const peer of [creator, carol]) {
    await rooms(peer);
    await click(peer, "CommunityLeave");
  }
  for (const peer of peers) {
    await wait(peer, (s) => !s.communityRoomId && s.participantCount === 3, "final roster");
    if ((await state(peer)).roomListOpen) await click(peer, "ToolboxRooms");
    await peer.screenshot("social-return-" + peer.label + ".png");
  }
  return { participants: 3, privateEndpoints: 2, unreadAfterReturn: 0,
    avatarLayers: Object.keys(expected).length, reopenedEmptyRoom: true,
    rejectedChangedCode: true, retainedRoomButton: true };
}
