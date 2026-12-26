# Palace Direto

[Guia em português](COMECAR.md)

Build a self-contained browser file from this directory with Node 22 or later.

```sh
node build.cjs Palace-Direto.html
node --test rooms.test.cjs
node test-ui.cjs Palace-Direto.html
```

The UI test requires Playwright and Chromium. Set CHROMIUM to your executable. The input may also be a localhost URL serving the generated file. With PALACE_NODE_RTC=1 and @roamhq/wrtc installed, the test uses the same transport in Node for environments without browser UDP. This mode checks real data channels, but does not validate browser ICE gathering or native file URL policies. No test adapter or external script is included in the generated HTML.

The host runs the room state machine and relays packets. This separate format does not implement Basecamp or its durable authority. Each guest has an ordered WebRTC data channel to the host. Private message bodies use per-session P-256 ECDH with AES-GCM and bind the room, source and destination as authenticated data. Participants trust the host to distribute public keys faithfully.

For the relay test, supply PALACE_TURN_URL, PALACE_TURN_USER and PALACE_TURN_PASS as environment variables from a trusted TURN provider. Leave PALACE_NODE_RTC unset for native browser WebRTC. The test forces relay-only operation and checks the offer for relay candidates and absence of the TURN password. Use temporary credentials. The test never starts or provisions a TURN server.
