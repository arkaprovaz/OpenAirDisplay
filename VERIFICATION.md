# OpenAirDisplay verification

[Setup](README.md) · [Project context](Documentation/PROJECT_CONTEXT.md) · [Checkpoints](Documentation/CHECKPOINTS.md)

## OpenAirDisplay 0.4 build 7 · 2026-12-20

**Environment.** Apple M2 Air, macOS 27.3, arm64, deployment target macOS 15. Tests used moving synthetic patterns with the product's encoder, Pion transport, native player and browser scripts. Only the test binary allows self-pairing to a private ephemeral listener. The Mac app launched in receiver mode. No live desktop capture, credentials, physical network changes or privacy-setting changes were part of these tests.

### Distribution and clean source check

The approved artifact is **`Releases/OpenAirDisplay.dmg`**, 6,714,957 bytes, SHA-256 `3dcf0c2e46b89a28ca3067c5523016d08ef86d21a830f50fa5ede74b711474be`. See the [installer source](Scripts/package_dmg.py), [packaging commands](README.md#package-a-disk-image) and [release notes](Documentation/RELEASE_NOTES.md).

- Verified the existing 0.4 build 7 arm64 bundle and previous transfer matched exactly before retiring the old distribution. Packaged the installed app without rebuilding or signing it. Confirmed the mounted app passes strict code signature verification and every app file, including its signature, matches the installation. The app is ad hoc signed. The image has no Developer ID signature or notarization.
- `hdiutil verify` passed. The compressed UDZO image mounted as a read-only HFS+ volume named OpenAirDisplay. Its three visible items were the app, an Applications symlink resolving to `/Applications` and the [first-launch guide](Documentation/TRY_ON_ANOTHER_MAC.md) as plain text. Checked a temporary copy with `ditto`, strict signature verification and a recursive file comparison. Ejected the volumes. The installer uses Finder’s normal layout without custom positioning. No actual drag into Applications, downloaded-file Gatekeeper prompt or M1 installation was tested.
- Checked the image and payload for local paths and account data. Verified the build includes dependency notices. The DMG supersedes the earlier ZIP and is distributed separately from source in the [build 7 release](https://github.com/arkaprovaz/OpenAirDisplay/releases/tag/v0.4-build7).
- A fresh temporary copy of the Git-visible source, using the local Go toolchain, dependency cache and browser tooling, built with empty compiler caches. `go mod verify`, race tests, vet, view checks, the 16-cycle window test and both synthetic playback suites passed. The fresh copy also packaged its own test image, verified the installed build’s DMG separately and refused an overwrite. The clean test used cached dependencies offline. A fresh network install of the tools was not exercised.
- Synthetic 1080p decoding in that repeat measured 59.8 and 60.0 fps in Chromium and 58.6 fps in the native player. The independent 2560 × 1600 and 1920 × 1080 browser test reported 60.1 fps each over a short interval. These samples exclude physical display capture and hardware network latency.
- macOS 27.3 reported deprecation warnings for several `hdiutil` operations used by the reference method. They completed successfully on this Mac. Revisit the `diskutil image` equivalents if support changes.

### Build 7 individual disconnects

- [AppKit tests](Tests/Views.swift) opened the host sheet and invoked the menu item with controls tucked away. Both used the same [confirmation](Host/Disconnect.swift), named the selected display and gave **No** the default button cell. Return key-down events went directly to each window using `sendEvent` and separately through the keyboard equivalent. Both canceled. Keypad Enter, Escape, No and dismissal kept the session. Opening and repeated key events did not accept. An explicit Yes removed just the selected ID once. Stale IDs, slot replacement, duplicate clicks and a separate Stop Hosting cancellation passed. The tests used targeted AppKit events and button actions, without global keyboard input.
- Verified **Open Air 1 display** through **Open Air 3 display**, **Slot available** and the existing monitor names. Inspected masked fixture renders of the host and confirmation in light and dark. The safe button is blue in both inactive-window renders. The active window uses the native default button with system accent color.
- The [synthetic host adapter](Tests/SyntheticPrompt.swift) drove the production panel while three local streams were active. All three sent-frame counters advanced while the prompt was open and after Return, Escape and No. Yes removed slot 1. A new session could use that slot while slots 2 and 3 kept streaming. The test host used generated patterns. No real desktop, Mac permission grant or external receiver was involved.
- Repeated the 16-cycle window regression, including six waiting-host cycles. The installed app launched in regular mode with a 520 × 524 control window. Verified the existing bundle ID, version 0.4, build 7, arm64 architecture, strict signature and exact app contents. The prior build 6 recovery copies were subsequently retired. No new OpenAirDisplay diagnostic report was observed during the check.

### Minimize crash and fix in build 6

Three local macOS reports matched the retired build 5 UUID. Each main thread showed more than 83,000 original frames and recursive calls through the minimize action and button click. The app had wired the button to `performMiniaturize:`, which tells AppKit to click the button. The zero-receiver host entered that recursive path because the old menu logic treated it as idle. The earlier connected-only test bypassed this path.

Build 6 leaves the native button action intact and intercepts the actual minimize operation once. Every hosting state has an active status menu, including before the first pairing. An idle launch has normal Dock behavior. The [AppKit regression](Tests/Windows.swift) used an isolated ephemeral, self-only host. Six zero-receiver cycles preserved the address, code and available slots. Rotation still worked. The harness exercised 16 yellow-button and keyboard-target minimize/restore cycles in total, checking status menu availability, menu restore, window state and activation policy. It invokes the underlying Command-M action and restore methods programmatically. Manual Dock input and a production host remain separate checks.

The installed build 6 opened three times and the 520 × 524 controls were verified. One launch also showed the 408 × 340 Settings sheet. A programmatic quit while that sheet was open did not complete within four seconds. After the sheet closed, normal quit and relaunch succeeded. The final crash check found only the three older build 5 reports. No crash reports are included in the repository.

### Three simultaneous sessions in build 7

The [mixed test](Tests/native.cjs) enabled optional approval and approved each client individually. All three joined from one IP. Each used a different session and an independent encoded pattern. Browser rates use decoded-frame counter deltas over approximately 4.8 seconds. Native timing spans about 15 seconds and includes independent slot replacement.

| Slot | Client | Decoded pixels | Sent fps | Decoded fps |
| --- | --- | --- | ---: | ---: |
| 1 | Chromium | 1920 × 1080 | 59.9 | 59.8 |
| 2 | Separate Chromium context | 1920 × 1080 | 60.1 | 60.0 |
| 3 | Pion and VideoToolbox on Mac | 1920 × 1080 | 59.9 | 56.9 |

The native layer reported ready for display, a mean 0.85 ms decode time and a successful resize to 1920 × 1200. Short sampling windows can round above the 60 fps target. The test checked distinct decoded colors in the two browsers, three unique IDs, a fourth request rejected at capacity, host-initiated removal of slot 1, a new ID in slot 1 and continuing frame counts on slots 2 and 3. Leaving the native viewer kept both browser sessions active. All slots were empty after cleanup.

Separate Swift client flows in manual and automatic approval mode reported 3568 × 2310, 37 and 41 fps, and 2.6 and 2.8 ms decode respectively in the first interval including startup. These are startup samples, not sustained rates. The application has no guarantee of 60 fps at large sizes.

### Earlier 0.4 browser-only regression

[Browser test](Tests/browser.cjs) used default automatic acceptance after a correct code. Two browser contexts confirmed the pairing address was also the selected WebRTC endpoint, using separate UDP ports. The test exercised light and dark appearances, contrast, keyboard focus, zoom, full screen, repeated sizing, the pixel budget, disconnection and offline feedback.

| Simulated receiver | Decoded pixels | Decoded fps | Mean decode | Mean jitter buffer |
| --- | --- | ---: | ---: | ---: |
| Mac laptop | 2560 × 1600 | 60.0 | 1.53 ms | 11.38 ms |
| Windows laptop | 1920 × 1080 | 60.0 | 1.29 ms | 7.40 ms |

The first changed from 2560 × 1664 to 2560 × 1600, then 3024 × 1964, 3024 × 1890 and 3840 × 2160. The second retained 1920 × 1080. Decoder and buffer measurements exclude other sources of delay. Comparing these samples does not establish a native speedup, actual panel resolution, real network performance or mouse-to-screen latency.

### Pairing, interface and installation

- Go race tests and vet passed for the transport. Tests covered fresh codes, replay, same-IP separation, lockout, source and token restrictions, bounded dimensions, link choice, simulated Thunderbolt ICE, link loss and rollback. Wi-Fi was available and Thunderbolt unplugged. Bonjour locally registered, resolved and removed a fixture. No subnet scan was used.
- [Approval checks](Transport/approval_test.go) verified automatic mode, opt-in decisions, expiration, stale IDs, different IP, wrong handle, cancellation, policy changes, stop and racing claims. The synthetic clients exercised actual HTTP denial in the native and browser paths, browser matching and cancellation, no preapproval slot or frames, successful approval and retries. No real codes were used.
- [Native flow](Tests/ClientFlow.swift) exercised manual address validation, Back, a fixture discovery selection, pasted digits, the live synthetic video layer, its counters and leaving. A test control window’s yellow button and the minimize method used by the keyboard command entered accessory mode. The video counter advanced while the controls were hidden. Regular mode returned on restore and last disconnect.
- [SwiftUI tests](Tests/Views.swift) rendered 15 fixture states in each appearance. Selected views were visually checked for alignment, readability and clipping. The fixtures use opaque backgrounds and sample data. Dynamic blur and actual system chrome need an on-device look. Model checks covered selection, invalid inputs, single confirmation and cancellation at zero to three connections, sparse slot naming, pending settings, notification eligibility and deduplication, menu address, local screen policy, capacity and stale disconnect protection. The OS notification prompt and banner were not invoked.
- The app was installed separately under `~/Applications/OpenAirDisplay.app`. The existing bundle ID is `local.openairdisplay.mac`. The older 0.2 and 0.3 apps both passed strict verification. After launch the new process was regular, its main window was 520 × 524 points and neither a host listener nor Open Air displays were present.
- The build strips local debug paths before ad hoc signing. The [approved DMG](#distribution-and-clean-source-check) contains the exact installed build and the first-launch guide.

**Earlier 0.4 UI and access check.** The original switch followed the label. The revised full-width row places it at the trailing 16-point inset. The permission buttons are both 146 × 34 points with capsule borders. The final light and dark SwiftUI renders showed the full explanation, Copy App Path and Show in Finder. No live Settings screenshot was taken. The app opened with its 408 × 340 Settings sheet over the 520 × 524 main window. The developer SDK and system preference pane both expose the expected recording request and destination. The actual native permission prompt was left to the owner. The explicit host action now uses the native request result if preflight fails. Test doubles covered existing access, acceptance and refusal without accessing the privacy database. The earlier missing entry has no confirmed OS-level cause.

**Still to check physically.** Install the DMG on an M1, authorize local networking, test discovery between devices and grant recording on the host. Verify three real virtual displays, fresh capture, native full screen, approved and denied joins, notification delivery, menu interaction on internal and external screens, Finder reopen, Return/Escape cancellation and cleanup. The separate three-display diagnostic binaries compiled but were not run. No cable or physical Windows/Mac peer was used. A prior 0.2 user impression of 40–50 ms is the only real-world delay reference here.

## 0.3 Preview · Historical verification

The preview built for Apple Silicon on macOS 27.3. Strict code signature verification passed before and after staging **Open Air Display Preview** separately. Its bundle identifier is `local.openairdisplay.preview.thunderbolt`. The existing 0.2 installation retained its original identifier, signature and file contents. No network or privacy setting was changed.

### Network selection

| Check | Result |
| --- | --- |
| Live host detection | Both the Swift model and the Go network scan saw Wi-Fi ready and Thunderbolt unplugged. The Mac reported active media on en0 and inactive media on bridge0 and its two Thunderbolt ports. |
| Socket scope | The local integration test bound temporary TCP and UDP sockets on the Wi-Fi IPv4 address and read back the en0 interface index with `IP_BOUND_IF` for each. No public or wildcard listener was used. |
| Bridge addressing | Simulated carrier, waiting for IPv4, private address preference, /31 peers, valid self-assigned /16 peers, network and broadcast addresses, invalid address ranges, overlapping subnets, address loss and interface replacement all passed. |
| Authorization | HTTP tests rejected off-link sources, invalid link-local ranges, wrong codes and session tokens from another source. Concurrent reservations, replay, lockout and resize authorization tests passed with Go race detection. |
| Bridge video | Two Pion endpoints completed ICE and DTLS and exchanged an H.264 RTP test payload on an in-memory bridge, once with self-assigned IPv4 and once with private IPv4. Each answer advertised only the selected IP. A mapped IPv4 address initially lost its link-local ICE candidate. Normalizing UDP addresses to four bytes fixed it. Simulated loss closed the media socket. |
| Switching | Simulated selection on isolated temporary ports tested no auto-switch, required confirmation, missing target and port-conflict rollback, code rotation, old-code rejection, peer cleanup and an explicit return to Wi-Fi. Two reserved slots closed on simulated loss of the selected link. |
| Interface | Rendered eleven host states in light and dark appearance using mock information. Reviewed permission, waiting, unplugged, ready, overlapping subnet, active cable and two-display states. Checked the idle selection model, including loss of the chosen link. The confirmation alert was reviewed in source. |

### Local browser regression

Chrome for Testing ran two isolated browser contexts on the same Mac. The test listener used the Mac’s Wi-Fi interface and accepted only its own IP. Each browser’s selected WebRTC candidate pair confirmed video came from the exact pairing address over a separate UDP port. Moving synthetic patterns went through VideoToolbox and the production transport. No private window or real desktop was captured.

| Simulated receiver | Decoded pixels | Sent fps | Decoded fps | Decode per frame | Jitter buffer per frame |
| --- | ---: | ---: | ---: | ---: | ---: |
| MacBook, 1280 × 800 at 2× | 2560 × 1600 | 60.1 | 59.6 | 1.50 ms | 10.14 ms |
| Windows, 1536 × 864 at 125% | 1920 × 1080 | 60.1 | 59.3 | 1.23 ms | 6.08 ms |

The run checked denied and accepted pairing, fresh codes, independent patterns, fullscreen coverage, resizing through 3840 × 2160, disconnect, tab closure, rejoin, lockout and shutdown. Keyboard focus, increased contrast, light and dark page layouts and narrow viewport tests passed. The short sample measures local decode and buffering. It does not measure mouse-to-display latency or over-the-air performance.

**Remaining checks.** No live cable or remote receiver was available. The preview was staged without launching it, requesting permission or creating virtual displays. Real ScreenCaptureKit capture in this separately signed build, live cable insertion, cross-device WebRTC on a self-assigned address, simultaneous Mac and Windows USB4 networking, the real switch dialog and latency still need a hands-on trial. No conclusion about a wired speed advantage follows from these results.

### Cable trial

After granting the preview its own recording permission, keep Wi-Fi on. Connect one Thunderbolt cable. Check that the host stays on Wi-Fi and offers **Use Thunderbolt**. Select it when ready to re-pair. Join on the new address and verify streaming. Add the second cabled browser on the same bridge if supported. Cancel a proposed switch back and confirm the streams stay up. When finished, confirm the switch, then reconnect at the new Wi-Fi address. Only test unplugging once any valuable windows have been moved off the extended displays.

## Earlier 0.2 baseline

Tested on the Apple Silicon Mac host running macOS 27.3, build 26C62. The two receiver profiles were simulated locally in Chrome for Testing. No Windows device or remote Mac was operated during these tests.

### Automatic sizing and browser measurements

Two browser contexts negotiated separate WebRTC streams through the production VideoToolbox H.264 encoder. The synthetic video source generated distinct moving stripes in different colors. The table uses a six-second measurement interval after warm-up. Both streams were active throughout it.

| Receiver profile | Decoded pixels in full screen | Sent fps | Decoded fps | Decode per frame | Jitter buffer per frame |
| --- | ---: | ---: | ---: | ---: | ---: |
| MacBook, 1280 × 800 usable at 2× | 2560 × 1600 | 59.9 | 60.1 | 1.51 ms | 8.91 ms |
| Windows, 1536 × 864 at 125% | 1920 × 1080 | 59.9 | 60.1 | 1.24 ms | 6.09 ms |

The test checked actual video dimensions, independently sampled colors, matching full-screen content and viewport ratios, and full coverage of each viewport with the entire desktop visible. Small differences from 60 fps reflect short measurement windows. Browser counters were sampled by interval, using the change in framesDecoded over elapsed time, totalDecodeTime over decoded frames, and jitterBufferDelay over jitterBufferEmittedCount. The [WebRTC jitter-buffer counter](https://developer.mozilla.org/en-US/docs/Web/API/RTCInboundRtpStreamStats/jitterBufferDelay) includes time waiting for packets of the frame. These numbers do not measure end-to-end latency, a complex real desktop or the user’s Wi-Fi.

- The first browser joined at 2560 × 1664, then switched to 2560 × 1600 when full screen left less usable height. It stayed at that size after returning to a smaller ordinary window.
- On a simulated monitor change the browser decoded 3024 × 1964 and then 3024 × 1890 in full screen. A 5120 × 2880 request decoded at the 3840 × 2160 cap. Both peers retained their session IDs. Each received only its own test pattern.
- WindowServer created separate real monitors at 2560 × 1664 HiDPI and 1920 × 1080 standard density. The first retained its ID at 2560 × 1600, 3024 × 1964, 2880 × 1800, 3840 × 2160, and 1920 × 1200. The 4K test initially found a 1× backing mode. Explicit mode selection corrected that. The final test verified backing scale, independent positions, isolation and removal of both monitors.
- Go tests with race detection passed. Tests covered pairing and lockout, source and token binding, stale and oversized changes, resize throttling, downscaling and aspect-ratio preservation. Browser tests also covered wrong and reused codes, correct pairing, full screen, independent disconnect, tab closure, reconnection, lockout and offline feedback.
- The installed ad hoc signed app matched the build. A prior ad hoc signing identity mismatch required removing the stale recording entry for that exact app, adding the updated copy and granting access again. The 0.3 preview was subsequently given a distinct identity to protect 0.2.

### Separate hands-on report

The user subsequently tried a remote M1 MacBook Air browser over Wi-Fi with the M2 host. Clarity improved. They estimated roughly 40–50 ms of delay by feel and found it workable. No timing instrument was used. This was a separate trial from the automated browser checks.

### Receiver choice

The browser delivered the tested dimensions and roughly 60 fps in both sessions. There is no measured sharpness or latency advantage for a native receiver yet. A native client could give finer control over rendering and frame scheduling, but it would still face the same network, encoder and display delays. Before building one, compare these counters during normal Wi-Fi use and measure mouse-to-display delay with a high-frame-rate camera. The receiver header disappears in full screen.

## Earlier 0.1 baseline

The results below apply to the earlier fixed-resolution release only.

| Check | Result |
| --- | --- |
| Host bundle | Built arm64 with Xcode and Go 1.27.5. Strict signature verification passed for the ad hoc signed app. The installed bundle matched the build. |
| Permission and startup | Initial screen access preflight reported permission required. After reopening the installed app, preflight passed. The private IPv4 listener started on TCP port 8787. HTTP GET returned 200 and matched the packaged receiver HTML. |
| Real virtual displays | Created two different display IDs through WindowServer. Both were active at 1920 × 1080 with distinct serial numbers, disjoint positions and mirroring off. Neither was built in. Both disappeared from the online display list after release. The first teardown check used a fixed delay and was inconclusive. The final check polls the online list. |
| Authorization | Go tests passed with the race detector. Verified same-code concurrent requests, rotation, stale cleanup, capacity, per-source and global lockout, subnet, Host and Origin checks, token scoping and malformed offers. Go vet passed. |
| Browser | Two separate local Chrome for Testing contexts connected simultaneously. Wrong and reused codes returned HTTP 403. Correct joins returned HTTP 200. The fifth incorrect try triggered HTTP 429. Full screen, independent disconnect, rejoin, tab close, offline feedback and cleanup passed. |
| Native UI | Reviewed light and dark SwiftUI renders of setup, recording access, waiting, streaming and full capacity using fixture data. These were offscreen renders, not captures of the user’s screen. |
| Browser UI | Reviewed light and dark pairing screens, error and video states. Automated layout checks covered 320, 375, 667, 768, 1024 and 1440 CSS pixels at 100% and 200% text size. Increased-contrast text and keyboard focus checks passed. No VoiceOver or Windows visual review was performed. |

### Live capture on the 0.1 host

A receiver joined while the permissioned host was running. No automated pairing was performed. Open Air 1 appeared as a new active, independent 1920 × 1080 virtual display. The same display ID remained active beyond both the 14-second host startup check and the receiver page’s 20-second playback deadline. The installed app’s UDP byte counter increased by 4,931,132 bytes in about 16 seconds, with output in every one-second interval. The receiver page continued to return HTTP 200.

The host drops sessions with no successfully sent video frame after 14 seconds. Its counter advances only after a complete encoded frame has been written to the WebRTC track. The production app feeds this path exclusively from ScreenCaptureKit on the matching virtual monitor. This is strong host-side evidence of real capture, encoding and transmission. It is not a live frame-rate measurement. No packet contents, pairing secrets or screen pixels were inspected. The remote image, latency and simultaneous capture of two live desktops remain unverified.

An isolated offline counter also compiled successfully. It skipped with exit code 77 because that process lacked Screen Recording permission. It did not create a display or request a permission change. The installed app and its signature were left unchanged.

### Earlier synthetic video measurement

Both sessions ran on this Mac using its LAN address. A separate test-only binary restricted to the Mac’s own IP generated moving stripes on red and blue backgrounds. It used the same VideoToolbox encoder, H.264 packetizer, WebRTC connections and browser page as the app. Canvas pixel samples confirmed the expected colors on separate tracks. No screen content was used.

| Browser | Dimensions | Sent fps | Decoded fps |
| --- | --- | ---: | ---: |
| First | 1920 × 1080 | 59.9 | 60.2 |
| Second | 1920 × 1080 | 59.9 | 60.0 |

The last local sample covered about six seconds after warm-up. Rates use deltas in host frame counters and browser WebRTC `framesDecoded`. Short measurement windows and in-flight frames can produce small differences. This is a simple moving pattern. It does not measure sustained throughput with complex windows, presentation latency, Wi-Fi quality, or real ScreenCaptureKit capture and delivery to the other computers.

## Hands-on acceptance

On 0.4 pair up to three receivers. Check for **Open Air 1**, **Open Air 2** and **Open Air 3** in Displays. Move a different window to each and move the cursor across all four screens. Confirm each receiver sees only its own desktop. Press **Esc** to check received dimensions, decode time, jitter-buffer time and browser frame rate during movement. Return to **Full Screen** and check the desktop fits the available area. Disconnect one receiver and confirm the others stay active. Confirm Stop Hosting and check that all virtual displays disappear.

For a read-only configuration check on the Mac, run the following from the project directory.

```sh
clang Tests/status.m -framework CoreGraphics -o .build/display-status
.build/display-status
```

This reports only the number, size and display flags of Open Air monitors. Run the display creation test separately with all host apps closed to avoid competing for a display identity.
