import AppKit

// Private pipe commands exercise a real confirmation with three synthetic
// peers. This test executable is never linked into the installed app.
@MainActor private var prompt: DisconnectPrompt?

@_cdecl("OATestDisconnect")
@MainActor func testDisconnect(_ command: Int32, _ id: UInt64) -> Int32 {
  switch command {
  case 1:
    guard prompt == nil, id != 0 else { return 1 }
    _ = NSApplication.shared
    let next = DisconnectPrompt(session: id, number: 1) { allowed in
      prompt = nil
      if allowed { OADrop(id) }
    }
    prompt = next
    next.present(over: nil)
  case 2, 3, 4, 5:
    guard let panel = prompt, panel.session == id else { return 2 }
    if command == 2 {
      panel.no.performClick(nil)
    } else if command == 3 {
      panel.yes.performClick(nil)
    } else {
      let chars = command == 4 ? "\r" : "\u{1b}"
      let key = NSEvent.keyEvent(
        with: .keyDown, location: .zero, modifierFlags: [],
        timestamp: ProcessInfo.processInfo.systemUptime + 0.05, windowNumber: panel.windowNumber,
        context: nil, characters: chars, charactersIgnoringModifiers: chars, isARepeat: false,
        keyCode: command == 4 ? 36 : 53)!
      if !panel.performKeyEquivalent(with: key) { return 3 }
    }
    if prompt != nil { return 4 }
  default: return 5
  }
  return 0
}
