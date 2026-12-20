import AppKit
import Combine
import SwiftUI

private struct Frost: NSViewRepresentable {
  let client: Client
  let solid: Bool
  func makeNSView(context: Context) -> NSVisualEffectView {
    let effect = NSVisualEffectView()
    effect.material = .underWindowBackground
    effect.blendingMode = .behindWindow
    effect.state = .active
    return effect
  }
  func updateNSView(_ effect: NSVisualEffectView, context: Context) {
    effect.isHidden = solid
    DispatchQueue.main.async {
      guard let window = effect.window else { return }
      client.mainWindow = window
      window.isOpaque = false
      window.backgroundColor = .clear
      window.titlebarAppearsTransparent = true
      window.standardWindowButton(.zoomButton)?.isEnabled = false
    }
  }
}

private struct QuietGlass: ViewModifier {
  var radius: CGFloat
  @Environment(\.accessibilityReduceTransparency) var solid
  @Environment(\.colorScheme) var scheme
  @ViewBuilder func body(content: Content) -> some View {
    let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
    if #available(macOS 26.0, *), !solid {
      content
        .foregroundStyle(scheme == .dark ? Color(white: 0.95) : Color(white: 0.09))
        .background(
          (scheme == .dark ? Color.white.opacity(0.08) : Color.white.opacity(0.36)), in: shape
        )
        .glassEffect(.regular.interactive(), in: shape)
        .overlay(
          shape.strokeBorder(.primary.opacity(0.09), lineWidth: 0.75).allowsHitTesting(false))
    } else {
      content.foregroundStyle(scheme == .dark ? Color(white: 0.95) : Color(white: 0.09)).background(
        (scheme == .dark ? Color(white: 0.23) : Color.white).opacity(solid ? 1 : 0.84), in: shape
      )
      .overlay(shape.stroke(.separator, lineWidth: 0.6))
      .shadow(color: .black.opacity(0.10), radius: 3, y: 1)
    }
  }
}
extension View {
  fileprivate func panel(_ radius: CGFloat = 16) -> some View {
    let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
    return self.background(.background, in: shape).overlay(shape.stroke(.separator, lineWidth: 0.6))
  }
  fileprivate func quiet(_ radius: CGFloat = 20) -> some View {
    self.contentShape(RoundedRectangle(cornerRadius: radius)).modifier(QuietGlass(radius: radius))
  }
  fileprivate func prominent() -> some View {
    self.buttonStyle(.borderedProminent).controlSize(.large).keyboardShortcut(.defaultAction)
  }
  fileprivate func captionRow() -> some View {
    self.font(.system(size: 13, weight: .semibold)).frame(maxWidth: .infinity, alignment: .leading)
  }
}
private var danger: Color {
  Color(
    nsColor: NSColor(
      name: nil,
      dynamicProvider: { appearance in
        let dark = appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
        return NSColor.systemRed.blended(
          withFraction: dark ? 0.46 : 0.40, of: dark ? .white : .black) ?? .systemRed
      }))
}

struct StopSheet: View {
  @ObservedObject var host: Host
  var body: some View {
    VStack(spacing: 0) {
      Image(systemName: "display.2").font(.system(size: 28, weight: .medium)).foregroundStyle(
        .white
      )
      .frame(width: 48, height: 48).background(
        LinearGradient(
          colors: [.indigo, .blue], startPoint: .topLeading, endPoint: .bottomTrailing),
        in: RoundedRectangle(cornerRadius: 12))
      Text("Stop Hosting?").font(.system(size: 17, weight: .bold)).padding(.top, 12)
      Text(host.stopExplanation).multilineTextAlignment(.center).fixedSize(
        horizontal: false, vertical: true
      ).frame(minHeight: 36).padding(.top, 6)
      HStack(spacing: 12) {
        Button(role: .destructive) {
          host.decideStop(true)
        } label: {
          Text("Stop Hosting").fontWeight(.semibold).foregroundStyle(danger).frame(
            maxWidth: .infinity
          ).frame(height: 34).quiet()
        }.buttonStyle(.plain)
        Button(role: .cancel) {
          host.decideStop(false)
        } label: {
          Text("Cancel").frame(minWidth: 100)
        }
        .buttonStyle(.borderedProminent).controlSize(.large).keyboardShortcut(.defaultAction)
        .frame(width: 138)
      }.padding(.top, 18)
    }
    .padding(20).frame(width: 328).interactiveDismissDisabled()
    .onExitCommand { host.decideStop(false) }
  }
}

struct SettingsPane: View {
  @ObservedObject var host: Host
  var body: some View {
    VStack(alignment: .leading, spacing: 16) {
      Text("Hosting").font(.title2.bold())
      VStack(alignment: .leading, spacing: 10) {
        HStack(alignment: .center, spacing: 12) {
          Text("Require My Approval").fontWeight(.semibold).accessibilityHidden(true)
          Spacer(minLength: 12)
          Toggle(
            "Require My Approval", isOn: Binding(get: { host.approval }, set: host.setApproval)
          )
          .labelsHidden().toggleStyle(.switch).fixedSize().accessibilityLabel("Require My Approval")
        }.frame(maxWidth: .infinity, alignment: .leading)
        Text(
          host.approval
            ? "After a correct passcode, compare the numbers and choose Allow or Deny for each display."
            : "Anyone on this network with the current passcode can connect without asking you."
        )
        .foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
      }.padding(16).panel()
      Text("Changing this setting cancels pending requests. Connected displays stay on.")
        .foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
      Divider()
      Text(
        "Join notifications show the receiver type and IP address. Manage alerts in System Settings → Notifications."
      ).fixedSize(horizontal: false, vertical: true)
      HStack {
        Spacer()
        Button("Done") { host.settings = false }.prominent()
      }
    }.padding(24).frame(width: 408).onExitCommand { host.settings = false }
  }
}

struct ApprovalCard: View {
  @ObservedObject var host: Host
  let prompt: ApprovalPrompt
  @State private var ready = false
  var body: some View {
    VStack(spacing: 8) {
      if prompt.Decided {
        Text("Finishing request…").foregroundStyle(.secondary)
      } else {
        HStack {
          Text("Allow this display?").font(.headline)
          Spacer()
          Text("\(prompt.Seconds)s").monospacedDigit().foregroundStyle(.secondary)
        }
        HStack {
          VStack(alignment: .leading, spacing: 4) {
            Text("\(prompt.Kind) · \(prompt.IP)").fontWeight(.medium)
            Text("Check this number on the receiver.").foregroundStyle(.secondary).font(
              .system(size: 12))
          }
          Spacer()
          Text(verbatim: prompt.Match).font(
            .system(size: 25, weight: .semibold, design: .monospaced)
          ).privacySensitive()
        }
        HStack {
          Text("Only allow a device you recognize.").font(.system(size: 12)).foregroundStyle(
            .secondary)
          Spacer()
          Button("Deny") { host.decideRequest(prompt.ID, allow: false) }.keyboardShortcut(
            .defaultAction)
          Button("Allow") { host.decideRequest(prompt.ID, allow: true) }.disabled(!ready)
        }.controlSize(.large)
      }
    }.frame(maxWidth: .infinity).frame(height: 139).padding(.horizontal, 16).panel()
      .task(id: prompt.ID) {
        ready = false
        try? await Task.sleep(nanoseconds: 750_000_000)
        if !Task.isCancelled { ready = true }
      }
  }
}

struct HostView: View {
  @ObservedObject var host: Host
  @ObservedObject var client: Client
  @Environment(\.accessibilityReduceTransparency) var solid
  @Environment(\.accessibilityReduceMotion) var reducedMotion
  @Environment(\.colorScheme) var scheme
  @Environment(\.colorSchemeContrast) var contrast
  @FocusState private var focus: Focus?
  enum Focus { case ip, code }
  @State private var switching = false
  @State private var target = false
  @State private var copied = false
  @State private var copiedPath = false
  var body: some View {
    VStack(spacing: 0) {
      Text("OpenAirDisplay").font(.system(size: 13, weight: .semibold)).frame(height: 48)
        .frame(maxWidth: .infinity).overlay(alignment: .trailing) {
          Button {
            host.settings = true
          } label: {
            Image(systemName: "gearshape").frame(width: 32, height: 32)
          }
          .buttonStyle(.plain).help("Settings").accessibilityLabel("Settings").padding(
            .trailing, 12)
        }
      Group {
        if let status = host.status {
          running(status)
        } else if let match = client.match, client.page == .code {
          VStack(spacing: 18) {
            Image(systemName: "display").font(.system(size: 48)).foregroundStyle(Color.accentColor)
            Text("Waiting for host approval").font(.title.bold())
            Text("Check that this number matches the request on the host Mac.")
              .multilineTextAlignment(.center).foregroundStyle(.secondary)
            Text(verbatim: match).font(.system(size: 34, weight: .semibold, design: .monospaced))
              .privacySensitive().padding(14).panel()
            Button("Cancel Request") {
              client.leave("Request canceled. Enter a fresh code to try again.")
            }.keyboardShortcut(.cancelAction).controlSize(.large)
          }.padding(.top, 76)
        } else if client.page == .code {
          passcode
        } else if client.page == .watching {
          watching
        } else {
          start
        }
      }.padding(.horizontal, 36)
      Spacer(minLength: 0)
    }
    .frame(width: 520, height: 524, alignment: .top)
    .background {
      #if SNAPSHOTS
        Color(nsColor: .windowBackgroundColor)
      #else
        ZStack {
          Frost(client: client, solid: solid || contrast == .increased)
          if solid || contrast == .increased {
            Color(nsColor: .windowBackgroundColor)
          } else {
            (scheme == .dark ? Color.black : Color.white).opacity(0.10)
          }
        }.ignoresSafeArea()
      #endif
    }
    .sheet(isPresented: $host.settings) { SettingsPane(host: host) }
    .sheet(isPresented: $host.confirmStop) { StopSheet(host: host) }
    .alert(target ? "Switch to Thunderbolt?" : "Switch to Wi-Fi?", isPresented: $switching) {
      Button("Cancel", role: .cancel) {}
      Button("Switch Connection", role: .destructive) {
        if host.status != nil {
          host.switchLink(to: target)
          copied = false
        }
      }
    } message: {
      Text(
        "Switching disconnects paired displays and may move windows back to this Mac. Rejoin at the new address with fresh codes. Your network settings won’t change."
      )
    }
    .onChange(of: client.page) { _, p in
      focus = p == .code ? .code : (p == .start && !client.hosting ? .ip : nil)
    }
    .onChange(of: client.busy) { _, busy in if !busy && client.page == .code { focus = .code } }
    .onAppear { if !client.hosting && client.page == .start { focus = .ip } }
  }
  private var roleTint: Color {
    Color(
      nsColor: NSColor.systemBlue.blended(
        withFraction: scheme == .dark ? 0.46 : 0.3, of: scheme == .dark ? .white : .black)
        ?? .systemBlue)
  }
  private func role(_ isHost: Bool) -> some View {
    let selected = client.hosting == isHost
    let shape = RoundedRectangle(cornerRadius: 18, style: .continuous)
    return Button {
      guard !selected else { return }
      host.problem = nil
      host.requested = false
      host.wired = false
      withAnimation(reducedMotion ? nil : .easeOut(duration: 0.16)) { client.choose(host: isHost) }
      focus = isHost ? nil : .ip
    } label: {
      VStack(spacing: 0) {
        ZStack {
          Image(systemName: isHost ? "laptopcomputer" : "display").font(
            .system(size: isHost ? 34 : 31))
          if isHost {
            Image(systemName: "arrow.up.right").font(.system(size: 12, weight: .bold)).offset(y: -1)
          }
        }.frame(height: 40).padding(.bottom, 6)
        Text(isHost ? "Host on This Mac" : "Use as Display").font(
          .system(size: 15, weight: .semibold))
        Text(isHost ? "Extend this Mac’s desktop" : "Extend another Mac’s desktop").font(
          .system(size: 12)
        ).foregroundStyle(Color.primary.opacity(0.78)).padding(.top, 4)
      }.foregroundStyle(selected ? roleTint : Color.primary)
        .frame(maxWidth: .infinity).frame(height: 110)
        .background {
          if selected {
            shape.fill(Color.accentColor.opacity(scheme == .dark ? 0.18 : 0.09)).overlay(
              shape.strokeBorder(Color.accentColor, lineWidth: 2))
          } else {
            Color.clear.quiet(18)
          }
        }
        .overlay(alignment: .topTrailing) {
          if selected {
            Image(systemName: "checkmark.circle.fill").font(.system(size: 18)).foregroundStyle(
              Color.accentColor
            ).padding(12)
          }
        }.contentShape(shape)
    }
    .buttonStyle(.plain).accessibilityAddTraits(selected ? .isSelected : [])
  }
  private var start: some View {
    VStack(spacing: 0) {
      Text("How will you use this Mac?").font(.system(size: 26, weight: .bold)).frame(height: 56)
      HStack(spacing: 16) {
        role(false)
        role(true)
      }.padding(.top, 8)
      if client.hosting { hostSetup } else { join }
    }
  }
  private func nearby(_ item: NearbyHost) -> some View {
    Button {
      client.proceed(item)
    } label: {
      HStack(spacing: 12) {
        Image(systemName: "laptopcomputer").font(.title).foregroundStyle(Color.accentColor).frame(
          width: 32)
        VStack(alignment: .leading, spacing: 3) {
          Text(item.name).font(.system(size: 14, weight: .medium)).lineLimit(1)
          Text(item.ip).font(.system(size: 12)).monospacedDigit().foregroundStyle(.secondary)
        }
        Spacer(minLength: 0)
        Label(item.connection, systemImage: item.connection == "Wi-Fi" ? "wifi" : "bolt.fill").font(
          .system(size: 12)
        ).foregroundStyle(.secondary)
        Image(systemName: "chevron.right").foregroundStyle(.secondary).font(
          .system(size: 12, weight: .semibold))
      }.padding(.horizontal, 16).frame(height: 59.5).contentShape(Rectangle())
    }.buttonStyle(.plain)
  }
  private var join: some View {
    VStack(spacing: 0) {
      Text("Host IP Address").captionRow().padding(.top, 24)
      HStack(spacing: 16) {
        TextField("192.168.1.10", text: $client.address)
          .font(.system(size: 14)).textFieldStyle(.plain).padding(.horizontal, 14).frame(height: 36)
          .panel(10)
          .overlay(
            RoundedRectangle(cornerRadius: 10).strokeBorder(
              Color.accentColor, lineWidth: focus == .ip ? 1.5 : 0)
          )
          .focused($focus, equals: .ip).accessibilityLabel("Host IP address")
          .onChange(of: client.address) { _, _ in client.issue = nil }
          .onSubmit { client.proceed() }
        Button {
          client.proceed()
        } label: {
          Text("Continue").frame(minWidth: 72, minHeight: 22)
        }.prominent()
      }.padding(.top, 10)
      Group {
        if let issue = client.issue {
          Text(issue).foregroundStyle(danger)
        } else {
          Text("Pair only on a trusted network. Codes travel over HTTP.").foregroundStyle(
            .secondary)
        }
      }.frame(maxWidth: .infinity, minHeight: 32, alignment: .leading).font(.system(size: 12))
      HStack {
        Text("Nearby Hosts").captionRow()
        Button {
          client.stopBrowsing()
          client.browse()
        } label: {
          Image(systemName: "arrow.clockwise").frame(width: 28, height: 26)
        }.buttonStyle(.plain).help("Refresh nearby hosts").accessibilityLabel(
          "Refresh nearby hosts")
      }
      if client.nearby.isEmpty {
        VStack(spacing: 7) {
          Image(systemName: "antenna.radiowaves.left.and.right").font(.title2).foregroundStyle(
            .secondary)
          Text(client.discoveryIssue ?? "No nearby hosts found").fontWeight(.medium)
          Text("Start hosting on another Mac or enter its IP address.").foregroundStyle(.secondary)
            .font(.system(size: 12))
        }.multilineTextAlignment(.center).frame(maxWidth: .infinity).frame(height: 120).panel()
      } else {
        ScrollView {
          VStack(spacing: 0) {
            ForEach(client.nearby) { item in
              nearby(item)
              if item != client.nearby.last { Divider().padding(.leading, 60) }
            }
          }
        }.frame(height: min(120, CGFloat(client.nearby.count) * 60)).panel().clipShape(
          RoundedRectangle(cornerRadius: 16))
      }
    }
  }
  private var passcode: some View {
    VStack(spacing: 0) {
      HStack {
        Button {
          client.leave()
        } label: {
          Label("Back", systemImage: "chevron.left").frame(width: 80, height: 32).quiet()
        }.buttonStyle(.plain).keyboardShortcut(.cancelAction)
        Spacer()
      }.padding(.top, 14)
      Image(systemName: "lock.display").font(.system(size: 48)).foregroundStyle(Color.accentColor)
        .frame(height: 60).padding(.top, 32)
      Text("Enter Passcode").font(.system(size: 26, weight: .bold)).padding(.top, 14)
      Text("Use the 8-digit code shown on \(client.label).").font(.system(size: 14))
        .foregroundStyle(.secondary)
        .lineLimit(2).multilineTextAlignment(.center).frame(height: 36)
      ZStack {
        HStack(spacing: 8) {
          ForEach(0..<8, id: \.self) { i in
            if i == 4 { Color.clear.frame(width: 8) }
            let here = focus == .code && i == min(7, client.digits.count)
            Text(i < client.digits.count ? "•" : "").font(.system(size: 24, weight: .medium))
              .frame(width: 40, height: 49).panel(10)
              .overlay(
                RoundedRectangle(cornerRadius: 10).strokeBorder(
                  Color.accentColor, lineWidth: here ? 2 : 0)
              )
              .overlay {
                if here && client.digits.count < 8 {
                  Capsule().fill(Color.accentColor).frame(width: 2, height: 22)
                }
              }
          }
        }.accessibilityHidden(true)
        SecureField("", text: $client.digits).textContentType(.oneTimeCode)
          .accessibilityLabel("Eight-digit pairing code")
          .textFieldStyle(.plain)
          .frame(width: 392, height: 49).opacity(0.015).focused($focus, equals: .code)
          .onChange(of: client.digits) { _, new in
            let clean = Client.cleanDigits(new)
            if clean != new { client.digits = clean }
            if !clean.isEmpty { client.issue = nil }
          }
          .onSubmit { client.submit() }.disabled(client.busy)
      }.frame(height: 49).padding(.top, 21).contentShape(Rectangle()).onTapGesture { focus = .code }
      if client.busy {
        Text("Connecting to the host…").foregroundStyle(.secondary).frame(height: 40)
      } else {
        Text(client.issue ?? "").font(.system(size: 12)).foregroundStyle(danger)
          .multilineTextAlignment(.center).frame(height: 40)
      }
      Button {
        client.submit()
      } label: {
        Text("Connect").frame(minWidth: 96, minHeight: 22)
      }.prominent().disabled(client.busy)
    }
  }
  private var watching: some View {
    VStack(spacing: 18) {
      Image(systemName: "display").font(.system(size: 56)).foregroundStyle(Color.accentColor)
      Text("Open Air \(client.slot)").font(.largeTitle.bold())
      Text(client.stats).monospacedDigit().foregroundStyle(.secondary)
      Button("Show Display") { client.focusVideo() }.prominent()
      Button("Leave Display") { client.leave() }
    }.frame(height: 410)
  }
  private func connectionRow(_ wired: Bool) -> some View {
    let ready = host.connections.state(wired: wired) == .ready
    return Button {
      if ready { host.switchLink(to: wired) }
    } label: {
      HStack(spacing: 12) {
        Image(systemName: wired ? "bolt.fill" : "wifi").font(.title2).frame(width: 28)
          .foregroundStyle(ready ? Color.accentColor : Color.secondary)
        Text(wired ? "Thunderbolt" : "Wi-Fi").font(.system(size: 14, weight: .medium))
        Spacer(minLength: 0)
        if !ready {
          let info =
            wired && host.connections.thunderbolt == .unplugged
            ? "Cable disconnected" : host.connections.guidance(wired: wired)
          Text(info).font(.system(size: 12)).foregroundStyle(.secondary).multilineTextAlignment(
            .trailing
          ).lineLimit(2)
        } else if wired == host.wired {
          Image(systemName: "checkmark").font(.title3.bold()).foregroundStyle(Color.accentColor)
        } else {
          Text("Available").foregroundStyle(.secondary)
        }
      }.padding(.horizontal, 16).frame(height: 53.5).contentShape(Rectangle())
    }.buttonStyle(.plain).allowsHitTesting(ready).accessibilityAddTraits(
      wired == host.wired ? .isSelected : [])
  }
  private var hostSetup: some View {
    VStack(spacing: 0) {
      Text("Connection").captionRow().padding(.top, 24).padding(.bottom, 10)
      VStack(spacing: 0) {
        connectionRow(false)
        Divider().padding(.leading, 54)
        connectionRow(true)
      }.panel()
      Group {
        if let problem = host.problem {
          Text(problem).font(.system(size: host.requested ? 12 : 13)).foregroundStyle(danger)
            .fixedSize(horizontal: false, vertical: true)
        } else {
          Text("Pair up to \(Int(OAMaxReceivers)) displays, each with its own code.")
            .foregroundStyle(.secondary)
        }
      }.multilineTextAlignment(.center).frame(height: 64)
      HStack {
        if host.requested {
          Button {
            host.openSettings("com.apple.preference.security?Privacy_ScreenCapture")
          } label: {
            Text("Open Settings…").frame(minWidth: 118, minHeight: 22)
          }.buttonStyle(.bordered).controlSize(.large).buttonBorderShape(.capsule)
        }
        Button {
          host.start()
        } label: {
          Text("Start Hosting").frame(minWidth: 118, minHeight: 22)
        }.prominent().buttonBorderShape(.capsule).disabled(!host.available)
      }
      if host.requested {
        HStack(spacing: 20) {
          Button(copiedPath ? "App Path Copied" : "Copy App Path") {
            let board = NSPasteboard.general
            board.clearContents()
            copiedPath = board.setString(Bundle.main.bundleURL.path, forType: .string)
            DispatchQueue.main.asyncAfter(deadline: .now() + 3) { copiedPath = false }
          }
          Button("Show in Finder") {
            NSWorkspace.shared.activateFileViewerSelecting([Bundle.main.bundleURL])
          }
        }.buttonStyle(.link).font(.system(size: 12)).padding(.top, 8)
      } else {
        Text("On trusted networks only. Pairing uses HTTP.").foregroundStyle(.secondary).font(
          .system(size: 12)
        ).padding(.top, 10)
      }
    }
  }
  private func slot(_ i: Int, _ receiver: Receiver) -> some View {
    HStack(spacing: 12) {
      Image(systemName: "display").font(.title2).foregroundStyle(
        receiver.Sent > 0 ? Color.accentColor : Color.secondary
      ).frame(width: 32)
      VStack(alignment: .leading, spacing: 3) {
        HStack(spacing: 6) {
          Text(hostDisplayLabel(i)).font(.system(size: 14, weight: .medium)).fixedSize()
          if receiver.ID != 0 {
            Text(receiver.Kind ?? "Display").font(.system(size: 11)).foregroundStyle(.secondary)
              .lineLimit(1)
              .minimumScaleFactor(0.9).help(receiver.identity)
          }
        }
        if receiver.ID != 0 {
          let spec =
            receiver.Sent > 0
            ? " · " + String(receiver.Width) + " × " + String(receiver.Height)
              + (receiver.Scale == 2 ? " HiDPI" : "") : ""
          Text(receiver.IP + (spec.isEmpty ? " · " + receiver.state : spec)).font(
            .system(size: 11.5)
          ).lineLimit(1).minimumScaleFactor(0.9).foregroundStyle(.secondary).help(receiver.state)
        }
      }
      Spacer()
      if receiver.ID == 0 {
        Text(receiver.state).foregroundStyle(.secondary)
      } else {
        Button {
          host.requestDisconnect(receiver.ID)
        } label: {
          Text("Disconnect").frame(width: 106, height: 30).quiet()
        }.buttonStyle(.plain).accessibilityLabel("Disconnect \(hostDisplayLabel(i))")
      }
    }.padding(.horizontal, 16).frame(height: 47.5)
  }
  private func running(_ status: HostStatus) -> some View {
    VStack(spacing: 0) {
      HStack {
        Image(systemName: host.wired ? "bolt.fill" : "wifi").font(.title).foregroundStyle(
          Color.accentColor)
        Text("Hosting on " + host.selected).font(.system(size: 22, weight: .bold))
        Spacer()
        Button {
          host.requestStop()
        } label: {
          Text("Stop Hosting").fontWeight(.semibold).foregroundStyle(danger).frame(
            width: 118, height: 30
          ).quiet()
        }.buttonStyle(.plain)
      }.frame(height: 58)
      HStack(spacing: 8) {
        if status.Pending != nil {
          Label(
            "Receiver details are self-reported. Verify the number.", systemImage: "hand.raised"
          ).font(.system(size: 12)).foregroundStyle(.secondary)
        } else if let issue = host.problem ?? host.discoveryIssue {
          Text(issue).font(.system(size: 12)).foregroundStyle(danger).fixedSize(
            horizontal: false, vertical: true)
        } else if host.connections.state(wired: !host.wired) == .ready {
          Label(host.alternate + " is available.", systemImage: host.wired ? "wifi" : "bolt.fill")
            .foregroundStyle(.secondary)
          Spacer()
          Button {
            target = !host.wired
            switching = true
          } label: {
            Text("Use " + host.alternate + "…").frame(width: 150, height: 30).quiet()
          }.buttonStyle(.plain)
        } else {
          Text(
            host.wired
              ? "Use this address on the cabled computers."
              : (host.connections.thunderbolt == .address
                || host.connections.thunderbolt == .overlap
                ? host.connections.guidance(wired: true)
                : "Enter the host IP in the app or open the address in a browser.")
          ).foregroundStyle(.secondary)
        }
        Spacer(minLength: 0)
      }.frame(height: 48).padding(.bottom, 7)
      if let prompt = status.Pending {
        ApprovalCard(host: host, prompt: prompt).id(prompt.ID)
      } else {
        VStack(spacing: 0) {
          HStack {
            VStack(alignment: .leading, spacing: 4) {
              Text("Host address").foregroundStyle(.secondary)
              Text(verbatim: status.URL).font(.system(size: 18, weight: .semibold))
                .monospacedDigit()
                .textSelection(.enabled).lineLimit(1).minimumScaleFactor(0.8)
            }
            Spacer()
            Button {
              NSPasteboard.general.clearContents()
              NSPasteboard.general.setString(status.URL, forType: .string)
              copied = true
              DispatchQueue.main.asyncAfter(deadline: .now() + 3) { copied = false }
            } label: {
              Label(copied ? "Copied" : "Copy", systemImage: copied ? "checkmark" : "doc.on.doc")
                .frame(width: 86, height: 30).quiet()
            }
            .buttonStyle(.plain).help("Copy address only")
          }.frame(height: 69)
          Divider()
          HStack {
            if status.full {
              Label(
                "All \(status.Slots.count) displays are in use.", systemImage: "checkmark.circle")
            } else if status.Wait > 0 {
              Label("Too many attempts. Try again in \(status.Wait) seconds.", systemImage: "clock")
            } else {
              VStack(alignment: .leading, spacing: 2) {
                Text(
                  status.Slots.contains { $0.ID != 0 }
                    ? "Passcode for the next display" : "One-time passcode"
                ).foregroundStyle(.secondary)
                Text(verbatim: status.formatted).font(
                  .system(size: 25, weight: .semibold, design: .monospaced)
                ).privacySensitive()
              }
              Spacer()
              Button {
                OARotate()
                host.refresh()
              } label: {
                Text("New Code").frame(width: 106, height: 30).quiet()
              }.buttonStyle(.plain)
            }
            Spacer(minLength: 0).frame(width: 0)
          }.frame(maxWidth: .infinity, alignment: .leading).frame(height: 70)
        }.padding(.horizontal, 18).panel()
      }
      HStack {
        Text("Displays").fontWeight(.semibold)
        Spacer()
        Button("Arrange Displays…") { host.openSettings("com.apple.Displays-Settings.extension") }
          .buttonStyle(.link)
      }.frame(height: 46)
      VStack(spacing: 0) {
        ForEach(status.Slots.indices, id: \.self) { idx in
          if idx > 0 { Divider().padding(.leading, 60) }
          slot(idx + 1, status.Slots[idx])
        }
      }.panel()
      if host.problem != nil || host.discoveryIssue != nil {
        Button("Dismiss Message") {
          host.problem = nil
          host.discoveryIssue = nil
        }.buttonStyle(.link).padding(.top, 8)
      }
    }
  }
}
