import AppKit

final class NagoriPanel: NSPanel {
  enum Purpose {
    case main, cleanup
  }

  var onClose: (() -> Void)?

  override var canBecomeKey: Bool { true }
  override var canBecomeMain: Bool { !styleMask.contains(.nonactivatingPanel) }

  init(purpose: Purpose, size: NSSize) {
    var style: NSWindow.StyleMask = [.borderless, .closable, .resizable]
    // Set this at creation so WindowServer lets the panel take keyboard focus
    // even while Finder remains the active application.
    if purpose == .cleanup { style.insert(.nonactivatingPanel) }
    super.init(
      contentRect: NSRect(origin: .zero, size: size), styleMask: style,
      backing: .buffered, defer: false)
    becomesKeyOnlyIfNeeded = false
    isReleasedWhenClosed = false
    hasShadow = false
    isOpaque = false
    backgroundColor = .clear
    isMovableByWindowBackground = true
    level = .floating
    hidesOnDeactivate = false
    canHide = false
    collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
  }

  override func performKeyEquivalent(with event: NSEvent) -> Bool {
    handleClose(event) || super.performKeyEquivalent(with: event)
  }

  override func sendEvent(_ event: NSEvent) {
    // In a nonactivating panel a command can arrive directly as a key event.
    if event.type == .keyDown && handleClose(event) { return }
    super.sendEvent(event)
  }

  override func performClose(_ sender: Any?) {
    guard attachedSheet == nil, NSApp.modalWindow == nil else { return }
    close()
  }

  private func handleClose(_ event: NSEvent) -> Bool {
    guard CloseShortcut.matches(event), attachedSheet == nil, NSApp.modalWindow == nil else {
      return false
    }
    if !event.isARepeat { performClose(nil) }
    return true
  }
}
