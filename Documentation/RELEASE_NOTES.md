# OpenAirDisplay 0.4 · Build 7

Use a Mac as a host or a display. The host can extend its desktop to three independent remote screens, each with its own resolution. The host keeps keyboard and pointer control.

## Download and install

Get **OpenAirDisplay.dmg** from this release. The app requires Apple silicon and macOS 15 or later. Browser receivers on Mac and Windows need no installation.

- SHA-256 `3dcf0c2e46b89a28ca3067c5523016d08ef86d21a830f50fa5ede74b711474be`
- The app is ad hoc signed and has no Apple notarization. Review [Apple’s guidance for downloaded apps](https://support.apple.com/en-us/102445) if macOS blocks it. Keep system protections enabled. Use the browser receiver if needed.
- Open the DMG, drag **OpenAirDisplay.app** to **Applications**, eject the image, then open the installed copy. If you already use this exact build, keep it in place.
- Allow Local Network if asked. Only a host needs Screen & System Audio Recording.

## Pair a display

1. Choose **Host on This Mac** and **Start Hosting** on the Mac with the windows you want to move.
2. On the other Mac, use **Use as Display** and select the nearby host or enter its IP. A browser receiver can open the full address shown on the host in Chrome or Edge.
3. Use the fresh eight-digit code for each display. The optional **Require My Approval** setting starts off. With it enabled, compare the matching number and choose **Allow** on the host.
4. Use Full Screen on each receiver and Arrange Displays on the host.

## Host controls and limits

- Minimize to the menu bar even while waiting for the first connection. Disconnect names the individual display and defaults to **No**. Stop Hosting has a separate confirmation.
- Use a trusted local network. Pairing uses plain HTTP. WebRTC encrypts the video. Wi-Fi is the default. Thunderbolt Bridge is opt-in and still needs physical cable testing.
- macOS virtual display support uses a private API. Compatibility may change with OS updates. The 60 fps target depends on resolution, hardware and network conditions. Three concurrent streams were tested with synthetic content on one M2 Mac. Physical three-receiver and transferred M1 tests remain open.
