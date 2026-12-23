import SwiftUI

@MainActor
final class NagoriWindows: NSObject {
  static let shared = NagoriWindows()
  private var main: NagoriPanel?
  private var openWindows = Set<ObjectIdentifier>()

  func openMain(monitor: Monitor) {
    if let main {
      NSApp.activate()
      main.makeKeyAndOrderFront(nil)
      return
    }
    let panel = NagoriPanel(purpose: .main, size: NSSize(width: 460, height: 360))
    panel.title = "Nagori"
    panel.minSize = NSSize(width: 420, height: 320)
    panel.contentView = NSHostingView(rootView: CleanerView(monitor: monitor))
    main = panel
    show(panel)
  }

  func show(_ panel: NagoriPanel) {
    guard openWindows.insert(ObjectIdentifier(panel)).inserted else { return }
    NotificationCenter.default.addObserver(
      self, selector: #selector(closing), name: NSWindow.willCloseNotification, object: panel)
    if NSApp.activationPolicy() != .regular {
      NSApp.setActivationPolicy(.regular)
    }
    panel.center()
    if panel === main { NSApp.activate() }
    panel.makeKeyAndOrderFront(nil)
  }

  @objc private func closing(_ note: Notification) {
    guard let window = note.object as? NagoriPanel else { return }
    NotificationCenter.default.removeObserver(
      self, name: NSWindow.willCloseNotification, object: window)
    window.onClose?()
    window.onClose = nil
    if window === main { main = nil }
    openWindows.remove(ObjectIdentifier(window))
    Task { @MainActor in
      if openWindows.isEmpty { NSApp.setActivationPolicy(.accessory) }
    }
  }
}
