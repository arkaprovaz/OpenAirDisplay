<p align="center">
  <img src="Documentation/Images/icon.png" width="112" height="112" alt="OpenAirDisplay app icon with two overlapping displays" />
</p>

<h1 align="center">OpenAirDisplay</h1>

<p align="center">
  <strong>Use a compatible browser on a nearby device to extend your Mac’s desktop.</strong><br />
  OpenAirDisplay is <strong>completely free and open source</strong>.
</p>

<p align="center">
  <img src="Documentation/Images/macos.svg" alt="macOS 15 or later on Apple silicon" />
  <a href="https://github.com/arkaprovaz/OpenAirDisplay/releases/tag/v0.4-build7"><img src="Documentation/Images/release.svg" alt="Version 0.4, Build 7" /></a>
  <img src="Documentation/Images/download.svg" alt="Build 7 DMG size, 6.4 MiB" />
  <img src="https://img.shields.io/badge/price-100%25%20Free-brightgreen" alt="100% free" />
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-MIT-lightgrey" alt="MIT License" /></a>
</p>

<p align="center">
  <a href="https://arkaprovaz.github.io/OpenAirDisplay/"><strong>Website</strong></a> ·
  <a href="https://github.com/arkaprovaz/OpenAirDisplay/releases/latest/download/OpenAirDisplay.dmg"><strong>Download DMG</strong></a> ·
  <a href="Documentation/TRY_ON_ANOTHER_MAC.md"><strong>Setup Guide</strong></a> ·
  <a href="https://github.com/arkaprovaz/OpenAirDisplay/releases/latest"><strong>Release Notes</strong></a> ·
  <a href="https://github.com/arkaprovaz/OpenAirDisplay/tree/main"><strong>Source Code</strong></a>
</p>

---

## Why OpenAirDisplay?

Keep your editor on your Mac, drag a preview onto a spare computer and put your notes on a tablet. OpenAirDisplay adds up to **three independent screens**. You control all of them with the Mac’s keyboard and pointer.

Only an **Apple silicon Mac running macOS 15 or later** can host. On a nearby device, join the same **trusted private network** and open the Mac’s local address in a [compatible browser](#receiver-compatibility). No receiver app, extension, shared Apple account or cloud service is required.

## How It Looks

<p align="center">
  <img src="Documentation/Images/host-and-receiver.png" width="840" alt="A Mac hosting over Wi-Fi with one display connected and two slots available, beside another Mac with Use as Display selected and a list of nearby hosts" />
</p>
<p align="center">
  <em>The host manages displays on the left. A second Mac finds nearby hosts on the right.</em>
</p>

These previews use the Build 7 interface with sample devices and masked codes.

### Pair a display

In a browser, open the **Host address** shown on the Mac. In the Mac app, select a nearby host or enter its IP address. Type the host’s **eight-digit passcode**. If **Require My Approval** is on, compare the four-digit number on both screens before choosing **Allow** on the host.

<p align="center">
  <img src="Documentation/Images/pairing.png" width="840" alt="The receiver’s empty eight-digit passcode form beside the host’s optional approval prompt with Deny and Allow buttons" />
</p>

### Arrange your screens

Choose **Arrange Displays…** on the host and match the layout to your desk. Each connected display shows its own resolution. You can disconnect one without interrupting the others.

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="Documentation/Images/displays-dark.png" />
    <img src="Documentation/Images/displays-light.png" width="500" alt="Host controls with three independent displays connected at different resolutions, each with its own Disconnect button" />
  </picture>
</p>
<p align="center">
  <a href="Documentation/Images/displays-light.png">Light appearance</a> ·
  <a href="Documentation/Images/displays-dark.png">Dark appearance</a>
</p>

---

## Features & How They Help You

| Feature | What you can do |
| --- | --- |
| **Independent desktops** | Keep the Mac’s own screen and add up to three more. Even two browser windows on one computer can hold different desktops. |
| **Mac or browser receiver** | Find a nearby host in the Mac app, or use a compatible browser on a computer, phone, tablet or TV. |
| **Automatic sizing** | Each desktop adjusts to the screen size and pixel density the receiver reports. No manual resolution selection is needed. |
| **Optional approval** | Review each new connection on the host. Turning approval on keeps existing displays connected. |
| **Menu bar controls** | Minimize the app while streaming. The displays icon keeps the address, pairing controls and disconnect actions within reach. |
| **Connection choice** | Start with Wi-Fi. [Thunderbolt Bridge](#switch-to-thunderbolt) is also available for compatible machines and still needs physical cable testing. |

## Quick Controls

| Action | How |
| --- | --- |
| Open settings | Click the gear or press **⌘,** on the Mac. |
| Tuck away the controls | Press **⌘M** while hosting or receiving. Use **Show OpenAirDisplay** in the menu bar to bring them back. |
| Fill a screen | Choose **Full Screen** where supported. On a desktop browser you can also double-click the video. Press **Esc** to exit. |
| Move windows between screens | On the host, choose **Arrange Displays…**, then drag windows across the matching edges. |
| Remove one display | Choose **Disconnect** for that display and confirm **Yes**. **Return** and **Esc** keep it connected. |
| End the session | Choose **Stop Hosting** and confirm. Windows may move back to your Mac. |

---

## Getting Started

Install the app on the **host Mac**. If you’re using a browser on the other device, skip the download there and [connect to the host](#try-it-now).

### Receiver compatibility

The browser needs **JavaScript**, **WebRTC with H.264 video playback** and local network access to the Mac. The pairing page can load even when video won’t play. Streaming also needs a direct UDP connection between the devices.

| Device | What to try |
| --- | --- |
| **Mac or Windows PC** | Start with a current version of Chrome or Edge. The native Mac receiver requires Apple silicon and macOS 15 or later. |
| **Linux PC or Chromebook (ChromeOS)** | Try a current browser with H.264 enabled for WebRTC. Codec support can vary by browser build. |
| **Android phone or tablet, iPhone or iPad** | Try the local address in an up-to-date browser. Allow local network access and video playback if prompted. Full screen may be unavailable. |
| **Android TV or other smart TV** | A TV browser may work if it meets the same requirements and lets you enter the code. Support depends on the model and browser. |

**What’s been tested?** [Build 7 tests](VERIFICATION.md#three-simultaneous-sessions-in-build-7) used synthetic video in two Chromium sessions and the native receiver on one M2 Mac. Windows screen sizes were simulated. The [separate M1 Mac browser trial](VERIFICATION.md#separate-hands-on-report) used version 0.2. Physical Windows, Linux, ChromeOS, mobile and TV receivers remain unverified.

### Install the Mac app

1. [Download OpenAirDisplay.dmg](https://github.com/arkaprovaz/OpenAirDisplay/releases/latest/download/OpenAirDisplay.dmg) and compare its SHA-256 with the [release notes](https://github.com/arkaprovaz/OpenAirDisplay/releases/latest) for that version.
2. Open the disk image, drag **OpenAirDisplay.app** to **Applications**, wait for the copy to finish and eject the image.
3. Open the installed copy. Allow **Local Network** if prompted. If you already have Build 7 installed, you can keep it.

**First launch.** The app is locally ad hoc signed. Apple has not notarized it, so macOS may block it. Keep system protections enabled and follow [Apple’s guidance for downloaded apps](https://support.apple.com/en-us/102445). If macOS reports damage or malware, leave the app closed.

[Set up another Mac](Documentation/TRY_ON_ANOTHER_MAC.md) · [Build from source](#build-and-verify) · [Build 7 checksum and testing notes](Documentation/RELEASE_NOTES.md)

### Try it now

1. **On the host Mac**, join a trusted private Wi-Fi network and keep the Mac awake. Choose **Host on This Mac**, then **Start Hosting**. To review each join, first enable **Settings → Require My Approval**. It starts off.
2. **Grant the host permission** under **System Settings → Privacy & Security → [Screen & System Audio Recording](https://support.apple.com/guide/mac-help/control-access-screen-system-audio-recording-mchld6aa7d23/mac)**. Enable OpenAirDisplay, quit and reopen it if asked, then start hosting again. Allow incoming connections if prompted. Receivers don’t need recording access.
3. **On the receiving device**, join the same private network.
   - **Browser** — Open the exact **Host address** shown on your Mac, including `http://` and port `8787` (for example, `http://192.168.1.10:8787`). Pair on that local page. The [public website](https://arkaprovaz.github.io/OpenAirDisplay/) is for instructions and downloads only.
   - **Mac app** — Choose **Use as Display**, then select a nearby host or enter its IP and choose **Continue**.
4. **Enter the current passcode**, choose **Connect** and complete the optional approval step. Use **Full Screen** if available. Each additional display needs a fresh code.
5. **Back on the host**, open **Arrange Displays…** and set each new screen to **Extended Display** in [Displays settings](https://support.apple.com/guide/mac-help/displays-settings-on-mac-mh40768/mac). Try moving a non-sensitive window across the edge of the screen.

<details>
<summary><strong>OpenAirDisplay is missing from the recording permission list</strong></summary>

Choose **Copy App Path** and **Open Settings…** in the app. In the recording list, click **+**, press **⇧⌘G**, paste the path and choose **Open**. Enable the installed copy, quit and reopen it, then start hosting again. **Show in Finder** identifies the exact copy.

</details>

<details>
<summary><strong>Approval, notifications and controls</strong></summary>

- **Require My Approval** is saved for this Mac and starts **off**. Anyone on the selected network with a valid fresh code can connect in this mode. Turn it on with the gear, **⌘,** or the running host’s status menu to review each request. Changing modes cancels the pending request and keeps existing streams.
- With approval enabled, one request at a time shows the observed IP, reported app or browser type and a matching number. The host comes forward even if tucked away. Compare the number directly with the intended receiver. **Deny** is the safe default. A request expires after 45 seconds or five seconds without polling. Choose **Cancel Request** on the receiver to leave. Use the new code to retry. No screen, authorization token or video is issued before **Allow** in this mode.
- A successful connection can trigger one macOS notification. App and browser labels are unverified hints. The IP is the TCP source. System Settings → Notifications controls alerts. The host window and status menu also show the receiver and IP.
- The status icon appears as soon as hosting starts, including with zero receivers. Use the yellow minimize button or **⌘M** to tuck the controls into the menu bar while hosting or receiving. The Dock icon disappears. Waiting hosts stay available, and existing streams continue. Before hosting or connecting, minimize works normally in the Dock. Click the displays icon in the menu bar for current network, address, next code, approval switch and individual disconnects. Click the address to copy it. Menu code visibility is limited to local, active, non-mirrored screens. The code is withheld while a request is pending, pairing is paused or all slots are full. Reopen the menu after a session change. **Show OpenAirDisplay** or reopening from Finder restores the controls and Dock icon. Leaving a receiver session restores normal app mode. A host stays available after its last receiver leaves until hosting stops. On a receiver, **Show Display** brings its video forward.
- Host rows read **Open Air 1 display**, **Open Air 2 display** and **Open Air 3 display**. Empty rows say **Slot available**. The macOS monitor names stay Open Air 1 through Open Air 3.
- **Disconnect** in the host window or status menu asks **Do you want to disconnect?** for that receiver. The stream continues while you decide. **No** is the highlighted default. Return, keypad Enter, Escape, closing the prompt and clicking No keep it connected. Only an explicit **Yes** removes that session. A replacement in the same slot is protected. The menu can show the prompt with the controls still tucked away.
- On a receiver, leave full screen with Escape. **Leave** or **Disconnect** releases its own display. Removing a display may move windows. **Stop Hosting** always opens one confirmation, even with no displays. Return or Escape cancels. Only the explicit red confirmation stops the host. Sleep, locking the session and loss of the selected link end streaming for safety.

</details>

## Privacy and transport

**Use only networks and receivers you trust.** Pairing and signaling travel over plain HTTP on TCP port 8787. Someone on the network could read a passcode or change the pairing page. WebRTC encrypts the video, but that protection does not cover the pairing page. Never expose the host to the public internet.

Each receiver sees its own extended desktop, including any notifications or windows that appear there. Someone using that device can record it. The host excludes the app’s own windows and sends video and the pointer only. **Receivers cannot control the Mac by keyboard, mouse or touch.** The app requests no camera or microphone access.

<details>
<summary><strong>How the local connection works</strong></summary>

The Mac binds TCP and each UDP socket to the selected interface index and its exact IPv4 address. It offers only that address as a WebRTC host candidate. Wi-Fi requires a private address. Only Thunderbolt Bridge also permits self-assigned IPv4. The server checks the source address and subnet, HTTP Host and POST Origin. There is no port forwarding, external signaling, external STUN or TURN service. Bonjour advertises only a service name, port, version and local IP on the selected link. The native receiver can also use a manual IP.

WebRTC uses DTLS-SRTP for the video stream. Each join gets a separate WebRTC peer, an ephemeral UDP port restricted to the pairing IP, and an in-memory session token for status, display resizing and disconnection. The host creates each display after WebRTC connects. Pion routes frames by session ID so late callbacks cannot feed a replacement client. Leaving a tab open keeps its display active until disconnection.

</details>

## Switch to Thunderbolt

Wi-Fi is the default. A compatible Thunderbolt Bridge can carry pairing and video over a cable. All displays use the same connection. Switching disconnects the current displays and requires fresh codes. **Physical cable tests are still pending.**

<details>
<summary><strong>Cable setup, network requirements and switching back to Wi-Fi</strong></summary>

1. Keep Wi-Fi connected for internet. Use a Thunderbolt data cable from the host to the other Mac. For a second wired receiver use the other port and a compatible computer and cable. All display slots use the same selected network. There is no mixed Wi-Fi and cable mode.
2. Watch the connection row in the Mac app. The host checks the Thunderbolt Bridge’s link and IPv4 address about once a second. A cable may be detected before an address is assigned. **Use Thunderbolt** appears when the host side is ready. This does not guarantee the far end supports networking. The app never changes your Mac’s network settings or switches automatically.
3. Select **Use Thunderbolt**. Before hosting, this simply selects the link. While hosting, review the warning and choose **Switch Connection** only when ready. A successful switch disconnects all paired displays and can move windows back to the Mac. If opening the new listener fails, the existing host stays up. **Use Wi-Fi** switches back the same way.
4. Choose **Start Hosting** if needed. On each wired receiver use the new numeric address from the host and a fresh code. The Wi-Fi URL cannot join the wired session. If the selected interface, subnet or address disappears, hosting stops. Reconnect or select another ready link and start again. If one peer disconnects while the bridge remains active at the same address, others can continue.

The host accepts a private IPv4 subnet or a valid self-assigned `169.254.x.x/16` on the Thunderbolt Bridge. Use matching subnets at both ends. If already configured, a private address takes precedence. The bridge subnet must be distinct from Wi-Fi. Check **System Settings → Network → Thunderbolt Bridge** on the Macs if the link never becomes ready. See [Apple’s Thunderbolt networking guide](https://support.apple.com/en-ie/guide/mac-help/mchld53dd2f5/27/mac/27) and the [IPv4 link-local address specification](https://www.rfc-editor.org/rfc/rfc3927.html#section-2.1).

On Windows, look for a working Thunderbolt networking or USB4 network adapter and an on-link IPv4 address. Microsoft describes [USB4 networking and automatic addressing](https://learn.microsoft.com/en-us/windows-hardware/design/component-guidelines/usb4-interdomain-connections). A USB-C connector alone is insufficient. Windows receivers use a browser. File sharing is unnecessary.

</details>

## How full screen adapts

The native Mac player measures screen points and backing scale, then remeasures its unobstructed full-screen video area. Its window shows decoded dimensions, frame rate and decode time. It preserves aspect ratio and hides its controls in full screen.

If your browser allows **Full Screen**, use the button on the page or double-click the video. Otherwise, keep watching in the browser window. Maximizing the window can leave the controls visible.

<details>
<summary><strong>Resolution changes, HiDPI limits and performance counters</strong></summary>

- At pairing, the browser reports its screen size and device pixel ratio. [Build 7](Transport/size.go) requires at least 320 device pixels on each side. The longer side can be at most four times the shorter one.
- In full screen the browser measures the actual video area after browser chrome, display cutouts and safe areas. It checks the device-pixel content box against the CSS dimensions times the device pixel ratio. A 1280 × 832 point MacBook can start at 2560 × 1664 and switch to 2560 × 1600 if only 800 points of height are available. Other receivers keep their own dimensions.
- The host selects 2× HiDPI for sufficiently large, high-density monitors and 1× otherwise. It checks the actual macOS backing pixels before capture. The same virtual monitor and WebRTC session stay connected during a mode change. After a short settling interval, there may be a brief pause while the encoder restarts. macOS can reposition windows when the desktop itself changes size.
- Leaving full screen retains the last mode. The whole desktop scales to fit the window, so the preview can have unused margins. Moving to a different monitor updates the stream if the browser reports a different screen or pixel density. Re-entering full screen remeasures the available area.
- The browser can see the OS’s rendering surface. macOS display scaling, browser privacy settings or page zoom can make that differ from the physical panel grid. For best results use normal browser zoom. Full screen corrects the initial estimate using the actual viewport. A reserved menu bar or notch area stays outside the usable rectangle. The video preserves aspect ratio without cropping or stretching. H.264 pixel rounding may leave a thin edge.
- Each stream is limited to 3840 pixels along its longest edge and 8,294,400 pixels in total. Oversized requests scale down proportionally. If a large stream fails to start or decode, the host or browser can retry at a smaller size with approximately the same proportions and a 2,073,600-pixel budget. A reconnect retries full resolution. Decoder support still depends on the receiver.

### Reading the numbers

Press **Esc** to see the current decoded dimensions and frame rate. When WebRTC exposes the counters, the header also shows average decode and jitter-buffer time per frame over the most recent interval. These include browser processing and packet buffering. They do **not** measure the complete delay from moving the mouse to seeing the result. Full screen is unobstructed.

</details>

## If a device can’t connect

<details>
<summary><strong>Recording permission</strong></summary>

Check the exact installed copy. A DMG install normally goes to `/Applications/OpenAirDisplay.app`. A user-only install may be in `~/Applications`. Use **Copy App Path** to identify the active copy. A previous refusal can prevent a repeated system prompt. The operating system may need a [relaunch after permission is granted](https://developer.apple.com/documentation/screencapturekit/capturing-screen-content-in-macos). Quit and reopen the installed copy after granting permission.

</details>

<details>
<summary><strong>The page won’t open or Connect does nothing</strong></summary>

Check that hosting is running and use the current address on the Mac. Both devices must be able to reach each other on the same IPv4 subnet. Check firewall and Local Network permissions. Avoid guest Wi-Fi, proxies and VPN routes that prevent direct local connections. Keep the firewall enabled.

If the form appears but won’t respond, enable JavaScript and try a current browser. The [browser receiver](Transport/web/view.js) uses `ResizeObserver`, `fetch` and `AbortSignal.timeout()`, which older built-in browsers may lack.

</details>

<details>
<summary><strong>Code rejected</strong></summary>

Read the current code on the Mac. After five mistakes from one IP or ten total for a code, pairing pauses for 30 seconds and the code changes. Existing streams continue. A failed video negotiation also consumes a correct code.

</details>

<details>
<summary><strong>Paired but no video</strong></summary>

Check the message in the Mac app, Screen Recording permission and display mirroring. The browser must allow WebRTC video on a local HTTP page and direct UDP from the same IP address used for pairing. Some browser or VPN policies limit WebRTC to the default route. Try another current browser and use a fresh code. If needed, choose **Use Wi-Fi** on the host and rejoin at the new address. There is no automatic fallback.

</details>

<details>
<summary><strong>Slow or blurry video</strong></summary>

Try the same 5 GHz or 6 GHz access point and bring the devices closer to it. The header outside full screen shows the browser’s reported receive frame rate when available. Still desktops naturally produce fewer new frames. The size fallback handles video startup failures. There is no continuous bandwidth adaptation in this prototype.

</details>

---

## Implementation and limits

**Performance varies by device and network.** Tests with three separate receivers, an M1 installation from the DMG and a physical Thunderbolt cable are still pending. See [verification results](VERIFICATION.md) for measurements and remaining hardware checks.

- SwiftUI host, private CoreGraphics virtual displays, ScreenCaptureKit with the exact virtual display ID and VideoToolbox H.264 hardware encoding. The capture path checks that the screen is active, independent, non-built-in and has the expected vendor and serial number. There is no built-in-screen fallback.
- The target is up to 60 fps per monitor with approximately 5–29 Mbps per stream depending on pixel count. The capture queue holds three buffers. VideoToolbox uses low-latency hardware encoding with no frame reordering. Where supported, the receiver requests a zero jitter-buffer target. The browser still chooses the effective delay. Latency, actual frame rate and legibility depend on content, the link, client codec support and display scaling.
- Apple silicon only for this build. The virtual display interface is private and can change between macOS versions. The app is locally ad hoc signed. A rebuild may require authorizing the installed copy again. No login item, driver or system extension is installed.
- To remove 0.4, end your sessions, quit and move the installed OpenAirDisplay.app to the Trash. This leaves your project files intact.

## Build and verify

Use an Apple silicon Mac, Xcode with the macOS 26 SDK or newer and an arm64 Go toolchain matching [go.mod](Transport/go.mod). The deployment target is macOS 15. The virtual display API is private, so verify your OS version before relying on it. From the project root, [build.sh](build.sh) uses `.build/go/bin/go` if present, then Go on PATH. Module and compiler caches live under `.build`. A clean checkout needs access to download modules verified against [go.sum](Transport/go.sum).

```sh
git clone https://github.com/arkaprovaz/OpenAirDisplay.git
cd OpenAirDisplay
./build.sh
codesign --verify --strict ".build/OpenAirDisplay.app"
```

For a first installation, move **OpenAirDisplay.app** from `.build` into your user Applications folder. If you already have the approved build, leave it in place when testing new source. Never overwrite a running build. This ad hoc build is unnotarized and macOS may block a transferred copy. See [Apple’s app safety guidance](https://support.apple.com/en-us/102445). Launch only the installed copy when granting permissions.

### Package a disk image

<details>
<summary><strong>Create or verify a local DMG</strong></summary>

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

</details>

### Optional checks

<details>
<summary><strong>Run the test suites and optional hardware diagnostics</strong></summary>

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

</details>

## Repository layout

| Location | Contents |
| --- | --- |
| [Host](Host/) | SwiftUI and AppKit controls, discovery, virtual displays, capture, native video and encoding. |
| [Transport](Transport/) | Go and Pion WebRTC, signaling, network selection, authorization and the bundled [browser receiver](Transport/web/). |
| [Tests](Tests/) | Native, browser, synthetic playback and opt-in hardware checks. Go tests live with the transport. |
| [Design](Design/) | [Frozen design references](Design/Approved/README.md), [alternative mockups](Design/Previews/Glass/) and an offline renderer. The original two-slot layouts predate build 7. |
| [Packaging](Scripts/package_dmg.py) | Local, verified drag-and-drop DMG creation. |
| [Documentation](Documentation/) | [Project context](Documentation/PROJECT_CONTEXT.md), [checkpoints](Documentation/CHECKPOINTS.md) and the [transfer guide](Documentation/TRY_ON_ANOTHER_MAC.md). |
| [Verification](VERIFICATION.md) | Measured results, test conditions, release digest and remaining hardware checks. |

## License

OpenAirDisplay is completely free and open source under the [MIT License](LICENSE). You can use, modify and distribute it, including commercially. Keep the copyright and license notice in all copies or substantial portions of the software.

Third-party components retain their own licenses. The Mac app includes their notices in `OpenAirDisplay.app/Contents/Resources/ThirdPartyNotices.txt`.
