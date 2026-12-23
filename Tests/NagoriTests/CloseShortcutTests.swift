import AppKit
import Testing

@testable import Nagori

struct CloseShortcutTests {
  @Test func commandW() throws {
    #expect(try matches("w", .command))
    #expect(try matches("W", [.command, .capsLock]))
    #expect(try matches("ц", .command))
    #expect(try matches("w", .command, keyCode: 6))
  }

  @Test func unrelatedKeysPassThrough() throws {
    #expect(try !matches("w", []))
    #expect(try !matches("w", [.command, .shift]))
    #expect(try !matches("w", [.command, .option]))
    #expect(try !matches("w", [.command, .control]))
    #expect(try !matches("z", .command))
    #expect(try !matches("q", .command, keyCode: 12))
  }

  private func matches(_ character: String, _ flags: NSEvent.ModifierFlags, keyCode: UInt16 = 13)
    throws -> Bool
  {
    let event = try #require(
      NSEvent.keyEvent(
        with: .keyDown, location: .zero, modifierFlags: flags,
        timestamp: 0, windowNumber: 0, context: nil, characters: character,
        charactersIgnoringModifiers: character, isARepeat: false, keyCode: keyCode))
    return CloseShortcut.matches(event)
  }
}
