# OpenAirDisplay checkpoints

[Original design archive and visual index](../Design/Approved/README.md) · D is the implementation baseline. Individual renderings are static studies.

## Resume here — 2026-12-20

**Approved baseline · OpenAirDisplay 0.4 build 7.** The signed app at `~/Applications/OpenAirDisplay.app` on the development Mac was kept byte for byte. The only distribution is `Releases/OpenAirDisplay.dmg` for Apple silicon, macOS 15+. SHA-256 `3dcf0c2e46b89a28ca3067c5523016d08ef86d21a830f50fa5ede74b711474be`. See the [release notes](RELEASE_NOTES.md), [installation guide](TRY_ON_ANOTHER_MAC.md) and [verification](../VERIFICATION.md#distribution-and-clean-source-check).

**Repository and release.** [OpenAirDisplay](https://github.com/arkaprovaz/OpenAirDisplay) is free and open source under the [MIT license](../LICENSE). The license was added on `main` after the [build 7 release](https://github.com/arkaprovaz/OpenAirDisplay/releases/tag/v0.4-build7). Its tag still pairs the initial source commit with the approved DMG. Keep binaries in GitHub Releases and out of Git history.

**Website live.** [OpenAirDisplay](https://arkaprovaz.github.io/OpenAirDisplay/) and its [setup guide](https://arkaprovaz.github.io/OpenAirDisplay/#setup) are published from `main` → `/docs` with HTTPS enforced. The [first deployment](https://github.com/arkaprovaz/OpenAirDisplay/actions/runs/50641712257) succeeded at `8196ea6`. The [entry page](../docs/index.html) links to the single [latest DMG](https://github.com/arkaprovaz/OpenAirDisplay/releases/latest/download/OpenAirDisplay.dmg). The README has its own images and links to the site.

**Website checks.** At launch the download matched the build 7 digest and live files matched the checkout. Pages returned 404 for both handoff files, the README and the DMG. Regression checks cover light and dark layouts in Chromium and WebKit, all six steps, both receiver options and enlarged images. Local Chromium checks also cover 320 through 1920 pixels, 200% text, increased contrast, reduced motion and a no-script fallback. Physical device and assistive technology checks remain open.

**Current website.** The [compatibility guide](https://arkaprovaz.github.io/OpenAirDisplay/#compatibility) separates browser requirements from [hands-on evidence](../VERIFICATION.md). Only a supported Mac can host. The demo pairs once with a masked code, then moves Notes automatically across two clipped screens. Check pause and resume on phones, both transfer directions and the static connected view with reduced motion. Recheck the MIT link, the equal-size buttons, the Step 1 arrow, and the Step 4 Mac receiver inline and enlarged. For link previews, check the HTML without JavaScript and fetch the 512 × 512 [app icon](../docs/assets/app-icon.png) from the published project path.

**Site assets.** The [website notes](PROJECT_CONTEXT.md#product-website) identify the public files and sources. The host and disconnect renders are local fixtures under `.build/Screenshots/Disconnect/`. Other current fixtures are under `.build/Screenshots/Build7/`. Preserve the [frozen references](../Design/Approved/README.md). Project records live under `Documentation/`, outside the published directory.

**Build 7 disconnect behavior.** The host shows “Open Air 1 display” through “Open Air 3 display” and “Slot available”. Window and menu use one [confirmation](../Host/Disconnect.swift) bound to the original session. The final choice of **No** as the highlighted default supersedes the earlier Yes suggestion. Return, keypad Enter, Escape, dismissal and No keep the stream. Only an explicit Yes disconnects. Stop Hosting retains its own Cancel default. The [view tests](../Tests/Views.swift) and [mixed test](../Tests/native.cjs) cover keyboard behavior, stale prompts and continued streaming.

**Crash fixed in build 6.** Build 5 routed the yellow button to an AppKit action that clicked it again when there was no active receiver. Three local reports matched the build 5 executable. The new app leaves the standard button wiring alone. Hosting now creates the menu immediately, even with no receivers. Idle first launch retains Dock behavior. An isolated waiting host passed six minimize and menu restore cycles within a 16-cycle AppKit test. Synthetic mixed playback and menu restoration passed. No production host or system permission changes were made by the agent. Keep the fixed app in place.

**Permission step.** The owner reported the recording entry missing during earlier setup. Ad hoc build changes can require a fresh grant. If needed use **Copy App Path**, **Open Settings…**, then **+** under Screen & System Audio Recording. Press **⇧⌘G**, paste the path, press Return and choose Open. Enable the app and quit and reopen it. The owner controls this grant. Live hosting after the fix still requires a user trial.

**Working scope.** [Mac app](../Host/Application.swift), [native client](../Host/Client.swift), [Bonjour](../Host/Discovery.m), [native video](../Host/Receiver.m), [browser](../Transport/web/), [host](../Host/Host.swift), [approval](../Transport/approval.go), [menu bar](../Host/MenuBar.swift) and [interface](../Host/Interface.swift) are implemented. Wi-Fi is default, Thunderbolt is explicit. Three independent remote slots now supersede the two in the D references. One app receiver and multiple browser windows can share an IP. No native Windows or Linux build.

**Latest decisions.** Settings → Require My Approval persists and starts off. With approval on, compare matching numbers before Allow. Every receiver needs its own fresh code. Join notifications contain a fixed client label and real source IP. Minimize into the status icon while hosting, including with zero receivers, or while receiving. Click the icon for the current address, local-only usable code, display list and actions. A pending approval brings controls forward. One Stop Hosting confirmation applies to zero through three displays. [Run guide](../README.md) and [latest measurements](../VERIFICATION.md) cover details.

**Evidence.** Mixed native and browser synthetic playback passed on this Mac at about 60 fps each for three concurrent 1080p streams. Tests covered two approval modes, denial, cancellation, expiry, stale claims, a fourth join, targeted disconnect, slot reuse, menu state and restoration, notification eligibility, browser sizing, local-only DNS-SD and simulated bridge routes. The installed arm64 app opened with a 520 × 524 window and no listener. Every app file in the mounted DMG matches the installed build, including the signature. A temporary clean copy passed build, packaging, UI, menu, Go and synthetic native/browser checks.

### Historical design references

| Current design review | Light | Dark | Compare |
| --- | --- | --- | --- |
| C · Segmented role switch | [Light](../Design/Previews/Glass/Receiver-C.png) | [Dark](../Design/Previews/Glass/Receiver-C-Dark.png) | [Pair](../Design/Previews/Glass/Receiver-C-Pair.png) |
| D · Equal role choices | [Light](../Design/Previews/Glass/Receiver-D.png) | [Dark](../Design/Previews/Glass/Receiver-D-Dark.png) | [Pair](../Design/Previews/Glass/Receiver-D-Pair.png) |
| E · Dedicated host action | [Light](../Design/Previews/Glass/Receiver-E.png) | [Dark](../Design/Previews/Glass/Receiver-E-Dark.png) | [Pair](../Design/Previews/Glass/Receiver-E-Pair.png) |
| C · Host selected | [Light](../Design/Previews/Glass/Host-C.png) | [Dark](../Design/Previews/Glass/Host-C-Dark.png) | [Pair](../Design/Previews/Glass/Host-C-Pair.png) |
| D · Host selected | [Light](../Design/Previews/Glass/Host-D.png) | [Dark](../Design/Previews/Glass/Host-D-Dark.png) | [Pair](../Design/Previews/Glass/Host-D-Pair.png) |
| D · Waiting for receivers | [Light](../Design/Previews/Glass/Host-D-Waiting-Red.png) | [Dark](../Design/Previews/Glass/Host-D-Waiting-Red-Dark.png) | [Pair](../Design/Previews/Glass/Host-D-Waiting-Red-Pair.png) |
| D · One receiver connected | [Light](../Design/Previews/Glass/Host-D-Connected-Red.png) | [Dark](../Design/Previews/Glass/Host-D-Connected-Red-Dark.png) | [Pair](../Design/Previews/Glass/Host-D-Connected-Red-Pair.png) |
| D · Confirm while waiting | [Light](../Design/Previews/Glass/Host-D-Confirm-Waiting.png) | [Dark](../Design/Previews/Glass/Host-D-Confirm-Waiting-Dark.png) | [Pair](../Design/Previews/Glass/Host-D-Confirm-Waiting-Pair.png) |
| D · Confirm with one connected | [Light](../Design/Previews/Glass/Host-D-Confirm-Connected.png) | [Dark](../Design/Previews/Glass/Host-D-Confirm-Connected-Dark.png) | [Pair](../Design/Previews/Glass/Host-D-Confirm-Connected-Pair.png) |
| Approved passcode layout | [Light](../Design/Previews/Glass/Receiver-Passcode.png) | [Dark](../Design/Previews/Glass/Receiver-Passcode-Dark.png) | [Pair](../Design/Previews/Glass/Receiver-Passcode-Pair.png) |

These static images show fictional hosts, masked or empty credentials and simulated blur. The [original passcode layout](../Design/Previews/Receiver-Passcode.png) is approved. D is the chosen implementation direction. The [archive](../Design/Approved/README.md) preserves the original pair of slots and distinguishes the design baseline from individual renderings.

### Restore in a new chat

1. Open the saved project root. Start with this file and [project context](PROJECT_CONTEXT.md). Check [README](../README.md) for run instructions and [verification](../VERIFICATION.md) for evidence. No prior transcript is needed.
2. Inspect `git status --short --branch`, `git remote -v` and `git log -1`. Check the current branch and upstream before syncing. Preserve local changes.
3. Navigate to [host sources](../Host/), [Go transport](../Transport/), [embedded browser](../Transport/web/), [tests](../Tests/), [build script](../build.sh) and [design assets](../Design/Previews/). The standalone [mockup renderer](../Design/RenderPreviews.swift) is independent of the app. Its three commands at the top generate review copies under `.build/DesignReview` on macOS. The reviewed files stay untouched. The [Glass directory](../Design/Previews/Glass/) holds the current review set. Earlier flat studies and the approved originals remain in the [parent directory](../Design/Previews/).
4. Treat app installations, permissions, DMGs, toolchain caches and current sessions as local state. They are excluded from Git. Check the present state before any authorized live testing. Never read a real pairing code, capture the built-in screen, change network settings, reset privacy grants or interrupt a session.
5. For website work, preview [docs](../docs/) with a static server scoped to that directory. Check both receiver paths, deep links, images and the DMG link. Keep screenshots for review and test harnesses outside `docs/`. After an authorized push, check `gh api repos/arkaprovaz/OpenAirDisplay/pages`, the [Pages runs](https://github.com/arkaprovaz/OpenAirDisplay/actions) and the live project URL.

### Next actions

- **Release maintenance** — Keep the verified build intact. On the next release, compare the download to its [release digest](RELEASE_NOTES.md) using `shasum -a 256 OpenAirDisplay.dmg`. Update the site and README to match the actual version, illustrated steps and verified limits. See the [packaging checks](../README.md#package-a-disk-image).
- **Next live check** — The owner needs to allow Local Network for the new Mac app on each laptop and Screen & System Audio Recording for the new host only. Reopen if asked. Try the M1 via the DMG and Windows via a freshly loaded browser page. Use non-sensitive windows. Verify three extended screens, including a second window on one receiver if needed. Check Disconnect from both the host window and menu with a spare receiver. Confirm Return keeps it connected and Yes disconnects only that display. Verify Stop, cancellation, Finder restore, local and remote status-menu visibility, desktop cleanup and notifications. Do not read or log real codes.
- **Hardware checks** — No Thunderbolt cable was available. Verify physical macOS and compatible Windows networking, link-local and private IPv4, discovery, unplug behavior and switching. Compare Wi-Fi vs cable and native vs browser at the same resolution using a camera for end-to-end timing. The 40–50 ms estimate was the user's earlier 0.2 Wi-Fi impression.
- **Distribution review** — Check icon, screenshot and dependency rights before wider distribution. Evaluate stable signing and notarization, private API compatibility and HTTP signaling before expanding beyond trusted testing. No native Windows or Linux build is ready.

### Repository check at this handoff

The initial source review covered 127 files, including 63 intentional PNGs and all 15 frozen design snapshots. The source, [ignore rules](../.gitignore), [build script](../build.sh), tests, [renderer](../Design/RenderPreviews.swift), documentation and named design PNGs belong in Git. Keep apps, transfer packages, dependency caches and diagnostics out of the source tree.

## Milestone log

| Date | Milestone | Outcome |
| --- | --- | --- |
| 2026-12-20 | Website and link previews | Added the automatic pairing and transfer demo, current receiver artwork, equal-size buttons, browser guidance, MIT link and app icon metadata for shared links. |
| 2026-12-20 | MIT license and README | The [license](../LICENSE) and browser compatibility notes landed on `main` at `fb7481f`. The build 7 release stayed unchanged. |
| 2026-12-20 | Installation illustration | Bounded the drag arrow between the app and Applications folder in WebKit at `8d9785b`. |
| 2026-12-20 | GitHub Pages launch | Deployed the [website](https://arkaprovaz.github.io/OpenAirDisplay/) from `main` → `/docs`. Verified public assets, live desktop and mobile layouts, the six-step guide, release download and separation of handoff files. |
| 2026-12-20 | Illustrated README | The separate README update at `248891c` added build 7 images and linked the project website. |
| 2026-12-20 | Initial GitHub release | `v0.4-build7` identifies the source for the approved Apple silicon DMG. The package passed read-only verification of its signature, architecture, version, guide and checksum. |
| 2026-12-20 | Approved build 7 and DMG handoff | Retired superseded builds and ZIP, preserved the installed binary and isolated Pages from handoff files. Built and tested a clean source copy. Verified the [disk image](../Scripts/package_dmg.py), signature, copy and release hash. GitHub and website work follow in separate chats. |
| 2026-12-20 | 0.4 build 7 | Updated host labels and empty state. Added one No-default confirmation for each individual disconnect. Tested concurrent synthetic video and slot reuse, retained build 6, installed build 7 and matched the extracted archive to the app. |
| 2026-12-20 | 0.4 build 6 | Fixed recursive minimize and made the waiting host available from the status menu. New [window regression](../Tests/Windows.swift) and updated signed app and transfer ZIP. Build 5 is retired. |
| 2026-12-20 | 0.4 build 5 | Renamed the product and transfer to OpenAirDisplay, preserving the bundle identifier, settings, slot names and legacy versions. Kept a local build 4 recovery ZIP. Settings aligns the switch at the trailing inset. Permission controls use matched capsules. Added the app path and Finder actions. Checked final installation, signature and archive. |
| 2026-12-20 | 0.4 installation and transfer | Installed the separate dual-role app and verified its receiver home launch and transfer archive. Physical peer, fresh recording permission, live triple capture and cable remain open. |
| 2026-12-20 | Optional host review | Superseded mandatory approval with a persisted opt-in setting, off by default. Added per-join notifications and a live pairing menu on local screens. |
| 2026-12-20 | Third slot and menu | Shared three-display bound, same-IP isolation, menu bar minimize and restoration. Historical two-slot mockups remain intact. |
| 2026-12-20 | Mac implementation | The first dual-role build compiled. Isolated native and browser playback passed with synthetic patterns. Local-only Bonjour announced and removed a fixture. UI and packaging verification underway. |
| 2026-12-20 | Mac build authorized | D chosen. Frozen references archived. New side-by-side app and transfer packaging authorized. |
| 2026-12-20 | D stop review | D now preferred. Revised waiting and active screens use red Stop Hosting text. One confirmation sheet covers each state with Cancel as the safe default. Original previews preserved. Approval to implement remains pending. |
| 2026-12-20 | Repository handoff | Added portable documentation, ignored local artifacts and restricted intended screenshots to named review assets. Replaced local-network examples in a test fixture. No product build or live tests during design review. |
| 2026-12-20 | Design review | Centered B preferred. Its host button was too subtle. C, D and E show both roles above the form. The new previews include light and dark variants, an original abstract desktop, frosted controls and the D setup, waiting and connected states. D and E were the initial favorites before the later preference for D. |
| 2026-12-20 | 0.3 Preview | Separate ad hoc identity retained 0.2. Mac interface detection, simulated bridge media, rollback, authentication and local two-browser synthetic checks passed. Physical cable, cross-device UDP, two live remote sessions and wired latency remain open. |
| 2026-12-20 | 0.2 | Automatic sizing and browser counters. Recording permission required re-adding the updated signed copy. A remote M1 Air user trial showed better clarity and roughly 40–50 ms perceived delay. |
| 2026-12-20 | 0.1 | Fixed 1080p proof of concept. Two independent virtual displays, pairing, local synthetic streaming, cleanup and host-side evidence of live video from one session. |

At each milestone, replace the resume section, prepend a dated row and update [project context](PROJECT_CONTEXT.md) for durable decisions. Label physical, synthetic, simulated and user-reported results separately. Keep personal names, real addresses, credentials and private screens out of this log.
