# Mac design archive

[Project](../../README.md) · [Design decisions](../../Documentation/PROJECT_CONTEXT.md) · [Current checkpoint](../../Documentation/CHECKPOINTS.md)

**Historical baseline.** The current app name is **OpenAirDisplay**. The earlier spaced name remains in the original images. The two-row host designs predate the three remote displays, menu bar controls, approval preference and notifications in 0.4. These frozen images remain unchanged. They illustrate design intent, not the current runtime.

## 2026-12-20 · Original passcode layout

The user explicitly approved this eight-digit arrangement, with Back, Connect and two groups of four empty positions. [Original light PNG](2026-12-20/Passcode-Original.png) · [Original review location](../Previews/Receiver-Passcode.png)

![Original approved passcode layout](2026-12-20/Passcode-Original.png)

## Option D · Selected implementation direction

The user chose the two equal role buttons and authorized the Mac build. The images below freeze that direction. Individual glass finishes, text, waiting states and confirmation sheets are implementation references, without a separate signoff on each rendering. The user requested a red stop action and one confirmation every time, including with zero receivers.

![Option D with both roles and receiver selected](../Previews/Glass/Receiver-D-Pair.png)

| Screen | Individual light PNG | Individual dark PNG | Review comparison |
| --- | --- | --- | --- |
| Use as Display selected, direct IP entry and fictional nearby hosts. | [Light](2026-12-20/Receiver-D.png) | [Dark](2026-12-20/Receiver-D-Dark.png) | [Both](../Previews/Glass/Receiver-D-Pair.png) |
| Approved eight-digit arrangement in proposed frosted finishes. | [Light](2026-12-20/Receiver-Passcode.png) | [Dark](2026-12-20/Receiver-Passcode-Dark.png) | [Both](../Previews/Glass/Receiver-Passcode-Pair.png) |
| Host selected. Wi-Fi is ready. Hosting has not started. | [Light](2026-12-20/Host-D.png) | [Dark](2026-12-20/Host-D-Dark.png) | [Both](../Previews/Glass/Host-D-Pair.png) |
| No receivers. The red stop control still asks for confirmation. | [Light](2026-12-20/Host-D-Waiting-Red.png) | [Dark](2026-12-20/Host-D-Waiting-Red-Dark.png) | [Both](../Previews/Glass/Host-D-Waiting-Red-Pair.png) |
| The current code expires if stopping is confirmed. | [Light](2026-12-20/Host-D-Confirm-Waiting.png) | [Dark](2026-12-20/Host-D-Confirm-Waiting-Dark.png) | [Both](../Previews/Glass/Host-D-Confirm-Waiting-Pair.png) |
| One simulated display, second slot available, optional Thunderbolt switch. | [Light](2026-12-20/Host-D-Connected-Red.png) | [Dark](2026-12-20/Host-D-Connected-Red-Dark.png) | [Both](../Previews/Glass/Host-D-Connected-Red-Pair.png) |
| One display would disconnect. Cancel is the safe default. | [Light](2026-12-20/Host-D-Confirm-Connected.png) | [Dark](2026-12-20/Host-D-Confirm-Connected-Dark.png) | [Both](../Previews/Glass/Host-D-Confirm-Connected-Pair.png) |

![Stop confirmation with a connected receiver](../Previews/Glass/Host-D-Confirm-Connected-Pair.png)

### Reuse and provenance

- These are static Mac mockups, with fictional local devices, empty or masked codes and original abstract backgrounds. They show design intent. Capture verified product screenshots separately if needed.
- For a future site, choose the individual appearance files above. They are 1312 × 1256 PNGs with the illustrated backdrop. The 1136 × 1144 original uses transparent outer margins. The smaller side-by-side comparisons are for design review. The captions can inform accessible alt text. Verify rights for platform assets and label any concept imagery before publication.
- [Explorations](../Previews/) include the earlier A, B, C, E and neutral stop treatments. They remain separate from the selected direction. The [offline renderer](../RenderPreviews.swift) writes to the ignored build folder. It never writes to this archive.
- [Checksums](2026-12-20/SHA256SUMS) identify the exact snapshots. Run `shasum -a 256 -c SHA256SUMS` inside the dated folder. Retained original links and dated snapshots share identical Git blob content. No pair sheets were copied.

### Adding an approval

Add a new dated folder or a new revision suffix for the same date. Never replace an existing snapshot. Copy only the chosen individual PNGs after checking metadata and removing any identifying content. Add exact image paths to the repository ignore exceptions. Record the scope of approval, captions, checksums and links here. Refresh the handoff documents. Keep alternative drafts under [Previews](../Previews/).
