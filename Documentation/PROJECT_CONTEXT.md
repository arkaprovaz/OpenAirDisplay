# OpenAirDisplay project context

**Last reviewed 2026-12-20.** [Resume here](CHECKPOINTS.md) · [Run and build](../README.md) · [Test evidence](../VERIFICATION.md)

**OpenAirDisplay 0.4 build 7** is the approved Mac baseline. It uses a single app with a receiver-first interface and an explicit hosting role. Native receive uses Pion and VideoToolbox. The browser receiver remains available. Option D and the eight-digit entry arrangement guided implementation. Historical mockups show two remote slots. The product has three.

The [verified DMG](../VERIFICATION.md#distribution-and-clean-source-check) contains the approved app unchanged. A new recipient normally installs into `/Applications`. Keep existing build 7 installations and permission grants intact.

[Original design archive and visual index](../Design/Approved/README.md) · D is the implementation baseline. Individual renderings are static studies.

## Product goal

Make a four-screen desk from a host MacBook and up to three other displays, even with different owners and accounts. The host keeps its built-in screen, mouse and keyboard. Drag a different window to each independent virtual desktop. Never mirror or silently substitute a physical screen. Each paired receiver sees only its own desktop.

The original trial used an Apple Silicon M2 host and an M1 MacBook Air browser. A Windows laptop is the intended second browser receiver. The browser path must remain available without installing anything on those laptops. Keep operation local, quick to pair and easy to stop. Aim for 60 fps per moving desktop, sharp text and minimal delay. Preserve the entire usable fullscreen area without stretching or cropping.

## What exists and what the evidence means

| Version | Delivered | Evidence and limits |
| --- | --- | --- |
| 0.1 | Two fixed 1920 × 1080 virtual screens and a browser pairing page | Real independent displays and cleanup were observed. A user-connected session produced sustained outbound media. The taller laptop left unused space. |
| 0.2 | Per-browser sizing, scale changes, full screen, decoder statistics and fallback | The user saw improved clarity on the M1 Air over Wi-Fi and estimated 40–50 ms of delay by feel. This was a single remote receiver trial. A signing identity change initially invalidated the recording grant. |
| 0.3 Preview | Separate Mac host identity, Wi-Fi by default and an explicit Thunderbolt Bridge option for both slots | Built and locally staged under its own name. Local Wi-Fi socket binding, browser simulations and in-memory bridge tests passed. The preview’s new recording grant, real desktop capture in that build and physical cable operation remain unverified. |
| 0.4 Mac | One app with host and native receiver roles, Bonjour, three slots, menu bar, optional approval, join notices, dark and light modes and browser support | Local synthetic mixed playback and lifecycle passed. Desktop capture with the new grant, physical Mac and Windows receivers, notification delivery and a real cable still need testing. |

On 0.4 one native receiver and two Chromium sessions used the same host-side IP. All three decoded synthetic 1080p around 60 fps. Two browser contexts at 2560 × 1600 and 1920 × 1080 averaged 60.0 fps each in the branded regression. A separate user-reported FFmpeg encoder-only run completed three 600-frame 1080p feeds in ten seconds each at a 12 Mbps target. None measures glass-to-glass latency. The native decoder offers direct playback and fewer browser dependencies. There is no measured latency or sharpness advantage on physical receivers yet.

The 0.3 synthetic test used two Chrome contexts on one Mac. It decoded 2560 × 1600 at 59.6 fps and 1920 × 1080 at 59.3 fps over a short interval. The corresponding average decode times were 1.50 and 1.23 ms. Jitter buffer times were 10.14 and 6.08 ms. These measure browser processing of synthetic video. They cannot establish end-to-end delay, actual Wi-Fi performance, a native receiver benefit or a wired speedup. See the [full measurements and remaining checks](../VERIFICATION.md).

## Architecture map

| Source | Responsibility |
| --- | --- |
| [Host/Host.swift](../Host/Host.swift), [Info.plist](../Host/Info.plist) | Host state, recording request, network choice, pairing, notification eligibility and virtual display lifecycle. |
| [Application.swift](../Host/Application.swift), [Interface.swift](../Host/Interface.swift), [MenuBar.swift](../Host/MenuBar.swift) | AppKit event loop, native SwiftUI views, frosted background, main and video windows, menu bar and termination handling. |
| [Disconnect.swift](../Host/Disconnect.swift) | Native confirmation sheet or standalone menu bar panel. The host checks the original session ID and slot again on confirmation. |
| [Client.swift](../Host/Client.swift), [Discovery.m](../Host/Discovery.m) | Numeric IP, Bonjour service browsing and registration, role and passcode state, backing-pixel sizing and native viewer. |
| [receiver.go](../Transport/receiver.go), [Receiver.m](../Host/Receiver.m) | Pion receive-only WebRTC, bounded H.264 access units, keyframe requests, VideoToolbox decompression and immediate AVSampleBufferDisplayLayer presentation. No browser, remote scripts or native input on this path. |
| [approval.go](../Transport/approval.go), [OADisplayLimits.h](../Transport/OADisplayLimits.h) | Host decision state, bounded request and label handling, shared maximum number of sessions. |
| [Display.m](../Host/Display.m) | Private CoreGraphics virtual display APIs, unique slot identity, mode choice and backing pixel checks. OS updates can break this path. |
| [Capture.m](../Host/Capture.m), [Encoder.m](../Host/Encoder.m) | ScreenCaptureKit targets the specific verified virtual display. Exclude the host app’s windows. VideoToolbox encodes low-latency H.264. Stop on loss of display identity or independence. No audio or remote input. |
| [Bridge.h](../Host/Bridge.h), [main.go](../Transport/main.go) | Swift and Objective-C call the Go archive through a generated C header. Each new peer has a distinct lifetime ID. Late encoder callbacks cannot reach a replacement peer. |
| [network.go](../Transport/network.go), [interfaces_darwin.go](../Transport/interfaces_darwin.go) | macOS inventory, interface carrier and IPv4 validation, subnet checks, TCP and UDP binding to the selected address and interface index, then ongoing link monitoring. |
| [server.go](../Transport/server.go), [peer.go](../Transport/peer.go) | Embedded receiver files, HTTP signaling, rate limits and peer lifecycle. Pion WebRTC uses ICE Lite, a per-peer UDP socket, encrypted RTP and keyframe requests. |
| [size.go](../Transport/size.go), [receiver JavaScript](../Transport/web/view.js) | Screen and viewport measurement, device pixel ratio, bounded modes, resize sequencing, proportional fallback, browser decoding statistics and disconnect. |
| [Receiver HTML](../Transport/web/index.html), [CSS](../Transport/web/view.css) | Browser-only pairing, feedback, accessible controls, light and dark layouts, unobstructed fullscreen video. |

Each accepted join gets the lowest available slot out of three. A single native receiver window and separate browser windows can all share a source IP. WebRTC must connect before normal hosting creates a virtual screen. The host tracks sent frames and can retry once at a smaller size. Disconnect releases one slot. Stopping the host releases all displays, peers and listener. WindowServer may move windows as displays appear or disappear.

### Sizing and controls

- The browser reports screen dimensions and pixel density, then measures the actual fullscreen viewport. A notch, reserved menu area, browser zoom or OS scaling can change the reported pixels. A physical panel’s native pixel count is not guaranteed.
- Use 1× or 2× backing as appropriate. The full budget is 8,294,400 pixels with a longest side of 3840. The smaller budget is 2,073,600 pixels. Preserve the aspect ratio and use even dimensions. Resize the affected virtual display only. Retain the last fullscreen mode on exit.
- The browser’s **Full Screen** action hides controls. **Esc** reveals decoded dimensions, frame rate, decode time and jitter buffer time where supported. Idle desktops can produce fewer frames.
- On the host, **Arrange Displays** opens macOS display settings. Keep all monitors extended. **Disconnect** releases one. **Stop Hosting** ends the session.

## App behavior

- Launch opens **Use as Display** with regular Dock presence. Choose a Bonjour result or enter the numeric IP, optionally with the exact HTTP port. Only the selected on-link Wi-Fi or Thunderbolt addresses are eligible. The receiver supports paste, Back and retry, measures backing pixels in full screen, and displays recent decode timing outside full screen. It never requests recording.
- Choose **Host on This Mac**, then **Start Hosting**. Host selection alone does not request capture or publish a service. The host requests Local Network access where needed, Screen & System Audio Recording for its own signed copy, and optional notifications when hosting starts. The receiver-first discovery step may also trigger Local Network consent.
- While hosting, including before the first join, or receiving video, the control window's yellow button and **⌘M** order it out and switch to accessory mode. The video window stays separate and the poll timer runs independently. The displays icon opens a compact status menu. The address copies with a click. The current usable pairing code is shown only in the opened local host UI and cleared from the menu on close. The menu checks the originating display, excludes Open Air vendor IDs and mirrored screens, and allows active external monitors. It closes on slot changes so a stale menu action cannot target a replacement.
- The menu can rotate the code, toggle approval, request a single display disconnect, reopen controls and reach Settings or the confirmed Stop action. **Add Display** opens the full host for pairing. A receiver has **Show Display** and **Leave Display**. Finder reopen restores the Dock and controls. Leaving receive mode does the same. A waiting host keeps its status menu even after the last display disconnects. Preserve AppKit’s native yellow-button action. Setting it to performMiniaturize recursively clicks the same button. Exercise [window tests](../Tests/Windows.swift) on every menu change. Lock and sleep end sessions.
- The three host rows are **Open Air 1 display**, **Open Air 2 display** and **Open Air 3 display**. Empty rows read **Slot available**. The underlying monitor names are unchanged. Window and menu Disconnect actions open one **Do you want to disconnect?** prompt naming the display. **No** is the highlighted default. Return, keypad Enter, Escape, closing and No keep the session. Only an explicit Yes removes that session. Opening or repeating a key cannot confirm. Leaving or reusing the slot invalidates the prompt. Stop Hosting remains separate, with Cancel as its default.
- Notifications are requested only for a successful host start. Eligibility uses the first connected state for a lifetime ID. App and browser/platform labels come from fixed choices and can be spoofed. The source IPv4 comes from TCP. No hostname, pairing code, matching number or session token goes in a notification. The host list and menu provide the same identification if banners are unavailable.

## Network, pairing and privacy

Use a trusted network. Pairing and signaling use **plain HTTP on TCP 8787**. A LAN observer could read the pairing exchange and an active attacker could alter it. WebRTC uses DTLS-SRTP for video. Plan authenticated signaling before treating this as suitable for untrusted networks. No cloud, relay, external signaling server, internet port exposure or account is required.

1. The application registers `_oairdisplay._tcp` with generic service name, version, address and port on the active link. Discovery advertises no pairing data and grants no access. A manual address works if discovery is unavailable and the network is allowed. Native signaling rejects off-link hosts, arbitrary paths, proxies, redirects, self-pairing and nonstandard ports. The synthetic-only build instead requires this Mac and an ephemeral port.
2. Both clients send a one-time eight-digit passcode, video offer and screen size via `/request`. The server checks Host, POST Origin and on-link source. It rotates the code on correct submission even if the request is subsequently declined. Five failures from one IP or ten overall per code trigger rotation and a 30-second lockout.
   - **Require My Approval** is stored in UserDefaults and is off by default. A correct passcode is then sufficient. When on, verify the displayed four-digit match and choose Allow or Deny separately for each join. A new prompt brings the controls forward even when minimized. Deny is the default action. Changing the setting cancels any pending request. Existing streams are untouched.
   - One pending request is bound to an immutable offer, address and one-use request handle. It hides the next code, expires after 45 seconds or five seconds without a poll, and is canceled by `/cancel`, stopping, link loss or a successful switch. The local host decides by unique request ID. Only an accepted `/approval` poll can create the peer and return a session token. A rejected request cannot claim a slot or receive frames. This is optional host review, not verified device identity.
3. Per-peer tokens and source addresses authorize `/check`, `/size` and `/leave`. The media socket accepts only the paired source. Keep codes and tokens out of URLs, screenshots, documentation, logging and discovery. Never capture private windows for testing.
4. Use the system recording permission for the host. Respect Local Network and incoming connection prompts. Changing the ad hoc signed binary can require renewed consent. When access is missing after Start Hosting, **Copy App Path** and **Show in Finder** locate the signed copy. Use the **+** button in the screen recording list. A previous refusal may suppress the prompt. A grant may require relaunch. The current ID is `local.openairdisplay.mac`. The 0.2 identifier is `local.openairdisplay.host`. The preview uses `local.openairdisplay.preview.thunderbolt`. Keep the working copy and its permission intact. Never edit the privacy database or reset grants.

All three slots share one selected interface. Wi-Fi requires private IPv4. A recognized Thunderbolt Bridge with active carrier also accepts valid self-assigned IPv4 on the link-local /16. Configured private addresses take precedence. Refuse overlapping Wi-Fi and bridge subnets for wired use. The app leaves Wi-Fi available for internet and never changes system routing. It checks the target before switching, warns about re-pairing, rotates credentials on success and stops on loss of the selected link. A failed bind leaves the old session intact. A working host-side carrier cannot establish remote compatibility. A Windows peer needs a compatible networking adapter and driver. See [cable setup](../README.md#switch-to-thunderbolt).

## Development and verification

- Use Apple Silicon, Xcode with the macOS 26 SDK or newer and Go matching [go.mod](../Transport/go.mod) and [go.sum](../Transport/go.sum). The local [build script](../build.sh) targets arm64 macOS 15 or later, builds a Go C archive, compiles Swift and Objective-C, generates the [icon](../Host/Icon.swift) and dependency notices, then signs ad hoc. The original test host ran macOS 27.3. A fresh checkout needs toolchains and modules.
- See [build and optional checks](../README.md#build-and-verify) for exact commands. The build result is `.build/OpenAirDisplay.app`. The installed location is `~/Applications/OpenAirDisplay.app`. The ignored `Releases/OpenAirDisplay.dmg` includes a [quick guide](TRY_ON_ANOTHER_MAC.md), Applications shortcut and the verified ad hoc signed app. A standard launch waits for the user to start hosting. The optional `--settings` argument opens just the in-app settings sheet. No launch flag automatically starts the host.
- [Go tests](../Transport/network_test.go) cover network changes, socket binding, rollback and simulated bridge media. [Approval tests](../Transport/approval_test.go), [pairing tests](../Transport/server_test.go) and [sizing tests](../Transport/size_test.go) cover authorization and resizing. [SwiftUI fixtures](../Tests/Views.swift) exercise existing host states.
- [Mixed playback tests](../Tests/native.cjs), [Swift flow](../Tests/ClientFlow.swift) and [browser tests](../Tests/browser.cjs) use Node.js 20+, Playwright Core and [synthetic video](../Tests/synthetic.m). The [test-only prompt adapter](../Tests/SyntheticPrompt.swift) drives the real panel while the mixed test checks frame counters. These tests need local socket access. [Display](../Tests/displays.m) and [capture](../Tests/capture.m) diagnostics can change the desktop arrangement. Run only when all editions are closed and no session is at risk. [Status](../Tests/status.m) reads display metadata only.

## Release workflow

Use the [packaging instructions](../README.md#package-a-disk-image) and [local packager](../Scripts/package_dmg.py). Python 3 and macOS tools create a read-only UDZO volume with zlib level 9. The packager accepts an already signed app, verifies architecture, identity, file list and strict signature, copies only the reviewed files, then mounts the image, compares every app file and guide, checks the Applications shortcut and ejects. The current app is ad hoc signed. The disk image has no distribution signature or notarization.

The [build 7 release](https://github.com/arkaprovaz/OpenAirDisplay/releases/tag/v0.4-build7) uses the verified **OpenAirDisplay.dmg** as its only custom asset. Rebuilding could change the app signature and image digest. The [latest download](https://github.com/arkaprovaz/OpenAirDisplay/releases/latest/download/OpenAirDisplay.dmg) relies on keeping that filename across releases.

Keep the [release notes](RELEASE_NOTES.md) and exact checksum together. Keep the site in `docs/` and these records in `Documentation/`. No project license has been selected.

## Approved direction and open decisions

**Mac first.** One installable app opens as a receiver. Allow direct host IP entry and **Continue**, or one click on a discovered nearby host. Show the approved, initially empty, eight-digit passcode screen next, with Back and Connect. Hosts can use Wi-Fi or Thunderbolt. Keep manual entry available if discovery is unavailable. Hosting must be obvious on the first screen. Selecting a role should lead to host setup before starting a listener or asking for recording access.

The user preferred the [centered B composition](../Design/Previews/Receiver-B.png) and approved the [passcode arrangement](../Design/Previews/Receiver-Passcode.png). B’s small bottom host action was too easy to miss. The alternatives are [C, a segmented role switch](../Design/Previews/Glass/Receiver-C-Pair.png), [D, two equal choices](../Design/Previews/Glass/Receiver-D-Pair.png) and [E, a wide hosting action](../Design/Previews/Glass/Receiver-E-Pair.png). See [C with hosting selected](../Design/Previews/Glass/Host-C-Pair.png) and [passcode in both appearances](../Design/Previews/Glass/Receiver-Passcode-Pair.png).

The user now prefers D’s equal role choices after comparing D and E. The proposed flow follows D from [choosing Host on This Mac](../Design/Previews/Glass/Host-D-Pair.png) through [waiting for receivers](../Design/Previews/Glass/Host-D-Waiting-Red-Pair.png) to [one receiver and a wired option](../Design/Previews/Glass/Host-D-Connected-Red-Pair.png). Role selection changes setup only. **Start Hosting** is explicit. Codes in these pictures are masked. The [offline AppKit renderer](../Design/RenderPreviews.swift) produces static PNGs in both appearances without contacting devices.

**Stop Hosting in 0.4.** Use a legible red label on a quiet glass button in both appearances. Every press, including while waiting with zero paired receivers, presents exactly one **Stop Hosting?** sheet. Nothing stops on the initial press. In the [waiting state](../Design/Previews/Glass/Host-D-Confirm-Waiting-Pair.png), explain that the current pairing code will expire. With [an active display](../Design/Previews/Glass/Host-D-Confirm-Connected-Pair.png), explain that the display disconnects and windows may move back. Use the correct count or sparse display name for one to three. Cancel is the default action for Return and Escape. It preserves the current connection, code and receivers. A later press asks again. Only the explicit red confirmation ends the session, once. This concerns the user’s Stop Hosting button. Keep automatic safety cleanup on lock, sleep and link loss.

The older 0.3 host stopped immediately. The current sheet uses the confirmed decision model tested with zero through three displays. The live keyboard behavior still merits a physical check. Red label contrast sampled against adjacent button backgrounds in the static PNGs ranged from 4.97:1 to 5.76:1. Verify foreground contrast again with real dynamic materials and accessibility settings.

Use the requested [Apple UI design guidance](https://github.com/efey1ldirim/apple-skill/tree/main/skills/apple-ui). Follow system appearance, provide visible focus, adequate contrast, reduced motion and an opaque alternative for Reduce Transparency. Use glass on controls with a softly frosted window. Mockups simulate these materials over original artwork. Use platform-appropriate icons for future non-Apple clients.

**Next validation** — compare the native receive path against the browser with the same content, resolution and network. A high-frame-rate camera can help measure actual input-to-display delay.

**Later**, consider Windows receiving and hosting, then Linux at lower priority. Keep a consistent visual language across platforms. A shared web UI and Wails were suggested. No framework or cross-platform rewrite has been selected. Each host OS needs its own verified virtual display and capture strategy.

Update this overview for durable decisions. Record each milestone and the next safe action in [checkpoints](CHECKPOINTS.md).
