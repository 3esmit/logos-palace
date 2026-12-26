# Browser network checks

The connectivity jobs open the deployed site without an invitation and request relay candidates using the free ICE configuration published by the [server operator](https://turn.evan-brass.net/). No third-party API key or persistent group link is needed.

A paired check runs on manual dispatch or a push changing these tests with `[palace-pair]` in the commit message. The session job creates a fresh random key for that run. Its digest appears in the job names. Treat the test room as public because Actions can show the disposable key in its step environment. Never put a real invitation or private content in a test. Both jobs wait up to several minutes for the deployment operator to authorize this digest.

For this test only, configure the hosted Palace Worker secret `PALACE_PROBE` to contain a JSON object with fields `digest` (the displayed digest) and `until` (a short expiry in Unix milliseconds). Deploy the same version to activate the change. Remove the setting and redeploy after testing. This is an operator test, independent of normal invitations.

The browser pair must select TURN, see each other, exchange public and private messages, see both avatar edits, and receive a final acknowledgement in both directions. The test room uses separate tables and has no access to the regular group. The checks log connection states and delivery milestones without disclosing SDP or peer addresses.
