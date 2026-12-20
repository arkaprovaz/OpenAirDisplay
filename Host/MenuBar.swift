import AppKit

func hostDisplayLabel(_ number: Int) -> String {
  "Open Air \(number) display"
}

// Only the control window changes its minimize behavior. The video is a separate window.
@MainActor final class ControlWindow: NSWindow {
  weak var tray: MenuBar?
  override func miniaturize(_ sender: Any?) {
    if tray?.tuck() != true { super.miniaturize(sender) }
  }
}

@MainActor final class MenuBar: NSObject, NSMenuDelegate {
  struct Slot: Equatable {
    let number: Int
    let id: UInt64
    let connected: Bool
    var identity: String = ""
  }
  enum Mode: Equatable {
    case idle
    case host(String, [Slot])
    case receiving(Int)

    var usesStatusItem: Bool {
      switch self {
      case .idle: return false
      case .host, .receiving: return true
      }
    }
    var title: String {
      switch self {
      case .idle: return "OpenAirDisplay"
      case .host(let link, let rows):
        return "Hosting on \(link) · \(rows.count) of \(OAMaxReceivers) in use"
      case .receiving(let slot): return "Receiving Open Air \(slot)"
      }
    }
  }
  enum Action: Equatable {
    case show, add, settings, rotate, copyAddress, toggleApproval
    case drop(UInt64)
    case stop, video, leave, quit
  }
  private(set) var mode = Mode.idle
  private(set) var tucked = false
  private var item: NSStatusItem?
  private(set) var menu = NSMenu()
  private let window: ControlWindow
  var performAction: ((Action) -> Void)?

  struct Pairing {
    let address, code: String
    let wait: Int
    let full, pending, approval: Bool
    var usable: Bool { !pending && !full && wait == 0 && !code.isEmpty }
    func caption(local: Bool) -> String {
      if full { return "All displays are in use" }
      if wait > 0 { return "Pairing paused · \(wait)s" }
      if pending { return "Request in progress…" }
      if !local { return "View passcode on a local display" }
      return usable ? "Passcode   " + code : "Waiting for passcode…"
    }
  }
  var pairing: (() -> Pairing?)?
  private var isOpen = false
  private var origin: CGDirectDisplayID?
  private var codeRow: NSMenuItem?
  private var addressRow: NSMenuItem?
  private var rotateRow: NSMenuItem?
  private var toggleRow: NSMenuItem?
  private var addRow: NSMenuItem?
  private var openedMode = Mode.idle

  // Status menus can be composited by macOS outside our application’s
  // ScreenCaptureKit filter. Reveal credentials only on a safe local output.
  static func safeOutput(vendor: UInt32, active: Bool, mirrored: Bool) -> Bool {
    active && !mirrored && vendor != 0x4f41
  }
  private static func safe(_ id: CGDirectDisplayID) -> Bool {
    safeOutput(
      vendor: CGDisplayVendorNumber(id), active: CGDisplayIsActive(id) != 0,
      mirrored: CGDisplayIsInMirrorSet(id) != 0)
  }
  private func menuScreen() -> CGDirectDisplayID? {
    let point = NSEvent.mouseLocation
    guard let screen = NSScreen.screens.first(where: { $0.frame.contains(point) }),
      let number = screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber,
      Self.safe(number.uint32Value)
    else { return nil }
    if let buttonScreen = item?.button?.window?.screen,
      let n = buttonScreen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber,
      !Self.safe(n.uint32Value)
    {
      return nil
    }
    return number.uint32Value
  }
  func menuWillOpen(_ menu: NSMenu) {
    origin = menuScreen()
    isOpen = true
    openedMode = mode
    updateDetails()
  }
  func menuDidClose(_ menu: NSMenu) {
    isOpen = false
    origin = nil
    codeRow?.title = "Passcode"
  }
  private func updateDetails() {
    guard isOpen, case .host = mode, let info = pairing?() else { return }
    // Never retarget a visible disconnect command when a slot is reused.
    if mode != openedMode {
      menu.cancelTracking()
      codeRow?.title = "Passcode"
      return
    }
    let local = origin.map(Self.safe) ?? false
    codeRow?.title = info.caption(local: local)
    addressRow?.title = info.address
    rotateRow?.isEnabled = local && info.usable
    toggleRow?.state = info.approval ? .on : .off
    addRow?.isEnabled = info.usable
  }

  init(window: ControlWindow) {
    self.window = window
    super.init()
    window.tray = self
    menu.autoenablesItems = false
    menu.delegate = self
    // Leave the yellow button’s native target/action intact. AppKit’s
    // performMiniaturize: clicks that button. Wiring it back to that same
    // selector causes unbounded recursion whenever tuck() declines.
  }

  func update(_ value: Mode) {
    defer { updateDetails() }
    guard value != mode else { return }
    if isOpen {
      menu.cancelTracking()
      menuDidClose(menu)
    }
    mode = value
    if !mode.usesStatusItem {
      if tucked { show(activate: false) }
      remove()
      return
    }
    if item == nil {
      let status = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
      status.menu = menu
      item = status
    }
    let button = item?.button
    let icon = NSImage(systemSymbolName: "display.2", accessibilityDescription: "OpenAirDisplay")
    icon?.isTemplate = true
    button?.image = icon
    if icon == nil { button?.title = "OA" }
    button?.toolTip = mode.title
    button?.setAccessibilityLabel("OpenAirDisplay, " + mode.title)
    if window.isMiniaturized {
      window.deminiaturize(nil)
      _ = tuck()
    }
  }

  func remove() {
    menuDidClose(menu)
    if let item { NSStatusBar.system.removeStatusItem(item) }
    item = nil
  }

  var hasStatusItem: Bool {
    guard let item else { return false }
    return item.isVisible && item.button != nil && item.menu === menu
  }

  func tuck() -> Bool {
    guard mode.usesStatusItem, hasStatusItem else { return false }
    guard !tucked, window.attachedSheet == nil else { return true }
    guard NSApp.setActivationPolicy(.accessory) else { return false }
    tucked = true
    window.orderOut(nil)
    return true
  }

  func show(activate: Bool = true) {
    if tucked || NSApp.activationPolicy() != .regular {
      _ = NSApp.setActivationPolicy(.regular)
    }
    tucked = false
    if window.isMiniaturized { window.deminiaturize(nil) }
    if activate {
      NSApp.activate(ignoringOtherApps: true)
      window.makeKeyAndOrderFront(nil)
    } else {
      window.orderFront(nil)
    }
  }

  func menuNeedsUpdate(_ menu: NSMenu) {
    menu.removeAllItems()
    codeRow = nil
    addressRow = nil
    rotateRow = nil
    toggleRow = nil
    addRow = nil
    func add(_ title: String, _ action: Action, _ symbol: String, enabled: Bool = true) {
      let row = menu.addItem(withTitle: title, action: #selector(hit(_:)), keyEquivalent: "")
      row.target = self
      row.representedObject = action
      row.image = NSImage(systemSymbolName: symbol, accessibilityDescription: nil)
      row.isEnabled = enabled
    }
    menu.addItem(withTitle: mode.title, action: nil, keyEquivalent: "").isEnabled = false

    switch mode {
    case .host(_, let slots):
      if let info = pairing?() {
        add(info.address, .copyAddress, "doc.on.doc")
        addressRow = menu.items.last
        addressRow?.toolTip = "Copy Host Address"
        codeRow = menu.addItem(withTitle: "Passcode", action: nil, keyEquivalent: "")
        codeRow?.isEnabled = false
        add("New Code", .rotate, "arrow.clockwise", enabled: false)
        rotateRow = menu.items.last
        add("Require My Approval", .toggleApproval, "hand.raised")
        toggleRow = menu.items.last
        toggleRow?.state = info.approval ? .on : .off
      }
      add("Add Display…", .add, "plus", enabled: slots.count < Int(OAMaxReceivers))
      addRow = menu.items.last
      menu.addItem(.separator())
      for slot in slots {
        if slot.connected && !slot.identity.isEmpty {
          menu.addItem(withTitle: slot.identity, action: nil, keyEquivalent: "").isEnabled = false
        }
        add("Disconnect \(hostDisplayLabel(slot.number))", .drop(slot.id), "xmark.circle")
      }
      menu.addItem(.separator())
      add("Stop Hosting…", .stop, "stop.circle")
    case .receiving:
      add("Show Display", .video, "display")
      add("Leave Display", .leave, "rectangle.portrait.and.arrow.right")
    case .idle: break
    }
    menu.addItem(.separator())
    add("Show OpenAirDisplay", .show, "macwindow")
    add("Settings…", .settings, "gearshape")
    add("Quit OpenAirDisplay", .quit, "power")
  }

  @objc private func hit(_ sender: NSMenuItem) {
    guard let action = sender.representedObject as? Action else { return }
    switch action {
    case .show, .add: show()
    case .stop:
      show()
      performAction?(.stop)
    case .drop(let id):
      // A menu may outlive the pairing it was opened for. Never evict its replacement.
      if case .host(_, let rows) = mode, rows.contains(where: { $0.id == id }) {
        performAction?(action)
      }
    case .video, .leave:
      if case .receiving = mode { performAction?(action) }
    case .quit, .settings, .rotate, .copyAddress, .toggleApproval: performAction?(action)
    }
  }
}
