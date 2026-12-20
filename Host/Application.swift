import AppKit
import SwiftUI
import UserNotifications

@main @MainActor
final class OpenAirDisplay: NSObject, NSApplicationDelegate, NSWindowDelegate,
  UNUserNotificationCenterDelegate
{
  private let host = Host()
  private let client = Client()
  private var controls: ControlWindow!
  private var tray: MenuBar!
  private var timer: Timer?

  static func main() {
    let app = NSApplication.shared
    let delegate = OpenAirDisplay()
    app.delegate = delegate
    _ = app.setActivationPolicy(.regular)
    withExtendedLifetime(delegate) { app.run() }
  }

  func applicationDidFinishLaunching(_ notification: Notification) {
    UNUserNotificationCenter.current().delegate = self
    installCommands()
    let window = ControlWindow(
      contentRect: NSRect(x: 0, y: 0, width: 520, height: 524),
      styleMask: [.closable, .miniaturizable, .titled, .fullSizeContentView], backing: .buffered,
      defer: false)
    window.title = "OpenAirDisplay"
    window.titleVisibility = .hidden
    window.titlebarAppearsTransparent = true
    window.isOpaque = false
    window.isReleasedWhenClosed = false
    window.backgroundColor = .clear
    window.isMovableByWindowBackground = true
    window.tabbingMode = .disallowed
    window.delegate = self
    controls = window
    client.mainWindow = window
    host.controlWindow = window
    let content = NSHostingView(rootView: HostView(host: host, client: client))
    content.safeAreaRegions = []
    window.contentView = content
    window.center()
    tray = MenuBar(window: window)
    host.promptArrived = { [weak self] in
      NSApp.unhide(nil)
      self?.tray.show()
    }
    tray.pairing = { [weak self] in
      guard let self, let s = self.host.status else { return nil }
      return MenuBar.Pairing(
        address: s.URL, code: s.formatted, wait: s.Wait, full: s.full, pending: s.Pending != nil,
        approval: self.host.approval)
    }
    tray.performAction = { [weak self] action in
      guard let self else { return }
      switch action {
      case .show, .add: break
      case .drop(let id): self.host.requestDisconnect(id)
      case .stop: self.host.requestStop()
      case .video: self.client.focusVideo()
      case .leave: self.client.leave()
      case .settings: self.showSettings()
      case .rotate:
        if self.tray.pairing?()?.usable == true {
          OARotate()
          self.host.refresh()
        }
      case .copyAddress:
        if let address = self.host.status?.URL {
          NSPasteboard.general.clearContents()
          NSPasteboard.general.setString(address, forType: .string)
        }
      case .toggleApproval:
        if self.host.status != nil { self.host.setApproval(!self.host.approval) }
      case .quit: NSApp.terminate(nil)
      }
      self.updateMenu()
    }
    tray.show()
    if CommandLine.arguments.contains("--settings") {
      DispatchQueue.main.async { [weak self] in self?.showSettings() }
    }
    client.browse()
    tick()
    // Session management lives outside the control view. Ordering the window out
    // never stops polling, capture, display reconfiguration, or native playback.
    let poll = Timer(
      timeInterval: 0.25, target: self, selector: #selector(tick), userInfo: nil, repeats: true)
    RunLoop.main.add(poll, forMode: .common)
    timer = poll
    let events = NSWorkspace.shared.notificationCenter
    for name in [NSWorkspace.willSleepNotification, NSWorkspace.sessionDidResignActiveNotification]
    {
      events.addObserver(self, selector: #selector(suspend(_:)), name: name, object: nil)
    }
    DistributedNotificationCenter.default().addObserver(
      self, selector: #selector(suspend(_:)), name: Notification.Name("com.apple.screenIsLocked"),
      object: nil)
  }

  private func installCommands() {
    let bar = NSMenu()
    func group(_ title: String) -> NSMenu {
      let menu = NSMenu(title: title)
      bar.addItem(withTitle: title, action: nil, keyEquivalent: "").submenu = menu
      return menu
    }
    let app = group("OpenAirDisplay")
    app.addItem(
      withTitle: "About OpenAirDisplay",
      action: #selector(NSApplication.orderFrontStandardAboutPanel(_:)), keyEquivalent: "")
    app.addItem(withTitle: "Settings…", action: #selector(showSettings), keyEquivalent: ",")
      .target = self
    app.addItem(.separator())
    app.addItem(
      withTitle: "Hide OpenAirDisplay", action: #selector(NSApplication.hide(_:)),
      keyEquivalent: "h")
    app.addItem(
      withTitle: "Quit OpenAirDisplay", action: #selector(NSApplication.terminate(_:)),
      keyEquivalent: "q")
    let edit = group("Edit")
    for (label, selector, key) in [
      ("Undo", "undo:", "z"), ("Cut", "cut:", "x"), ("Copy", "copy:", "c"),
      ("Paste", "paste:", "v"), ("Select All", "selectAll:", "a"),
    ] {
      edit.addItem(withTitle: label, action: NSSelectorFromString(selector), keyEquivalent: key)
    }
    let windows = group("Window")
    windows.addItem(
      withTitle: "Minimize Controls", action: #selector(minimizeControls), keyEquivalent: "m"
    ).target = self
    windows.addItem(
      withTitle: "Show OpenAirDisplay", action: #selector(showControls), keyEquivalent: "0"
    ).target = self
    windows.addItem(
      withTitle: "Close Window", action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w")
    NSApp.mainMenu = bar
    NSApp.windowsMenu = windows
  }

  nonisolated func userNotificationCenter(
    _ center: UNUserNotificationCenter, willPresent notification: UNNotification,
    withCompletionHandler done: @escaping (UNNotificationPresentationOptions) -> Void
  ) {
    done([.banner, .list])
  }
  @objc private func showSettings() {
    tray.show()
    if !host.confirmStop && controls.attachedSheet == nil { host.settings = true }
  }
  @objc private func minimizeControls() {
    if !tray.tucked { controls.performMiniaturize(nil) }
  }
  @objc private func showControls() { tray.show() }
  @objc private func tick() {
    host.checkLinks()
    if host.status != nil { host.refresh() }
    client.tick()
    updateMenu()
  }
  private func updateMenu() {
    if let status = host.status {
      let rows = status.Slots.enumerated().compactMap { i, slot -> MenuBar.Slot? in
        guard slot.ID != 0 else { return nil }
        return .init(number: i + 1, id: slot.ID, connected: slot.Connected, identity: slot.identity)
      }
      tray.update(.host(host.selected, rows))
    } else if client.page == .watching {
      tray.update(.receiving(client.slot))
    } else {
      tray.update(.idle)
    }
  }

  func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool
  {
    tray?.show()
    return false
  }
  func applicationDidBecomeActive(_ notification: Notification) {
    if controls != nil { client.browse() }
  }
  func windowShouldClose(_ sender: NSWindow) -> Bool {
    if host.status != nil {
      host.requestStop()
    } else if client.page == .watching {
      _ = tray.tuck()
    } else {
      NSApp.terminate(nil)
    }
    return false
  }
  func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
    guard host.status != nil else { return .terminateNow }
    tray.show()
    if !host.confirmStop {
      host.quitAfterStop = true
      host.requestStop()
    }
    return .terminateCancel
  }
  @objc private func suspend(_ notification: Notification) {
    host.stop()
    client.shutdown()
    updateMenu()
  }
  func applicationWillTerminate(_ notification: Notification) {
    timer?.invalidate()
    tray?.remove()
    host.stop()
    client.shutdown()
  }
}
