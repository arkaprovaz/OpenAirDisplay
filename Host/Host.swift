import AppKit
import Combine
import CoreGraphics
import SwiftUI
import UserNotifications

struct Receiver: Decodable {
  let ID: UInt64
  let IP: String
  var Kind: String? = nil
  var identity: String { "\(Kind ?? "Display") · \(IP)" }
  let Connected: Bool
  let Sent: UInt64
  let Width, Height, Scale: Int32
  var mode: OAMode { OAMode(width: Width, height: Height, scale: Scale) }
  var state: String {
    if ID == 0 { return "Slot available" }
    if !Connected { return "Connecting…" }
    return Sent > 0 ? "Streaming" : "Preparing display…"
  }
}

enum LinkState: String, Decodable {
  case ready, unplugged, address, missing, overlap
}

struct Connections: Decodable, Equatable {
  var wifi: LinkState = .missing
  var thunderbolt: LinkState = .missing

  func state(wired: Bool) -> LinkState { wired ? thunderbolt : wifi }

  func guidance(wired: Bool) -> String {
    if wired {
      switch thunderbolt {
      case .ready: return "Thunderbolt is ready on this Mac."
      case .unplugged: return "Connect a Thunderbolt cable to another computer."
      case .address: return "Cable connected. Waiting for a private or self-assigned IPv4 address."
      case .missing: return "Check Thunderbolt Bridge in Network settings."
      case .overlap: return "Thunderbolt Bridge and Wi-Fi need separate IPv4 subnets."
      }
    }
    return wifi == .ready ? "Wi-Fi is available." : "Join Wi-Fi with a private IPv4 address."
  }
}

struct ApprovalPrompt: Decodable {
  let ID: UInt64
  let IP, Kind, Match: String
  let Seconds: Int
  let Decided: Bool
}

struct JoinTracker {
  private var delivered = Set<UInt64>()
  mutating func arrivals(_ slots: [Receiver]) -> [(Int, String)] {
    delivered.formIntersection(slots.map(\.ID))
    return slots.enumerated().compactMap { i, row in
      guard row.ID != 0, row.Connected, delivered.insert(row.ID).inserted else { return nil }
      return (i + 1, row.identity)
    }
  }
}

struct HostStatus: Decodable {
  let Wired: Bool
  let Lost: Bool
  let URL: String
  let Code: String
  let Wait: Int
  let Slots: [Receiver]
  var Pending: ApprovalPrompt? = nil
  var full: Bool { Slots.allSatisfy { $0.ID != 0 } }
  var formatted: String { Code.prefix(4) + " " + Code.suffix(4) }
}

enum RecordingAccess {
  static let guidance =
    "Enable OpenAirDisplay in Screen & System Audio Recording.\nIf missing, copy the app path, click +, press ⇧⌘G and paste.\nQuit and reopen the app after granting access."
  // The OS request result is authoritative for this process. A denied request
  // will not prompt again. Always offer the exact installed bundle path.
  static func authorize(
    preflight: () -> Bool = CGPreflightScreenCaptureAccess,
    request: () -> Bool = CGRequestScreenCaptureAccess
  ) -> Bool {
    preflight() || request()
  }
}

@MainActor
final class Host: ObservableObject {
  @Published var settings = false
  @Published private(set) var approval: Bool
  private let defaults: UserDefaults
  private var tracker = JoinTracker()
  var promptArrived: (() -> Void)?

  init(defaults: UserDefaults = .standard) {
    self.defaults = defaults
    approval = defaults.bool(forKey: "requireHostApproval")
  }

  func setApproval(_ on: Bool) {
    guard on != approval else { return }
    OARequireApproval(on ? 1 : 0)
    defaults.set(on, forKey: "requireHostApproval")
    approval = on
    if status != nil { refresh() }
  }

  func decideRequest(_ id: UInt64, allow: Bool) {
    guard let p = status?.Pending, p.ID == id, !p.Decided, !confirmStop else { return }
    OADecide(id, allow ? 1 : 0)
    refresh()
  }

  private func notify(_ rows: [Receiver]) {
    for (slot, identity) in tracker.arrivals(rows) {
      #if !SNAPSHOTS
        let note = UNMutableNotificationContent()
        note.title = "OpenAirDisplay · \(hostDisplayLabel(slot)) connected"
        note.body = identity
        UNUserNotificationCenter.current().add(
          UNNotificationRequest(identifier: UUID().uuidString, content: note, trigger: nil)
        ) { _ in }
      #endif
    }
  }

  weak var controlWindow: NSWindow?
  private(set) var disconnectPrompt: DisconnectPrompt?
  @Published var status: HostStatus? {
    didSet {
      if let prompt = disconnectPrompt, !owns(prompt.session, number: prompt.number) {
        prompt.resolve(false)
      }
    }
  }
  private func owns(_ id: UInt64, number: Int) -> Bool {
    guard id != 0, let slots = status?.Slots, slots.indices.contains(number - 1) else {
      return false
    }
    return slots[number - 1].ID == id
  }

  func requestDisconnect(_ id: UInt64) {
    guard !confirmStop, id != 0, let index = status?.Slots.firstIndex(where: { $0.ID == id }) else {
      return
    }
    if let current = disconnectPrompt {
      if current.sheetParent == nil { current.makeKeyAndOrderFront(nil) }
      return
    }
    let number = index + 1
    let panel = DisconnectPrompt(session: id, number: number) { [weak self] allowed in
      guard let self else { return }
      self.disconnectPrompt = nil
      guard allowed, self.owns(id, number: number) else { return }
      self.drop(id)
    }
    disconnectPrompt = panel
    panel.present(over: controlWindow)
  }
  @Published var problem: String?
  @Published var requested = false
  @Published var confirmStop = false
  @Published var discoveryIssue: String?
  private let publisher = OADiscovery()
  private var advertisedURL: String?

  @Published var connections = Connections()
  @Published var wired = false
  var selected: String { wired ? "Thunderbolt" : "Wi-Fi" }
  var alternate: String { wired ? "Wi-Fi" : "Thunderbolt" }
  var available: Bool { connections.state(wired: wired) == .ready }

  func checkLinks() {
    let now = ProcessInfo.processInfo.systemUptime
    guard now - lastNetworkCheck > 0.8 else { return }
    lastNetworkCheck = now
    guard let raw = OAPaths() else { return }
    defer { free(raw) }
    if let result = try? JSONDecoder().decode(
      Connections.self, from: Data(bytes: raw, count: strlen(raw))),
      result != connections
    {
      connections = result
    }
  }

  func switchLink(to target: Bool) {
    guard target != wired else { return }
    problem = nil
    if status != nil {
      if let message = OASelect(target ? 1 : 0, 1) {
        problem = String(cString: message) + " The current host is unchanged."
        free(message)
        return
      }
      refresh()
    } else {
      wired = target
    }
  }

  private var screens = [UInt64: OACapture]()
  private var started = [UInt64: TimeInterval]()
  private var baseline = [UInt64: UInt64]()
  private var activity: NSObjectProtocol?
  private var lastNetworkCheck = 0.0

  var stopExplanation: String {
    guard let current = status else { return "Hosting has ended." }
    let paired: [Receiver] = current.Slots.filter { $0.ID != 0 }
    if paired.isEmpty {
      return "The current pairing code will expire. You can start hosting again at any time."
    }
    if paired.count == 1 {
      let slot = (current.Slots.firstIndex { $0.ID != 0 } ?? 0) + 1
      return "The \(hostDisplayLabel(slot)) will disconnect. Its windows may move back to this Mac."
    }
    return "\(paired.count) displays will disconnect. Their windows may move back to this Mac."
  }

  func requestStop() {
    guard status != nil, !confirmStop else { return }
    disconnectPrompt?.resolve(false)
    confirmStop = true
  }

  var quitAfterStop = false
  func decideStop(_ confirmed: Bool) {
    guard confirmStop else { return }
    confirmStop = false
    let quit = quitAfterStop
    quitAfterStop = false
    if confirmed {
      stop()
      if quit { DispatchQueue.main.async { NSApp.terminate(nil) } }
    }
  }

  func start() {
    guard status == nil else { return }
    problem = nil
    requested = false
    let older = ["local.openairdisplay.host", "local.openairdisplay.preview.thunderbolt"]
    guard
      !older.contains(where: {
        !NSRunningApplication.runningApplications(withBundleIdentifier: $0).isEmpty
      })
    else {
      problem = "Finish any sessions and quit the older OpenAirDisplay app before hosting."
      return
    }
    guard available else {
      problem = connections.guidance(wired: wired)
      return
    }
    guard RecordingAccess.authorize() else {
      requested = true
      problem = RecordingAccess.guidance
      return
    }
    OARequireApproval(approval ? 1 : 0)
    if let message = OASelect(wired ? 1 : 0, 0) {
      problem = String(cString: message)
      free(message)
      return
    }
    #if !SNAPSHOTS
      UNUserNotificationCenter.current().requestAuthorization(options: [.alert]) { _, _ in }
    #endif
    activity = ProcessInfo.processInfo.beginActivity(
      options: [.userInitiated, .idleDisplaySleepDisabled],
      reason: "Hosting extended displays")
    refresh()
  }

  func refresh() {
    guard let json = OAStatus() else { return }
    defer { free(json) }
    guard
      let next = try? JSONDecoder().decode(
        HostStatus.self, from: Data(bytes: json, count: strlen(json)))
    else {
      stop()
      problem = "Couldn’t read the host status. Start again."
      return
    }
    let now = ProcessInfo.processInfo.systemUptime
    wired = next.Wired
    if next.Lost {
      stop()
      problem =
        "\(selected) disconnected or its address changed. Hosting stopped. Select a ready connection and start again."
      return
    }
    for (id, screen) in screens where !next.Slots.contains(where: { $0.ID == id && $0.Connected }) {
      screen.stop()
      screens[id] = nil
      started[id] = nil
      baseline[id] = nil
    }
    for (index, slot) in next.Slots.enumerated() where slot.Connected {
      let old = screens[slot.ID]
      if old?.mode.width != slot.Width || old?.mode.height != slot.Height
        || old?.mode.scale != slot.Scale
      {
        problem = nil
        started[slot.ID] = now
        baseline[slot.ID] = slot.Sent
        screens[slot.ID] = OACapture(
          slot: index + 1, sessionID: slot.ID, mode: slot.mode, replacing: old)
      }
      let timedOut = slot.Sent == baseline[slot.ID] && now - (started[slot.ID] ?? now) > 14
      if screens[slot.ID]?.failure != nil || timedOut {
        if (screens[slot.ID]?.canReduce == true || timedOut) && OAReduce(slot.ID) == 1 {
          continue
        }
        problem =
          screens[slot.ID]?.failure
          ?? "No frames arrived. Check Screen Recording permission and reconnect."
        drop(slot.ID)
        return
      }
    }
    if next.URL != advertisedURL, let ip = URL(string: next.URL)?.host {
      advertisedURL = next.URL
      discoveryIssue = nil
      publisher.changed = { [weak self] _, issue in self?.discoveryIssue = issue }
      publisher.publish(ip, interface: OAHostIndex())
    }
    let prompt = next.Pending
    let newPrompt = prompt?.Decided == false && prompt?.ID != status?.Pending?.ID
    status = next
    if newPrompt {
      settings = false
      promptArrived?()
    }
    notify(next.Slots)
  }

  #if SNAPSHOTS
    var observedDrop: ((UInt64) -> Void)?
  #endif
  private func drop(_ id: UInt64) {
    #if SNAPSHOTS
      observedDrop?(id)
    #endif
    OADrop(id)
    screens.removeValue(forKey: id)?.stop()
    started[id] = nil
    baseline[id] = nil
    refresh()
  }

  func stop() {
    disconnectPrompt?.resolve(false)
    publisher.stop()
    advertisedURL = nil
    discoveryIssue = nil
    confirmStop = false
    quitAfterStop = false
    OAStop()
    for screen in screens.values { screen.stop() }
    screens.removeAll()
    started.removeAll()
    baseline.removeAll()
    tracker = JoinTracker()
    status = nil
    problem = nil
    if let activity { ProcessInfo.processInfo.endActivity(activity) }
    activity = nil
  }

  func openSettings(_ path: String) {
    if let url = URL(string: "x-apple.systempreferences:" + path) {
      NSWorkspace.shared.open(url)
    }
  }
}
