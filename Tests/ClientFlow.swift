import AppKit

// Compiled only with the self-only transport and offscreen playback.
@main struct ClientFlow {
  @MainActor static func main() {
    let app = NSApplication.shared
    _ = app.setActivationPolicy(.regular)
    app.finishLaunching()
    let controls = ControlWindow(
      contentRect: NSRect(x: 0, y: 0, width: 160, height: 100),
      styleMask: [.miniaturizable, .titled], backing: .buffered, defer: false)
    controls.alphaValue = 0
    controls.orderFront(nil)
    let tray = MenuBar(window: controls)
    guard let line = readLine(),
      let params = try? JSONDecoder().decode([String: String].self, from: Data(line.utf8)),
      let address = params["url"], let sample = params["code"]
    else { exit(1) }
    let client = Client()
    client.address = address
    client.proceed()
    guard client.page == .code && !client.busy && client.digits.isEmpty else { exit(2) }
    client.leave()
    guard client.page == .start else { exit(3) }
    client.proceed(NearbyHost(name: "Synthetic Host", ip: address, connection: "Wi-Fi"))
    guard client.page == .code && client.label == "Synthetic Host" else { exit(4) }
    client.digits = Client.cleanDigits(" " + sample.prefix(4) + " " + sample.suffix(4) + "\n")
    guard client.digits == sample else { exit(5) }
    client.submit()
    guard client.digits.isEmpty && client.busy else { exit(6) }
    let end = Date(timeIntervalSinceNow: 18)
    var sawApproval = false
    while Date() < end {
      RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.05))
      client.tick()
      if client.match?.count == 4 { sawApproval = true }
      if client.issue != nil { exit(7) }
      if client.page == .watching && client.videoReady && client.stats.contains("fps") {
        print(
          "PASS Swift manual address, Back, discovered row, pasted code, viewer and metrics",
          client.stats)
        precondition(sawApproval == (params["mode"] == "manual") && client.match == nil)
        tray.update(.receiving(client.slot))
        tray.menuNeedsUpdate(tray.menu)
        precondition(tray.menu.item(withTitle: "Leave Display") != nil)
        precondition(tray.menu.item(withTitle: "Show Display") != nil)
        guard let button = controls.standardWindowButton(.miniaturizeButton) else { exit(10) }
        let first = client.testFrames
        button.performClick(nil)
        guard
          tray.tucked && !controls.isMiniaturized && !controls.isVisible
            && app.activationPolicy() == .accessory
        else { exit(11) }
        for _ in 0..<20 {
          RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.06))
          client.tick()
        }
        precondition(client.page == .watching && client.testFrames > first + 5 && client.videoReady)
        tray.show(activate: false)
        guard controls.isVisible && !tray.tucked && app.activationPolicy() == .regular else {
          exit(12)
        }
        controls.performMiniaturize(nil)
        precondition(tray.tucked)
        print(
          "PASS yellow button, accessory mode, native video advancing, restore and keyboard minimize target"
        )
        client.leave()
        tray.update(.idle)
        precondition(!tray.tucked && controls.isVisible && app.activationPolicy() == .regular)
        print("PASS last session automatically restores controls")
        guard client.page == .start && client.digits.isEmpty else { exit(8) }
        RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.6))
        exit(0)
      }
    }
    exit(9)
  }
}
