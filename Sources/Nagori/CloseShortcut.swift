import AppKit
import Carbon.HIToolbox

enum CloseShortcut {
  static func matches(_ event: NSEvent) -> Bool {
    let modifiers: NSEvent.ModifierFlags = [.command, .shift, .control, .option, .function]
    guard event.type == .keyDown,
      event.modifierFlags.intersection(modifiers) == .command
    else { return false }

    let character = event.charactersIgnoringModifiers?.lowercased() ?? ""
    if character == "w" { return true }
    // Preserve the physical shortcut on non-Latin layouts without stealing
    // other letter shortcuts on layouts such as AZERTY.
    return event.keyCode == kVK_ANSI_W && !character.unicodeScalars.allSatisfy { $0.isASCII }
  }
}
