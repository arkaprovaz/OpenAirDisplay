import AppKit

// AppKit de-emphasizes default buttons while a window is inactive. Keep
// the safe choice identifiable through activation changes in menu bar mode.
// Preserve the native button cell, keyboard focus, press and accessibility.
private final class SafeDefaultButton: NSButton {
  override func draw(_ dirtyRect: NSRect) {
    if NSApp.isActive && window?.isKeyWindow == true {
      super.draw(dirtyRect)
      return
    }
    let accent =
      NSColor.systemBlue.blended(withFraction: isHighlighted ? 0.4 : 0.24, of: .black)
      ?? .systemBlue
    accent.setFill()
    NSBezierPath(roundedRect: bounds, xRadius: bounds.height / 2, yRadius: bounds.height / 2).fill()
    let text = NSAttributedString(
      string: title,
      attributes: [
        .font: NSFont.systemFont(ofSize: 14, weight: .semibold), .foregroundColor: NSColor.white,
      ])
    let size = text.size()
    text.draw(at: NSPoint(x: bounds.midX - size.width / 2, y: bounds.midY - size.height / 2))
  }
}

// A nonblocking sheet when controls are visible, or a standalone panel while
// tucked. Both paths use the same buttons and a single-use completion.
@MainActor final class DisconnectPrompt: NSPanel, NSWindowDelegate {
  let session: UInt64
  let number: Int
  let yes = NSButton(title: "Yes", target: nil, action: nil)
  let no: NSButton = SafeDefaultButton(title: "No", target: nil, action: nil)
  private let openedBy: TimeInterval
  private var completion: ((Bool) -> Void)?

  init(session: UInt64, number: Int, completion: @escaping (Bool) -> Void) {
    self.session = session
    self.number = number
    self.completion = completion
    openedBy = NSApp.currentEvent?.timestamp ?? 0
    super.init(
      contentRect: NSRect(x: 0, y: 0, width: 362, height: 218),
      styleMask: [.titled, .closable, .fullSizeContentView], backing: .buffered, defer: false)
    title = "Do you want to disconnect?"
    titleVisibility = .hidden
    titlebarAppearsTransparent = true
    isReleasedWhenClosed = false
    hidesOnDeactivate = false
    isFloatingPanel = true
    delegate = self
    let headline = NSTextField(labelWithString: title)
    headline.font = .systemFont(ofSize: 17, weight: .bold)
    let detail = NSTextField(
      wrappingLabelWithString:
        "The \(hostDisplayLabel(number)) will disconnect. Its windows may move back to this Mac.")
    detail.alignment = .center
    detail.textColor = .labelColor
    detail.font = .systemFont(ofSize: 13)
    let icon = NSImageView(
      image: NSImage(systemSymbolName: "display", accessibilityDescription: nil) ?? NSImage())
    icon.contentTintColor = .controlAccentColor
    icon.symbolConfiguration = .init(pointSize: 33, weight: .medium)
    let actions = NSStackView(views: [yes, no])
    actions.spacing = 12
    actions.distribution = .fillEqually
    for button in [no, yes] {
      button.controlSize = .large
      button.bezelStyle = .rounded
      button.target = self
      button.keyEquivalentModifierMask = []
    }
    yes.action = #selector(accept)
    no.action = #selector(decline)
    no.bezelColor = .controlAccentColor
    no.keyEquivalent = "\r"
    defaultButtonCell = no.cell as? NSButtonCell
    initialFirstResponder = no
    let body = NSStackView(views: [icon, headline, detail, actions])
    body.orientation = .vertical
    body.alignment = .centerX
    body.spacing = 8
    body.setCustomSpacing(12, after: icon)
    body.setCustomSpacing(18, after: detail)
    body.translatesAutoresizingMaskIntoConstraints = false
    guard let root = contentView else { return }
    root.addSubview(body)
    NSLayoutConstraint.activate([
      body.centerXAnchor.constraint(equalTo: root.centerXAnchor),
      body.centerYAnchor.constraint(equalTo: root.centerYAnchor, constant: 4),
      detail.widthAnchor.constraint(equalToConstant: 304),
      actions.widthAnchor.constraint(equalToConstant: 304),
    ])
  }

  func present(over controls: NSWindow?) {
    #if SNAPSHOTS
      alphaValue = 0
    #endif
    if let controls, controls.isVisible, !controls.isMiniaturized, controls.attachedSheet == nil {
      controls.beginSheet(self) { [weak self] _ in self?.resolve(false) }
    } else {
      center()
      collectionBehavior = [.moveToActiveSpace, .fullScreenAuxiliary]
      #if !SNAPSHOTS
        NSApp.activate(ignoringOtherApps: true)
      #endif
      makeKeyAndOrderFront(nil)
    }
  }

  // AppKit can temporarily remove a sheet's default key equivalent during
  // presentation. Only a deliberate Yes activation can remove a session.
  private func handleCancelKey(_ event: NSEvent) -> Bool {
    guard event.type == .keyDown, [36, 76, 53].contains(event.keyCode) else { return false }
    if !event.isARepeat && event.timestamp > openedBy { resolve(false) }
    return true
  }
  override func performKeyEquivalent(with event: NSEvent) -> Bool {
    handleCancelKey(event) || super.performKeyEquivalent(with: event)
  }
  override func keyDown(with event: NSEvent) {
    if !handleCancelKey(event) { super.keyDown(with: event) }
  }
  @objc private func accept() {
    if let event = NSApp.currentEvent, event.type == .keyDown,
      event.isARepeat || event.timestamp <= openedBy || [36, 76, 53].contains(event.keyCode)
    {
      return
    }
    resolve(true)
  }
  @objc private func decline() { resolve(false) }
  override func cancelOperation(_ sender: Any?) { resolve(false) }
  func windowShouldClose(_ sender: NSWindow) -> Bool {
    resolve(false)
    return false
  }
  func windowWillClose(_ note: Notification) { resolve(false) }
  func resolve(_ allowed: Bool) {
    guard let callback = completion else { return }
    completion = nil
    if let owner = sheetParent { owner.endSheet(self) }
    orderOut(nil)
    callback(allowed)
  }
}
