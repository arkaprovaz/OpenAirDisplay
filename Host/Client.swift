import AppKit
import SwiftUI

struct NearbyHost: Identifiable, Equatable {
  let name, ip, connection: String
  var id: String { ip }
}

struct Raster: Equatable {
  let width, height: Int32
  let scale: Double
  init(_ screen: NSScreen?, area: NSSize? = nil) {
    let factor = screen?.backingScaleFactor ?? 1
    let points = area ?? screen?.frame.size ?? NSSize(width: 1920, height: 1080)
    width = Int32((points.width * factor).rounded())
    height = Int32((points.height * factor).rounded())
    scale = factor
  }
}

@MainActor
final class Client: NSObject, ObservableObject, NSWindowDelegate {
  enum Page { case start, code, watching }
  struct Report: Decodable {
    let State, Message: String
    let Slot: Int
  }
  @Published var hosting = false
  @Published var page = Page.start
  @Published var address = ""
  @Published var label = ""
  @Published var digits = ""
  @Published var issue: String?
  @Published var discoveryIssue: String?
  @Published var nearby = [NearbyHost]()
  @Published var busy = false
  @Published var match: String?
  @Published var stats = ""
  @Published var slot = 0
  weak var mainWindow: NSWindow?
  private let discovery = OADiscovery()
  private var browsing = false
  private var session: UInt64 = 0
  private var player: OAPlayer?
  private var viewer: NSWindow?
  private var bar: NSView?
  private var text: NSTextField?
  private var activity: NSObjectProtocol?
  private var size: Raster?
  private var previousTime = 0.0, lastFrame = 0.0, lastNetwork = 0.0
  private var previousDecode = 0.0
  private var previousCount: UInt64 = 0
  private var pending: Task<Void, Never>?

  func browse() {
    guard !hosting, page == .start, !browsing else { return }
    browsing = true
    discoveryIssue = nil
    nearby = []
    discovery.changed = { [weak self] rows, message in
      guard let self, self.browsing else { return }
      self.discoveryIssue = message
      self.nearby = rows.compactMap { row in
        guard let ip = row["ip"], let name = row["name"], let link = row["connection"] else {
          return nil
        }
        return NearbyHost(name: name, ip: ip, connection: link)
      }
    }
    #if !SNAPSHOTS
      discovery.browse()
    #endif
  }

  func stopBrowsing() {
    discovery.stop()
    browsing = false
    nearby = []
    discoveryIssue = nil
  }

  func choose(host: Bool) {
    guard page == .start, session == 0 else { return }
    issue = nil
    hosting = host
    if host { stopBrowsing() } else { browse() }
  }

  private func route(_ raw: String) -> Int32 {
    guard !raw.utf8.contains(0), raw.utf8.count <= 64 else { return 0 }
    return raw.withCString { OAClientRoute(UnsafeMutablePointer(mutating: $0)) }
  }

  func proceed(_ row: NearbyHost? = nil) {
    guard !hosting, page == .start else { return }
    let raw = (row?.ip ?? address).trimmingCharacters(in: .whitespacesAndNewlines)
    guard route(raw) != 0 else {
      issue = "Use another Mac’s local IPv4 address on this Wi-Fi or Thunderbolt network."
      return
    }
    address = raw
    label = row?.name ?? (URL(string: raw.contains("://") ? raw : "http://" + raw)?.host ?? raw)
    issue = nil
    digits = ""
    stopBrowsing()
    page = .code
  }

  static func cleanDigits(_ pasted: String) -> String {
    String(pasted.filter { $0.isASCII && $0.isNumber }.prefix(8))
  }

  func submit() {
    guard page == .code, !busy, session == 0 else { return }
    guard digits.count == 8, digits.allSatisfy({ $0.isASCII && $0.isNumber }) else {
      issue = "Enter all eight digits from the host Mac."
      return
    }
    let view = Raster(mainWindow?.screen ?? NSScreen.main)
    size = view
    session = address.withCString { a in
      digits.withCString { code in
        OAClientConnect(
          UnsafeMutablePointer(mutating: a), UnsafeMutablePointer(mutating: code), view.width,
          view.height, view.scale)
      }
    }
    digits = ""
    guard session != 0 else {
      issue = "Host address unavailable. Go back and check the connection."
      return
    }
    issue = nil
    busy = true
    lastFrame = ProcessInfo.processInfo.systemUptime
    previousTime = lastFrame
    previousDecode = 0
    previousCount = 0
    player = OAPlayer(session: session)
  }

  func tick() {
    let now = ProcessInfo.processInfo.systemUptime
    if browsing && now - lastNetwork > 2 {
      lastNetwork = now
      let invalid = nearby.contains { route($0.ip) == 0 }
      if invalid {
        stopBrowsing()
        browse()
      }
    }
    guard session != 0 else { return }
    guard let raw = OAClientStatus(session) else {
      leave("The host ended this session.")
      return
    }
    defer { free(raw) }
    guard
      let report = try? JSONDecoder().decode(
        Report.self, from: Data(bytes: raw, count: strlen(raw)))
    else {
      leave("Couldn’t read the connection status.")
      return
    }
    if report.State == "error" {
      leave(report.Message)
      return
    }
    if report.State == "waiting" {
      if match != report.Message { match = report.Message }
      lastFrame = now
      return
    }
    if match != nil {
      match = nil
      previousTime = now
      lastFrame = now
    }
    guard let player else { return }
    if report.State == "connected" && player.frames > 0 && viewer == nil {
      slot = report.Slot
      busy = false
      page = .watching
      activity = ProcessInfo.processInfo.beginActivity(
        options: [.userInitiated, .idleDisplaySleepDisabled],
        reason: "Receiving an extended display")
      showVideo(player)
    }
    if player.frames != previousCount { lastFrame = now }
    if now - lastFrame > 20 {
      leave("No video arrived. Check the host’s recording permission and local network access.")
      return
    }
    if now - previousTime >= 1.5 {
      let current = player.frames
      let decode = player.decodeSeconds
      let frames = Double(current - previousCount)
      let fps = Int((frames / (now - previousTime)).rounded())
      let timing =
        frames > 0
        ? String(format: " · Decode %.1f ms", 1000 * (decode - previousDecode) / frames) : ""
      stats = "\(player.videoWidth) × \(player.videoHeight) · \(fps) fps" + timing
      text?.stringValue = stats
      previousCount = current
      previousTime = now
      previousDecode = decode
    }
  }

  func leave(_ reason: String? = nil) {
    match = nil
    pending?.cancel()
    if session != 0 { OAClientLeave(session) }
    session = 0
    player?.stop()
    player = nil
    viewer?.delegate = nil
    viewer?.close()
    viewer = nil
    bar = nil
    text = nil
    stats = ""
    busy = false
    digits = ""
    if let activity { ProcessInfo.processInfo.endActivity(activity) }
    activity = nil
    issue = reason
    page = reason == nil ? .start : .code
    if page == .start { browse() }
  }
  func shutdown() {
    stopBrowsing()
    if session != 0 { leave("Session ended. Enter a new pairing code.") }
    digits = ""
  }
  func focusVideo() {
    NSApp.activate(ignoringOtherApps: true)
    if viewer?.isMiniaturized == true { viewer?.deminiaturize(nil) }
    viewer?.makeKeyAndOrderFront(nil)
  }
  @objc private func exitDisplay() { leave() }
  @objc private func full() { viewer?.toggleFullScreen(nil) }

  private func showVideo(_ surface: OAPlayer) {
    let display = mainWindow?.screen ?? NSScreen.main
    let maxSize = display?.visibleFrame.size ?? NSSize(width: 1200, height: 800)
    let aspect = min(
      4, max(0.25, CGFloat(surface.videoWidth) / CGFloat(max(1, surface.videoHeight))))
    let w = min(maxSize.width * 0.85, (maxSize.height - 96) * aspect * 0.86)
    let rect = NSRect(x: 0, y: 0, width: max(540, w), height: max(340, w / aspect + 44))
    let window = NSWindow(
      contentRect: rect, styleMask: [.closable, .resizable, .miniaturizable, .titled],
      backing: .buffered, defer: false, screen: display)
    window.canHide = false
    window.title = "Open Air \(slot)"
    window.minSize = NSSize(width: 540, height: 340)
    window.isReleasedWhenClosed = false
    window.backgroundColor = .black
    window.collectionBehavior = [.fullScreenPrimary]
    window.delegate = self
    viewer = window
    let header = NSVisualEffectView()
    header.material = .headerView
    header.state = .active
    header.blendingMode = .behindWindow
    bar = header
    let label = NSTextField(labelWithString: "Receiving Open Air \(slot)…")
    label.font = .monospacedDigitSystemFont(ofSize: 12, weight: .regular)
    label.lineBreakMode = .byTruncatingTail
    self.text = label
    let expand = NSButton(title: "Full Screen", target: self, action: #selector(full))
    let exit = NSButton(title: "Leave", target: self, action: #selector(exitDisplay))
    let controls = NSStackView(views: [label, NSView(), expand, exit])
    controls.spacing = 12
    controls.translatesAutoresizingMaskIntoConstraints = false
    header.addSubview(controls)
    NSLayoutConstraint.activate([
      controls.leadingAnchor.constraint(equalTo: header.leadingAnchor, constant: 14),
      controls.trailingAnchor.constraint(equalTo: header.trailingAnchor, constant: -14),
      controls.centerYAnchor.constraint(equalTo: header.centerYAnchor),
    ])
    window.contentView?.addSubview(header)
    window.contentView?.addSubview(surface)
    window.center()
    layout()
    #if CLIENT_FLOW_TEST
      window.displayIfNeeded()
    #else
      window.makeKeyAndOrderFront(nil)
    #endif
  }
  #if CLIENT_FLOW_TEST
    var testFrames: UInt64 { player?.frames ?? 0 }
    var videoReady: Bool { player?.ready == true && (player?.frames ?? 0) > 10 && viewer != nil }
  #endif
  private func layout() {
    guard let w = viewer, let bounds = w.contentView?.bounds, let surface = player else { return }
    let full = w.styleMask.contains(.fullScreen)
    let h: CGFloat = full ? 0 : 44
    bar?.isHidden = full
    bar?.frame = NSRect(x: 0, y: bounds.height - h, width: bounds.width, height: h)
    surface.frame = NSRect(x: 0, y: 0, width: bounds.width, height: bounds.height - h)
  }
  private func measure() {
    pending?.cancel()
    pending = Task { [weak self] in
      try? await Task.sleep(nanoseconds: 550_000_000)
      guard !Task.isCancelled, let self, let w = self.viewer, let s = w.screen else { return }
      let area = w.styleMask.contains(.fullScreen) ? self.player?.bounds.size : nil
      let next = Raster(s, area: area)
      if next != self.size {
        OAClientResize(self.session, next.width, next.height, next.scale)
        self.size = next
      }
    }
  }
  func windowDidResize(_ notification: Notification) {
    layout()
    if viewer?.styleMask.contains(.fullScreen) == true { measure() }
  }
  func windowDidChangeScreen(_ notification: Notification) { measure() }
  func windowDidChangeBackingProperties(_ notification: Notification) { measure() }
  func windowDidEnterFullScreen(_ notification: Notification) {
    layout()
    measure()
  }
  func windowDidExitFullScreen(_ notification: Notification) {
    layout()
    pending?.cancel()
  }
  func windowWillClose(_ notification: Notification) {
    viewer?.delegate = nil
    viewer = nil
    leave()
  }
}
