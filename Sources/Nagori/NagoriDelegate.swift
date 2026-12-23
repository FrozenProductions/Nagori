import AppKit

@MainActor
final class NagoriDelegate: NSObject, NSApplicationDelegate {
  let monitor = Monitor()

  func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows _: Bool) -> Bool {
    NagoriWindows.shared.openMain(monitor: monitor)
    return false
  }

  func applicationDidFinishLaunching(_ notification: Notification) {
    let loginLaunch = LoginItem.isLoginLaunch(NSAppleEventManager.shared().currentAppleEvent)
    if loginLaunch || CommandLine.arguments.contains("--background") {
      NSApp.setActivationPolicy(.accessory)
    } else {
      NagoriWindows.shared.openMain(monitor: monitor)
    }
    monitor.start()
    LoginItem.registerIfNeeded()
    let center = NSWorkspace.shared.notificationCenter
    center.addObserver(
      self, selector: #selector(volumeChanged), name: NSWorkspace.didMountNotification, object: nil)
    center.addObserver(
      self, selector: #selector(volumeChanged), name: NSWorkspace.didUnmountNotification,
      object: nil)
  }

  @objc private func volumeChanged(_ notification: Notification) {
    guard let volume = notification.userInfo?[NSWorkspace.volumeURLUserInfoKey] as? URL else {
      return
    }
    if notification.name == NSWorkspace.didMountNotification {
      monitor.mount(volume)
    } else {
      monitor.unmount(volume)
    }
  }

  func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }
}
