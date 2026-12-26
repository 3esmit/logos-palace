# Browser network checks

The connectivity jobs open the deployed site without an invitation and request relay candidates using the free ICE configuration published by the [server operator](https://turn.evan-brass.net/). No third-party API key or persistent group link is needed.

A paired check runs on manual dispatch or a push changing these tests with `[palace-pair]` in the commit message. The session job creates a fresh random key for that run. Its digest appears in the job names. Treat the test room as public because Actions can show the disposable key in its step environment. Never put a real invitation or private content in a test. The three browser jobs wait up to several minutes for the deployment operator to authorize this digest.

For this test only, configure the hosted Palace Worker secret `PALACE_PROBE` to contain a JSON object with fields `digest` (the displayed digest) and `until` (a short expiry in Unix milliseconds). Deploy the same version to activate the change. Remove the setting and redeploy after testing. This is an operator test, independent of normal invitations.

Three browsers must select TURN, see one another, exchange public messages, see all avatar edits and join a guest-created room with a welcome script. The two guests must exchange private messages without the operator seeing them. The operator waits for both guests to acknowledge delivery before closing. The test room uses separate tables and has no access to the regular group. The checks log connection states and delivery milestones without disclosing SDP or peer addresses.

## How invitations connect

The hosted app tries direct WebRTC and the community TURN service. If neither works, it can automatically switch to HTTPS forwarding for an affected guest. That route is identified separately in the conversation. The host still processes room actions. The website temporarily queues encrypted packets until acknowledged or cleared when the channel is dropped or cleaned up on a later connection. Keep the host tab or window open. This capability belongs to the hosted invitation service used by the desktop client. The standalone HTML file has no signaling service.

In the paired check HTTPS forwarding is disabled. The operator must see two TURN routes and each guest must see one. A successful check therefore demonstrates data delivery using TURN, even if HTTPS forwarding is available in the regular group.
