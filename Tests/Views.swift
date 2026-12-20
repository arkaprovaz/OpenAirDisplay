import AppKit
import SwiftUI

@main struct ViewChecks {
  @MainActor static func main() throws {
    _ = NSApplication.shared
    NSApp.finishLaunching()
    let suite = "synthetic." + UUID().uuidString
    let defaults = UserDefaults(suiteName: suite)!
    defer { defaults.removePersistentDomain(forName: suite) }
    var prompts = 0
    precondition(
      RecordingAccess.authorize(
        preflight: { true },
        request: {
          prompts += 1
          return false
        }) && prompts == 0)
    precondition(
      RecordingAccess.authorize(
        preflight: { false },
        request: {
          prompts += 1
          return true
        }) && prompts == 1)
    precondition(
      !RecordingAccess.authorize(
        preflight: { false },
        request: {
          prompts += 1
          return false
        }) && prompts == 2)
    print("PASS permission control flow with simulated preflight, acceptance and denial")
    let host = Host(defaults: defaults)
    precondition(!host.approval)
    host.setApproval(true)
    precondition(Host(defaults: defaults).approval)
    host.setApproval(false)
    precondition(!Host(defaults: defaults).approval)
    let client = Client()
    host.checkLinks()
    print(
      "Local Wi-Fi", host.connections.wifi.rawValue, "Thunderbolt",
      host.connections.thunderbolt.rawValue)
    precondition(!client.hosting && client.page == .start && host.status == nil && !host.requested)
    client.choose(host: true)
    precondition(client.hosting && host.status == nil && !host.requested)
    host.connections = Connections(wifi: .ready, thunderbolt: .ready)
    host.switchLink(to: true)
    precondition(host.wired && host.available)
    host.connections.thunderbolt = .unplugged
    precondition(!host.available)
    host.switchLink(to: false)
    client.choose(host: false)
    client.address = "https://example.invalid"
    client.proceed()
    precondition(client.page == .start && client.issue != nil)
    client.issue = nil
    client.address = ""
    client.page = .code
    client.digits = "1"
    client.submit()
    precondition(!client.busy && client.issue != nil)
    client.leave()
    precondition(client.page == .start && client.digits.isEmpty)
    let empty = Receiver(ID: 0, IP: "", Connected: false, Sent: 0, Width: 0, Height: 0, Scale: 0)
    let one = Receiver(
      ID: 1, IP: "192.168.72.51", Kind: "Chrome on Windows", Connected: true, Sent: 60, Width: 2560,
      Height: 1600, Scale: 2)
    let two = Receiver(
      ID: 2, IP: "192.168.72.52", Kind: "Mac app", Connected: true, Sent: 60, Width: 1920,
      Height: 1080, Scale: 1)
    let three = Receiver(
      ID: 3, IP: "192.168.72.53", Kind: "Safari on Mac", Connected: true, Sent: 60, Width: 1920,
      Height: 1200, Scale: 1)
    var arrivals = JoinTracker()
    var connecting = Receiver(
      ID: 4, IP: "192.168.72.51", Kind: "Mac app", Connected: false, Sent: 0, Width: 1920,
      Height: 1080, Scale: 1)
    precondition(arrivals.arrivals([empty, connecting, empty]).isEmpty)
    let first = arrivals.arrivals([one, two, three])
    precondition(first.count == 3 && first[0].1 == "Chrome on Windows · 192.168.72.51")
    precondition(arrivals.arrivals([one, two, three]).isEmpty)
    precondition(arrivals.arrivals([empty, two, three]).isEmpty)
    connecting = Receiver(
      ID: 4, IP: "192.168.72.51", Kind: "Mac app", Connected: true, Sent: 0, Width: 1920,
      Height: 1080, Scale: 1)
    precondition(arrivals.arrivals([connecting, two, three]).count == 1)
    print("PASS approval default, preference persistence and once-per-connection eligibility")
    let fake: (Int) -> HostStatus = { count in
      HostStatus(
        Wired: false, Lost: false, URL: "http://192.168.1.10:8787", Code: "••••••••", Wait: 0,
        Slots: [count > 0 ? one : empty, count > 1 ? two : empty, count > 2 ? three : empty])
    }
    for count in 0...Int(OAMaxReceivers) {
      host.status = fake(count)
      host.requestStop()
      host.requestStop()
      precondition(host.confirmStop && host.status != nil)
      precondition(
        host.stopExplanation.contains(["expire", "Open Air 1", "2 displays", "3 displays"][count]))
      host.decideStop(false)
      precondition(!host.confirmStop && host.status?.Slots.filter({ $0.ID != 0 }).count == count)
      host.decideStop(true)
      precondition(host.status != nil)
      host.requestStop()
      host.decideStop(true)
      precondition(host.status == nil && !host.confirmStop)
    }
    host.status = HostStatus(
      Wired: false, Lost: false, URL: "http://192.168.1.10:8787", Code: "••••••••", Wait: 0,
      Slots: [empty, empty, three])
    precondition(host.stopExplanation.contains("Open Air 3"))
    host.status = nil
    print(
      "PASS role selection, invalid IP, incomplete code, Back, stop and cancel for 0/1/2/3 receivers and sparse slot 3"
    )
    let controls = ControlWindow(
      contentRect: NSRect(x: 0, y: 0, width: 340, height: 260),
      styleMask: [.miniaturizable, .titled], backing: .buffered, defer: false)
    let tray = MenuBar(window: controls)
    precondition(!tray.tuck())
    precondition(MenuBar.safeOutput(vendor: 123, active: true, mirrored: false))
    precondition(!MenuBar.safeOutput(vendor: 0x4f41, active: true, mirrored: false))
    precondition(!MenuBar.safeOutput(vendor: 123, active: true, mirrored: true))
    var detail = MenuBar.Pairing(
      address: "http://192.168.1.10:8787", code: "•••• ••••", wait: 0, full: false, pending: false,
      approval: true)
    precondition(
      detail.caption(local: true).contains("••••") && !detail.caption(local: false).contains("••••")
    )
    for flag in 1...3 {
      let other = MenuBar.Pairing(
        address: detail.address, code: detail.code, wait: flag == 1 ? 30 : 0, full: flag == 2,
        pending: flag == 3, approval: false)
      precondition(!other.usable && !other.caption(local: true).contains("••••"))
    }
    let threeRows = (1...Int(OAMaxReceivers)).map {
      MenuBar.Slot(number: $0, id: UInt64($0), connected: true)
    }
    for n in 0...Int(OAMaxReceivers) {
      tray.update(.host("Wi-Fi", Array(threeRows.prefix(n))))
      tray.menuNeedsUpdate(tray.menu)
      precondition(tray.mode.usesStatusItem && tray.hasStatusItem)
      precondition(
        tray.menu.item(withTitle: "Add Display…")?.isEnabled == (n < Int(OAMaxReceivers)))
      precondition(tray.menu.items.filter { $0.title.hasPrefix("Disconnect Open Air") }.count == n)
    }
    tray.update(.host("Thunderbolt", [threeRows[2]]))
    tray.menuNeedsUpdate(tray.menu)
    precondition(tray.menu.item(withTitle: "Show OpenAirDisplay") != nil)
    precondition(tray.menu.item(withTitle: "Disconnect Open Air 3 display") != nil)
    var action: MenuBar.Action?
    tray.performAction = { action = $0 }
    tray.pairing = { detail }
    tray.menuNeedsUpdate(tray.menu)
    tray.menuWillOpen(tray.menu)
    precondition(tray.menu.item(withTitle: detail.address) != nil)
    precondition(tray.menu.item(withTitle: "Require My Approval")?.state == .on)
    detail = MenuBar.Pairing(
      address: detail.address, code: "", wait: 17, full: false, pending: false, approval: false)
    tray.update(tray.mode)
    precondition(tray.menu.item(withTitle: "Pairing paused · 17s") != nil)
    tray.menuDidClose(tray.menu)
    precondition(tray.menu.item(withTitle: "Passcode") != nil)
    print("PASS compact menu address, local-only display guard, rotation states and clearing")
    let which = tray.menu.indexOfItem(withTitle: "Disconnect Open Air 3 display")
    tray.menu.performActionForItem(at: which)
    precondition(action == .drop(3))
    action = nil
    tray.update(.host("Thunderbolt", [.init(number: 3, id: 7, connected: true)]))
    tray.menu.performActionForItem(at: which)
    precondition(action == nil)
    tray.update(.idle)
    print("PASS host menu capacity, sparse disconnect, stale ID guard")
    // Exercise the actual prompt and AppKit key equivalents without posting
    // global keyboard events or opening a listener in the UI test process.
    let settle = { RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.32)) }
    func key(
      _ panel: DisconnectPrompt, escape: Bool = false, keypad: Bool = false, repeated: Bool = false,
      opening: Bool = false, dispatchToWindow: Bool = false
    ) {
      let chars = escape ? "\u{1b}" : keypad ? "\u{3}" : "\r"
      let ev = NSEvent.keyEvent(
        with: .keyDown, location: .zero, modifierFlags: [],
        timestamp: opening ? 0 : ProcessInfo.processInfo.systemUptime + 0.05,
        windowNumber: panel.windowNumber, context: nil, characters: chars,
        charactersIgnoringModifiers: chars,
        isARepeat: repeated, keyCode: escape ? 53 : keypad ? 76 : 36)!
      if dispatchToWindow {
        panel.sendEvent(ev)
      } else {
        precondition(panel.performKeyEquivalent(with: ev))
      }
      settle()
    }
    precondition(empty.state == "Slot available")
    for n in 1...3 { precondition(hostDisplayLabel(n) == "Open Air \(n) display") }
    var removed = [UInt64]()
    host.observedDrop = { removed.append($0) }
    host.controlWindow = controls
    controls.alphaValue = 0
    controls.orderFront(nil)
    host.status = fake(3)
    host.requestDisconnect(2)
    settle()
    guard let initial = host.disconnectPrompt else { exit(31) }
    precondition(initial.number == 2 && initial.session == 2 && controls.attachedSheet === initial)
    precondition(
      initial.title == "Do you want to disconnect?" && initial.yes.title == "Yes"
        && initial.no.title == "No")
    precondition(
      initial.defaultButtonCell === initial.no.cell && initial.no.bezelColor != nil
        && initial.yes.keyEquivalent.isEmpty)
    host.requestDisconnect(2)
    precondition(host.disconnectPrompt === initial && !host.confirmStop && removed.isEmpty)
    key(initial, opening: true)
    key(initial, repeated: true)
    precondition(host.disconnectPrompt === initial && removed.isEmpty)
    initial.no.performClick(nil)
    settle()
    precondition(removed.isEmpty && host.disconnectPrompt == nil && controls.attachedSheet == nil)
    host.requestDisconnect(2)
    settle()
    key(host.disconnectPrompt!, escape: true)
    precondition(removed.isEmpty && host.disconnectPrompt == nil)
    host.requestDisconnect(2)
    settle()
    let old = host.disconnectPrompt!
    host.status = HostStatus(
      Wired: false, Lost: false, URL: "", Code: "", Wait: 0, Slots: [one, connecting, three])
    old.resolve(true)
    settle()
    precondition(removed.isEmpty && host.disconnectPrompt == nil)
    host.requestDisconnect(2)
    precondition(host.disconnectPrompt == nil)
    host.status = fake(3)
    host.requestDisconnect(2)
    settle()
    key(host.disconnectPrompt!, dispatchToWindow: true)
    precondition(removed.isEmpty && host.disconnectPrompt == nil)
    host.requestDisconnect(2)
    settle()
    key(host.disconnectPrompt!)
    precondition(removed.isEmpty && host.disconnectPrompt == nil)
    host.requestDisconnect(2)
    settle()
    key(host.disconnectPrompt!, keypad: true)
    precondition(removed.isEmpty && host.disconnectPrompt == nil)
    host.requestDisconnect(2)
    settle()
    host.disconnectPrompt!.yes.performClick(nil)
    settle()
    precondition(removed == [2] && host.disconnectPrompt == nil && !host.confirmStop)
    print(
      "PASS sheet opens once, default No, Return, keypad, repeat, Escape, explicit Yes, slot reuse"
    )
    tray.update(.host("Wi-Fi", threeRows))
    tray.performAction = { action in if case .drop(let id) = action { host.requestDisconnect(id) } }
    guard tray.tuck() else { exit(32) }
    func disconnectFromMenu() {
      tray.menuNeedsUpdate(tray.menu)
      let row = tray.menu.indexOfItem(withTitle: "Disconnect Open Air 3 display")
      tray.menu.performActionForItem(at: row)
      settle()
    }
    disconnectFromMenu()
    guard let panel = host.disconnectPrompt else { exit(33) }
    precondition(panel.sheetParent == nil && panel.isVisible && !controls.isVisible && tray.tucked)
    precondition(panel.number == 3 && removed == [2])
    panel.performClose(nil)
    settle()
    precondition(host.disconnectPrompt == nil && removed == [2])
    disconnectFromMenu()
    key(host.disconnectPrompt!, dispatchToWindow: true)
    precondition(host.disconnectPrompt == nil && removed == [2] && tray.tucked)
    disconnectFromMenu()
    for k in [36, 76, 53] {
      let sheet = host.disconnectPrompt!
      precondition(sheet.defaultButtonCell === sheet.no.cell && sheet.yes.keyEquivalent.isEmpty)
      key(sheet, escape: k == 53, keypad: k == 76)
      precondition(host.disconnectPrompt == nil && removed == [2] && tray.tucked)
      disconnectFromMenu()
    }
    let pending = host.disconnectPrompt!
    pending.yes.performClick(nil)
    pending.resolve(true)
    settle()
    precondition(removed == [2, 3] && host.disconnectPrompt == nil && tray.tucked)
    disconnectFromMenu()
    host.requestStop()
    precondition(host.disconnectPrompt == nil && host.confirmStop)
    host.decideStop(false)
    precondition(removed == [2, 3] && host.status != nil)
    tray.update(.idle)
    host.status = nil
    host.observedDrop = nil
    controls.orderOut(nil)
    host.controlWindow = nil
    print(
      "PASS tucked menu, default No, Return, keypad, Escape, standalone dismissal, exactly one targeted removal, separate Stop Hosting"
    )
    for dark in [false, true] {
      let scheme: ColorScheme = dark ? .dark : .light
      NSApp.appearance = NSAppearance(named: dark ? .darkAqua : .aqua)
      let prompt = DisconnectPrompt(session: 2, number: 2) { _ in }
      prompt.appearance = NSApp.appearance
      prompt.alphaValue = 0
      prompt.makeKeyAndOrderFront(nil)
      settle()
      let root = prompt.contentView!
      root.wantsLayer = true
      prompt.effectiveAppearance.performAsCurrentDrawingAppearance {
        root.layer?.backgroundColor = NSColor.windowBackgroundColor.cgColor
      }
      root.layoutSubtreeIfNeeded()
      let rep = root.bitmapImageRepForCachingDisplay(in: root.bounds)!
      root.cacheDisplay(in: root.bounds, to: rep)
      try rep.representation(using: .png, properties: [:])!.write(
        to: URL(filePath: ".build/disconnect-\(dark ? "dark":"light").png"))
      prompt.resolve(false)
      for step in 0...14 {
        client.hosting = step >= 3
        client.page = step == 2 ? .code : .start
        client.nearby =
          step == 0
          ? []
          : [
            NearbyHost(name: "Maya’s MacBook Air", ip: "192.168.1.24", connection: "Wi-Fi"),
            NearbyHost(name: "Theo’s Mac Studio", ip: "169.254.38.12", connection: "Thunderbolt"),
          ]
        client.label = "Maya’s MacBook Air"
        host.connections = Connections(
          wifi: .ready, thunderbolt: step == 6 || step == 9 ? .ready : .unplugged)
        host.status =
          step < 5
          ? nil
          : fake(step == 5 || step == 8 ? 0 : step == 7 || step == 11 ? 3 : step == 10 ? 2 : 1)
        host.requested = step == 4
        host.problem =
          step == 4
          ? RecordingAccess.guidance
          : nil
        if step == 12 {
          host.status?.Pending = ApprovalPrompt(
            ID: 10, IP: "192.168.72.45", Kind: "Chrome on Windows", Match: "••••", Seconds: 41,
            Decided: false)
        }
        client.match = step == 13 ? "••••" : nil
        if step == 13 {
          host.status = nil
          client.page = .code
          client.hosting = false
        }
        let sheet = step == 14 || step == 8 || step == 9 || step == 11
        let content =
          step == 14
          ? AnyView(SettingsPane(host: host))
          : sheet ? AnyView(StopSheet(host: host)) : AnyView(HostView(host: host, client: client))
        let surface = NSHostingView(
          rootView: content.environment(\.colorScheme, scheme).background(
            Color(nsColor: .windowBackgroundColor)))
        let bounds = NSRect(
          origin: .zero, size: sheet ? surface.fittingSize : NSSize(width: 520, height: 524))
        let window = NSWindow(
          contentRect: bounds, styleMask: [.borderless], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = surface
        window.appearance = NSApp.appearance
        surface.frame = bounds
        surface.layoutSubtreeIfNeeded()
        window.displayIfNeeded()
        RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.08))
        guard let bitmap = surface.bitmapImageRepForCachingDisplay(in: surface.bounds) else {
          fatalError()
        }
        surface.cacheDisplay(in: surface.bounds, to: bitmap)
        precondition(sheet || (surface.bounds.width == 520 && surface.bounds.height == 524))
        guard let data = bitmap.representation(using: .png, properties: [:]) else { fatalError() }
        window.close()
        try data.write(to: URL(filePath: ".build/dual-\(dark ? "dark":"light")-\(step).png"))
      }
    }
  }
}
