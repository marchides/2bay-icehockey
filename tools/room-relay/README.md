# Private two-device room relay

A self-contained authoritative host relay for the Godot browser/native preview. It does not simulate hockey, access files, authenticate accounts, or persist game or room data.

## Start and stop

From MK-5950X, run (existing Python 3.14.10 + aiohttp 3.14.3):
```sh
python relay.py --port 39740
```

Private endpoint: `ws://127.0.0.1:39740/ws` (root `/` is also accepted).
Read-only local status: `http://127.0.0.1:39740/healthz`.
Ctrl-C stops the process. No service install, Linux firewall change, router setting, public proxy or production deployment.

Loopback bind is deliberately mandatory in this review. Browser Origins must be loopback or an explicitly allowed exact Origin via `--allow-origin`. Native clients may omit Origin. Browser cross-origin WebSockets do not use the same CORS model as fetch; Origin policy mitigates browser-driven localhost access but is not an authentication scheme. A future LAN deployment must expressly select the LAN address, audience, expected browser origin and TLS path when HTTPS is required; this preview is not accessible to separate physical phones. The room code is a temporary rendezvous identifier, not a secret authentication credential.

## Protocol

One newline-free JSON object per WebSocket text frame. No binary payloads, redirects, remote shell or arbitrary user-message relay.

| Sender | Request | Response / forwarding |
|---|---|---|
| Free client | `{"type":"create","protocol":2}` | `{"type":"created","code":"AB23CD","protocol":2}`; becomes host |
| Free client | `{"type":"join","code":"AB23CD","protocol":2}` | `{"type":"joined","code":"AB23CD","protocol":2}`; host receives `{"type":"peer","connected":true}` |
| Host, paired | `{"type":"start","home":53,"away":54,"coop":true,"settings":{"skaters":5}}` | Forwarded verbatim (canonical JSON integers) to guest, once per room |
| Guest, started | `{"type":"input","seq":0,"move":[0.0,-1.0],"down":[4],"taps":[5,11,12]}` | Host only |
| Host, started | `{"type":"snapshot","seq":0,"state":{"score":[0,0]}}` | Guest only |
| Either | `{"type":"leave"}` | Room destroyed; both live clients receive `{"type":"peer","connected":false}`; transport may create or join a fresh room |
| Transport lost | none | Same room destruction; surviving socket notified, no stale input relay |
| Invalid request | any | Sender only receives `{"type":"error","message":"..."}` |

Tap 11 requests pause, tap 12 skips an eligible intermission, and tap 13 explicitly requests resume. Pause is idempotent and wins if both pause/resume arrive in one host tick. Both clients and the relay must use the same review build; do not mix older toggle clients with this candidate. The host remains authoritative. The guest may send down actions 0–10 and taps 0–13, each unique; movement components finite in [-1,1]. Sequences strictly increase per direction and stale/duplicate frames are dropped (no retry replay). Integral float-valued JSON numbers are accepted for Godot compatibility and canonicalized to integers. The relay does not accept remote instructions, credential fields, or other message types. The match lobby's regular club ids are 0–54. The host is responsible for game-specific state schema and match input validation, clearing remote-held state on peer disconnect, and presenting the actual match outcome.

Protocol 2 is mandatory on both create and join; the relay echoes it in success responses, clients verify it, and other versions (including omitted versions) are rejected before joining a room. Older clients treated action 11 as a toggle rather than a pause, so mixed-version rooms are forbidden. Deploy the static candidate and relay only as a coordinated new route, not by replacing the existing HockeyLab preview.

## Bounds

- 64KiB maximum text message; bounded depth (12), arrays (512), objects (256 keys), strings (4096 chars), finite numbers (safe integer magnitude).
- At most 32 open/handshaking connections and 16 rooms; precisely two players per room.
- Cryptographic random six-character room identifiers.
- Per connection token bucket 120 messages/s, burst 36; repeated excessive input closes connection. Control commands have separate 2/s bucket, burst 8.
- 32-frame bounded outgoing queue; slow transport is closed rather than indefinitely holding other players.
- Waiting or idle rooms expire after 5 minutes; absolute room lifetime 2 hours. Transport heartbeat 20 seconds. Leaving, disconnect, expiry and shutdown destroy room identity.
- Compression disabled; role and exact top-level field validation; no storage.

Normal cadence is guest input 20–30Hz and host snapshots 15–20Hz. Network delay on physical phones, hotspot routing, jitter and actual controller use are not established by local tests.

## Tests

`python test_relay.py` runs real WebSocket clients against an ephemeral loopback server, including concurrent input/snapshot streams, large state, malformed/rate rejection, room cleanup, transport disconnect and expiry.

`browser-test.cjs` is an independent actual browser socket diagnostic, with desktop and mobile-emulated browser contexts. It needs the private relay at 39741 and a trivial local HTTP origin at 39742 (see launcher in task evidence), and the installed Playwright tool path in PW. This is browser transport testing, not physical phone or game integration proof.

Run the separate headless focus-loss regression with `godot --headless --path . res://src/scenes/net_pause_regression.tscn` from the project root. It reproduces the delayed pause after the 0.5-second host watchdog, including cleared guest charge and explicit resume.
