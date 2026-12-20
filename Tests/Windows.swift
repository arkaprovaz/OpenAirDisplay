import AppKit

// AppKit and the private, ephemeral self-only test host. No real displays,
// screen access, Bonjour, or credentials from another process.
@main struct WindowChecks {
  private struct Status: Decodable, Equatable {
    struct Row: Decodable, Equatable { let ID: UInt64 }
    let URL, Code: String
    let Slots: [Row]
    let Lost: Bool
  }
  private static func snapshot() -> Status {
    guard let raw = OAStatus() else { exit(21) }
    defer { free(raw) }
    guard
      let state = try? JSONDecoder().decode(
        Status.self, from: Data(bytes: raw, count: strlen(raw))),
      state.Slots.count == Int(OAMaxReceivers), state.Slots.allSatisfy({ $0.ID == 0 }),
      !state.Lost, state.Code.count == 8
    else { exit(22) }
    return state
  }

  @MainActor static func main() {
    let app = NSApplication.shared
    _ = app.setActivationPolicy(.regular)
    app.finishLaunching()
    let window = ControlWindow(
      contentRect: NSRect(x: 0, y: 0, width: 520, height: 524),
      styleMask: [.closable, .miniaturizable, .titled, .fullSizeContentView],
      backing: .buffered, defer: false)
    window.titleVisibility = .hidden
    window.titlebarAppearsTransparent = true
    window.isReleasedWhenClosed = false
    window.alphaValue = 0
    window.orderFront(nil)
    let tray = MenuBar(window: window)
    guard let yellow = window.standardWindowButton(.miniaturizeButton) else { exit(1) }
    // Catch the old recursive action before AppKit can exhaust the stack.
    guard yellow.action != #selector(NSWindow.performMiniaturize(_:)) else { exit(2) }
    let settle = { RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.35)) }
    func cycle(_ command: Bool, _ useMenu: Bool) {
      guard tray.hasStatusItem == useMenu else { exit(3) }
      if command { window.performMiniaturize(nil) } else { yellow.performClick(nil) }
      settle()
      guard tray.tucked == useMenu, window.isMiniaturized != useMenu,
        app.activationPolicy() == (useMenu ? .accessory : .regular)
      else { exit(4) }
      if useMenu {
        guard tray.hasStatusItem && !window.isVisible else { exit(5) }
        tray.menuNeedsUpdate(tray.menu)
        tray.menuWillOpen(tray.menu)
        guard tray.tucked else { exit(6) }
        if tray.pairing != nil {
          guard tray.menu.item(withTitle: snapshot().URL) != nil,
            tray.menu.item(withTitle: "Add Display…")?.isEnabled == true,
            tray.menu.items.first?.title.contains("0 of 3") == true
          else { exit(7) }
        }
        tray.menuDidClose(tray.menu)
        let index = tray.menu.indexOfItem(withTitle: "Show OpenAirDisplay")
        guard index >= 0 else { exit(8) }
        tray.menu.performActionForItem(at: index)
      } else {
        // The recovery path used by applicationShouldHandleReopen.
        tray.show(activate: false)
      }
      settle()
      guard
        !tray.tucked && !window.isMiniaturized && window.isVisible
          && app.activationPolicy() == .regular
      else { exit(9) }
    }
    cycle(false, false)
    cycle(true, false)
    guard OATestStart() == 1 else { exit(20) }
    let initial = snapshot()
    tray.pairing = {
      let s = snapshot()
      return .init(
        address: s.URL, code: s.Code, wait: 0, full: false, pending: false, approval: false)
    }
    tray.update(.host("Wi-Fi", []))
    for _ in 0..<3 {
      cycle(false, true)
      cycle(true, true)
      guard initial == snapshot() else { exit(23) }
    }
    OARotate()
    let changed = snapshot()
    guard changed.Code != initial.Code && changed.URL == initial.URL else { exit(24) }
    print(
      "PASS waiting host remained available through six minimize / menu restore cycles and code rotation"
    )
    tray.pairing = nil
    for state: MenuBar.Mode in [
      .host("Wi-Fi", [.init(number: 1, id: 1, connected: false)]),
      .host("Wi-Fi", [.init(number: 1, id: 1, connected: true)]), .receiving(3),
    ] {
      tray.update(state)
      cycle(false, true)
      cycle(true, true)
    }
    OAStop()
    tray.update(.idle)
    guard !tray.hasStatusItem else { exit(25) }
    cycle(false, false)
    cycle(true, false)
    window.close()
    print(
      "PASS 16 yellow-button and keyboard-target cycles including idle, host, receiving, stop and restore"
    )
  }
}
