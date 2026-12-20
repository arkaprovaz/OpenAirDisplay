# OpenAirDisplay

[Download for Mac](https://github.com/arkaprovaz/OpenAirDisplay/releases/latest/download/OpenAirDisplay.dmg) · [Release notes](https://github.com/arkaprovaz/OpenAirDisplay/releases/latest) · [Setup guide](Documentation/TRY_ON_ANOTHER_MAC.md) · [Build from source](#build-and-verify)

**OpenAirDisplay 0.4 build 7** can host up to three independent extended desktops or receive one in a native Mac window. The host keeps its own display, mouse and keyboard. Drag different windows to Open Air 1, 2 and 3. Each Mac app receiver or browser window gets a separate desktop, even if multiple sessions use the same IP. A fourth join is refused. No shared Apple account, receiver driver or cloud service is required.

The Mac app requires Apple silicon and macOS 15 or newer. Windows and other laptops can receive in a browser. Use a **trusted local network**. Pairing uses plain HTTP.

## Install the Mac app

Download **OpenAirDisplay.dmg** from [GitHub Releases](https://github.com/arkaprovaz/OpenAirDisplay/releases). Check the SHA-256 against the notes for the version you downloaded. The [build 7 release notes](Documentation/RELEASE_NOTES.md) list its checksum and testing limits. Source checkouts exclude the binary.

1. Open the disk image and drag **OpenAirDisplay.app** onto **Applications**.
2. Wait for the copy to finish, eject the image, then open the installed app. Existing build 7 users can keep their current copy.
3. The app is ad hoc signed without Apple notarization. Review [Apple’s app safety guidance](https://support.apple.com/en-us/102445) if it is blocked. The [included guide](Documentation/TRY_ON_ANOTHER_MAC.md) also covers first launch and the browser option.

## Try it now

1. Open **OpenAirDisplay** from Applications. If using the source, [build and install](#build-and-verify) first. Keep the host awake. Join the same trusted private Wi-Fi, or use the wired option below. Allow Local Network if prompted.
2. On the host choose **Host on This Mac**. Check **Settings → Require My Approval** if you want to review each join. Choose **Start Hosting**. Only the host needs [Screen & System Audio Recording](https://support.apple.com/guide/mac-help/mchld6aa7d23/mac) for the new **OpenAirDisplay** entry. If missing, click **Copy App Path** in the app and choose **Open Settings…**. Under **Privacy & Security → Screen & System Audio Recording**, use **+** in the screen recording section, press **⇧⌘G**, paste the path, press Return and choose **Open**. Enable the new entry, quit and reopen the app, then start hosting again. **Show in Finder** also locates this exact copy. Leave older entries intact. Allow incoming connections and optionally notifications if asked.
3. On another Mac, choose **Use as Display**. Pick a nearby host by IP and connection, or type its numeric IPv4 address and choose **Continue**. Pasting the full displayed HTTP address works too. Enter or paste the eight digits from the host and choose **Connect**. On a browser receiver, load the full address including the port in Chrome or Edge. Reload earlier tabs to get the current pairing page.
4. If a four-digit number appears, compare it on both devices. The host must choose **Allow** for that request. Choose **Full Screen** in the viewer. Repeat for each additional display using a fresh eight-digit passcode.
5. On the host choose **Arrange Displays…** and arrange the new screens in [Displays settings](https://support.apple.com/guide/mac-help/mh40768/mac). Keep each in extended mode. Start with non-sensitive windows. The host controls all input. The app sends video and the Mac pointer only.

### Approval, notifications and controls

- **Require My Approval** is saved for this Mac and starts **off**. Anyone on the selected network with a valid fresh code can connect in this mode. Turn it on with the gear, **⌘,** or the running host’s status menu to review each request. Changing modes cancels the pending request and keeps existing streams.
- With approval enabled, one request at a time shows the observed IP, reported app or browser type and a matching number. The host comes forward even if tucked away. Compare the number directly with the intended receiver. **Deny** is the safe default. A request expires after 45 seconds or five seconds without polling. Choose **Cancel Request** on the receiver to leave. Use the new code to retry. No screen, authorization token or video is issued before **Allow** in this mode.
- A successful connection can trigger one macOS notification. App and browser labels are unverified hints. The IP is the TCP source. System Settings → Notifications controls alerts. The host window and status menu also show the receiver and IP.
- The status icon appears as soon as hosting starts, including with zero receivers. Use the yellow minimize button or **⌘M** to tuck the controls into the menu bar while hosting or receiving. The Dock icon disappears. Waiting hosts stay available, and existing streams continue. Before hosting or connecting, minimize works normally in the Dock. Click the displays icon in the menu bar for current network, address, next code, approval switch and individual disconnects. Click the address to copy it. Menu code visibility is limited to local, active, non-mirrored screens. The code is withheld while a request is pending, pairing is paused or all slots are full. Reopen the menu after a session change. **Show OpenAirDisplay** or reopening from Finder restores the controls and Dock icon. Leaving a receiver session restores normal app mode. A host stays available after its last receiver leaves until hosting stops. On a receiver, **Show Display** brings its video forward.
- Host rows read **Open Air 1 display**, **Open Air 2 display** and **Open Air 3 display**. Empty rows say **Slot available**. The macOS monitor names stay Open Air 1 through Open Air 3.
- **Disconnect** in the host window or status menu asks **Do you want to disconnect?** for that receiver. The stream continues while you decide. **No** is the highlighted default. Return, keypad Enter, Escape, closing the prompt and clicking No keep it connected. Only an explicit **Yes** removes that session. A replacement in the same slot is protected. The menu can show the prompt with the controls still tucked away.
- On a receiver, leave full screen with Escape. **Leave** or **Disconnect** releases its own display. Removing a display may move windows. **Stop Hosting** always opens one confirmation, even with no displays. Return or Escape cancels. Only the explicit red confirmation stops the host. Sleep, locking the session and loss of the selected link end streaming for safety.

## Switch to Thunderbolt

1. Keep Wi-Fi connected for internet. Use a Thunderbolt data cable from the host to the other Mac. For a second wired receiver use the other port and a compatible computer and cable. All display slots use the same selected network. There is no mixed Wi-Fi and cable mode.
2. Watch the connection row in the Mac app. The host checks the Thunderbolt Bridge’s link and IPv4 address about once a second. A cable may be detected before an address is assigned. **Use Thunderbolt** appears when the host side is ready. This does not guarantee the far end supports networking. The app never changes your Mac’s network settings or switches automatically.
3. Select **Use Thunderbolt**. Before hosting, this simply selects the link. While hosting, review the warning and choose **Switch Connection** only when ready. A successful switch disconnects all paired displays and can move windows back to the Mac. If opening the new listener fails, the existing host stays up. **Use Wi-Fi** switches back the same way.
4. Choose **Start Hosting** if needed. On each laptop use the new numeric address from the host. Use a fresh code for each one, then **Full Screen**. The Wi-Fi URL cannot join the wired session. If the selected interface, subnet or address disappears, hosting stops. Reconnect or select another ready link and start again. If one peer disconnects while the bridge remains active at the same address, others can continue.

The host accepts a private IPv4 subnet or a valid self-assigned `169.254.x.x/16` on the Thunderbolt Bridge. Use matching subnets at both ends. If already configured, a private address takes precedence. The bridge subnet must be distinct from Wi-Fi. Check **System Settings → Network → Thunderbolt Bridge** on the Macs if the link never becomes ready. See [Apple’s Thunderbolt networking guide](https://support.apple.com/en-ie/guide/mac-help/mchld53dd2f5/27/mac/27) and the [IPv4 link-local address specification](https://www.rfc-editor.org/rfc/rfc3927.html#section-2.1).

On Windows, look for a working Thunderbolt networking or USB4 network adapter and an on-link IPv4 address. Microsoft describes [USB4 networking and automatic addressing](https://learn.microsoft.com/en-us/windows-hardware/design/component-guidelines/usb4-interdomain-connections). A USB-C connector alone is insufficient. Compatibility with this specific Mac and Windows laptop needs a cable test. Windows receivers use a browser. File sharing is unnecessary.

## How full screen adapts

The native Mac player measures screen points and backing scale, then remeasures its unobstructed full-screen video area. Its window shows decoded dimensions, frame rate and decode time. It preserves aspect ratio and hides its controls in full screen.

In a browser use **Full Screen** on the page or double-click the video. Browser window maximization alone can leave the controls visible. No resolution selection is needed.

- At pairing, the browser reports its screen size and device pixel ratio. In full screen it measures the actual video area after browser chrome, display cutouts and safe areas. It checks the device-pixel content box against the CSS dimensions times the device pixel ratio. A 1280 × 832 point MacBook can start at 2560 × 1664 and switch to 2560 × 1600 if only 800 points of height are available. Other receivers keep their own dimensions.
- The host selects 2× HiDPI for sufficiently large, high-density monitors and 1× otherwise. It checks the actual macOS backing pixels before capture. The same virtual monitor and WebRTC session stay connected during a mode change. After a short settling interval, there may be a brief pause while the encoder restarts. macOS can reposition windows when the desktop itself changes size.
- Leaving full screen retains the last mode. The whole desktop scales to fit the window, so the preview can have unused margins. Moving to a different monitor updates the stream if the browser reports a different screen or pixel density. Re-entering full screen remeasures the available area.
- The browser can see the OS’s rendering surface. macOS display scaling, browser privacy settings or page zoom can make that differ from the physical panel grid. For best results use normal browser zoom. Full screen corrects the initial estimate using the actual viewport. A reserved menu bar or notch area stays outside the usable rectangle. The video preserves aspect ratio without cropping or stretching. H.264 pixel rounding may leave a thin edge.
- Each stream is limited to 3840 pixels along its longest edge and 8,294,400 pixels in total. Oversized requests scale down proportionally. If a large stream fails to start or decode, the host or browser can retry at a smaller size with approximately the same proportions and a 2,073,600-pixel budget. A reconnect retries full resolution. Decoder support still depends on the receiver.

### Reading the numbers

Press **Esc** to see the current decoded dimensions and frame rate. When WebRTC exposes the counters, the header also shows average decode and jitter-buffer time per frame over the most recent interval. These include browser processing and packet buffering. They do **not** measure the complete delay from moving the mouse to seeing the result. Full screen is unobstructed.

## If a laptop can’t connect

- **Recording permission** — Check the exact installed copy. A DMG install normally goes to `/Applications/OpenAirDisplay.app`. A user-only install may be in `~/Applications`. Use **Copy App Path** to identify the active copy. A previous refusal can prevent a repeated system prompt. The operating system may need a [relaunch after permission is granted](https://developer.apple.com/documentation/screencapturekit/capturing-screen-content-in-macos). Quit and reopen the installed copy after granting permission.
- **No page** — Check that hosting is running, use the address on the Mac, and verify that all machines can reach each other on the same IPv4 subnet. Check firewall and Local Network permissions. Avoid guest Wi-Fi, proxies and VPN routes that prevent direct local connections. Keep the firewall enabled.
- **Code rejected** — Read the current code on the Mac. After five mistakes from one IP or ten total for a code, pairing pauses for 30 seconds and the code changes. Existing streams continue. A failed video negotiation also consumes a correct code.
- **Paired but no video** — Check the message in the Mac app, Screen Recording permission and display mirroring. Use a browser that permits WebRTC video over a local HTTP page. The network and browser must allow direct UDP from the same address used for pairing. Some browser or VPN policies limit WebRTC to the default route. If the cable page loads but video fails, try another current browser. If needed, use **Use Wi-Fi** on the host and rejoin at the new address. There is no automatic fallback.
- **Slow or blurry video** — Try the same 5 GHz or 6 GHz access point and bring the laptops closer. The non-fullscreen header shows the browser’s reported receive frame rate when available. Still desktops naturally produce fewer new frames. The size fallback handles video startup failures. There is no continuous bandwidth adaptation in this prototype.

## Privacy and transport

Use only a network and receivers you trust. Anyone at a paired laptop can see and record everything on its virtual desktop, including notifications or windows moved there by macOS. The app excludes its own windows from the capture filter. It requests no camera, microphone, keyboard monitoring or remote-control access.

The Mac binds TCP and each UDP socket to the selected interface index and its exact IPv4 address. It offers only that address as a WebRTC host candidate. Wi-Fi requires a private address. Only Thunderbolt Bridge also permits self-assigned IPv4. The server checks the source address and subnet, HTTP Host and POST Origin. There is no port forwarding, external signaling, external STUN or TURN service. Bonjour advertises only a service name, port, version and local IP on the selected link. The native receiver can also use a manual IP. Pairing and WebRTC signaling use **plain HTTP on TCP 8787**. A network observer could see a code or session information. An active attacker on the LAN could alter the page or signaling. WebRTC encrypts the media using DTLS-SRTP, which does not authenticate that HTTP page. Never expose the listener publicly.

Each join gets a separate WebRTC peer, an ephemeral UDP port restricted to the pairing IP, and a session token used only in memory for status, display resizing and disconnection. No session can send remote input. During normal hosting, displays are created only after WebRTC connects. Pion sends each encoded frame by a unique session ID, so late callbacks cannot feed a replacement client. Leaving a tab open keeps its display active until disconnection.

## Implementation and limits

- SwiftUI host, private CoreGraphics virtual displays, ScreenCaptureKit with the exact virtual display ID and VideoToolbox H.264 hardware encoding. The capture path checks that the screen is active, independent, non-built-in and has the expected vendor and serial number. There is no built-in-screen fallback.
- The target is up to 60 fps per monitor with approximately 5–29 Mbps per stream depending on pixel count. The capture queue holds three buffers. VideoToolbox uses low-latency hardware encoding with no frame reordering. Where supported, the receiver requests a zero jitter-buffer target. The browser still chooses the effective delay. Latency, actual frame rate and legibility depend on content, the link, client codec support and display scaling.
- Apple Silicon only for this build. The virtual display interface is private and can change between macOS versions. The app is locally ad hoc signed. A rebuild may require authorizing the installed copy again. No login item, driver or system extension is installed.
- To remove 0.4, end your sessions, quit and move the installed OpenAirDisplay.app to the Trash. This leaves your project files intact.

## Repository layout

| Location | Contents |
| --- | --- |
| [Host](Host/) | SwiftUI and AppKit controls, discovery, virtual displays, capture, native video and encoding. |
| [Transport](Transport/) | Go and Pion WebRTC, signaling, network selection, authorization and the bundled [browser receiver](Transport/web/). |
| [Tests](Tests/) | Native, browser, synthetic playback and opt-in hardware checks. Go tests live with the transport. |
| [Design](Design/) | [Frozen design references](Design/Approved/README.md), alternative mockups and an offline renderer. The original two-slot layouts predate build 7. |
| [Packaging](Scripts/package_dmg.py) | Local, verified drag-and-drop DMG creation. |
| [Documentation](Documentation/) | [Project context](Documentation/PROJECT_CONTEXT.md), [checkpoints](Documentation/CHECKPOINTS.md) and the [transfer guide](Documentation/TRY_ON_ANOTHER_MAC.md). |
| [Verification](VERIFICATION.md) | Measured results, test conditions, release digest and remaining hardware checks. |

## Build and verify

Use an Apple Silicon Mac, Xcode with the macOS 26 SDK or newer and an arm64 Go toolchain matching [go.mod](Transport/go.mod). The deployment target is macOS 15. The virtual display API is private, so verify your OS version before relying on it. From the project root, [build.sh](build.sh) uses `.build/go/bin/go` if present, then Go on PATH. Module and compiler caches live under `.build`. A clean checkout needs access to download modules verified against [go.sum](Transport/go.sum).

```sh
./build.sh
codesign --verify --strict ".build/OpenAirDisplay.app"
```

For a first installation, move **OpenAirDisplay.app** from `.build` into your user Applications folder. If you already have the approved build, leave it in place when testing new source. Never overwrite a running build. This ad hoc build is unnotarized and macOS may block a transferred copy. See [Apple’s app safety guidance](https://support.apple.com/en-us/102445). Launch only the installed copy when granting permissions.

### Package a disk image

On macOS use Python 3.9 or later, the built-in disk image utilities and Xcode command-line tools. After building from source, run the following from the repository root.

```sh
python3 Scripts/package_dmg.py
python3 Scripts/package_dmg.py --verify
```

The [packager](Scripts/package_dmg.py) takes `.build/OpenAirDisplay.app` by default and writes `Releases/OpenAirDisplay.dmg`. It verifies the bundle and mounted contents, ejects the volume and prints the SHA-256. It refuses to overwrite an existing image. Use `--image /path/to/another.dmg` for a new test output. Pass `--app` to choose a specific signed bundle.

For the approved host installation, verify the existing distribution without rebuilding, signing or replacing anything.

```sh
python3 Scripts/package_dmg.py --app "$HOME/Applications/OpenAirDisplay.app" --verify
shasum -a 256 Releases/OpenAirDisplay.dmg
```

Keep the image outside Git history. Attach the verified DMG as a release asset. Regenerating a disk image may change its checksum even with identical app files.

### Optional checks

The race suite uses temporary local sockets and a simulated bridge. The view check renders SwiftUI fixtures. The windows check uses an isolated local test host and exercises the real minimize button and status menu. Discovery uses a local-only Bonjour service. These tests need no desktop capture.

```sh
./build.sh test
./build.sh views
./build.sh windows
./build.sh discovery
```

The optional browser check uses Node.js 20 or later, npm, Playwright Core 1.66.1 and its Chrome for Testing build. Use the following on a clean checkout with private Wi-Fi available. The npm and browser installs go under the ignored build directory.

```sh
./build.sh synthetic
npm install --prefix .build/browser-tools --no-save --ignore-scripts playwright-core@1.66.1
PLAYWRIGHT_BROWSERS_PATH="$PWD/.build/browsers" node .build/browser-tools/node_modules/playwright-core/cli.js install chromium --no-shell
PLAYWRIGHT_PATH="$PWD/.build/browser-tools/node_modules/playwright-core" node Tests/browser.cjs
PLAYWRIGHT_PATH="$PWD/.build/browser-tools/node_modules/playwright-core" node Tests/native.cjs
```

The test accepts the host’s own address on an ephemeral port. It sends moving synthetic patterns through the production encoder and transport. Temporary test credentials pass through a private process pipe. It never reads a desktop. The installed app needs none of the development tools.

For optional hardware diagnostics, `./build.sh displays` and `./build.sh capture` only compile `.build/test-displays` and `.build/test-capture`. Run either manually only when all host applications are closed and moving windows is safe. They create three temporary virtual displays. The capture diagnostic counts frames on those virtual displays, discards video, and requires recording consent for its own process. Exit 77 indicates a skipped check. These tools are separate from the installed app.

See [local verification results](VERIFICATION.md) for measured performance and remaining hands-on checks.
