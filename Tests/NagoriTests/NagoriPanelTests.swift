import AppKit
import Testing

@testable import Nagori

@MainActor
struct NagoriPanelTests {
  @Test func cleanupCanTakeKeyboardFocusWithoutActivation() {
    _ = NSApplication.shared
    let panel = NagoriPanel(purpose: .cleanup, size: NSSize(width: 470, height: 390))
    defer { panel.close() }
    #expect(panel.styleMask.contains(.nonactivatingPanel))
    #expect(panel.canBecomeKey)
    #expect(!panel.becomesKeyOnlyIfNeeded)
    #expect(!panel.hidesOnDeactivate)
  }

  @Test func directKeyEventClosesCleanup() async throws {
    _ = NSApplication.shared
    let panel = NagoriPanel(purpose: .cleanup, size: NSSize(width: 470, height: 390))
    try await expectClose(of: panel) {
      panel.sendEvent(try commandW(for: panel))
    }
  }

  @Test func keyEquivalentClosesMain() async throws {
    _ = NSApplication.shared
    let panel = NagoriPanel(purpose: .main, size: NSSize(width: 460, height: 360))
    try await expectClose(of: panel) {
      let event = try commandW(for: panel)
      #expect(panel.performKeyEquivalent(with: event))
    }
  }

  private func expectClose(of panel: NagoriPanel, action: () throws -> Void) async throws {
    try await confirmation("Panel closed once") { closed in
      let center = NotificationCenter.default
      let observer = center.addObserver(
        forName: NSWindow.willCloseNotification,
        object: panel, queue: nil
      ) { _ in closed() }
      defer { center.removeObserver(observer) }
      try action()
    }
  }

  private func commandW(for panel: NagoriPanel) throws -> NSEvent {
    try #require(
      NSEvent.keyEvent(
        with: .keyDown, location: .zero, modifierFlags: .command,
        timestamp: 0, windowNumber: panel.windowNumber, context: nil,
        characters: "w", charactersIgnoringModifiers: "w", isARepeat: false, keyCode: 13))
  }
}
