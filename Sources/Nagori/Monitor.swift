import SwiftUI

@MainActor @Observable
final class Monitor {
  var unavailable = false
  private var watches = [URL: TrashWatcher]()
  private var ignored = Set<String>()
  private var windows = [String: NagoriPanel]()
  private let homeTrash = FileManager.default.homeDirectoryForCurrentUser.appending(path: ".Trash")

  func start() {
    watch(homeTrash)
    for volume in FileManager.default.mountedVolumeURLs(
      includingResourceValuesForKeys: [.volumeIsLocalKey], options: .skipHiddenVolumes) ?? []
    {
      mount(volume)
    }
  }

  func mount(_ volume: URL) {
    guard volume.path.hasPrefix("/Volumes/"),
      (try? volume.resourceValues(forKeys: [.volumeIsLocalKey]).volumeIsLocal) == true
    else { return }
    watch(volume.appending(path: ".Trashes/\(getuid())"))
  }

  func unmount(_ volume: URL) {
    let watcher = watches.removeValue(forKey: volume.appending(path: ".Trashes/\(getuid())"))
    Task { await watcher?.stop() }
  }

  private func watch(_ url: URL) {
    guard watches[url] == nil else { return }
    let watcher = TrashWatcher(
      directory: url,
      onFailure: { [weak self] in
        self?.failed(url)
      },
      onDeparture: { [weak self] id in
        self?.windows[id]?.close()
      },
      onArrival: { [weak self] scan in self?.present(scan) }
    )
    watches[url] = watcher
    Task {
      do {
        try await watcher.start()
        if url == homeTrash { unavailable = false }
      } catch { failed(url) }
    }
  }

  private func failed(_ url: URL) {
    watches[url] = nil
    if url == homeTrash { unavailable = true }
  }

  func allow(_ id: String) { ignored.remove(id) }

  func suppress(_ id: String) {
    ignored.insert(id)
    Task {
      try? await Task.sleep(for: .seconds(10))
      ignored.remove(id)
    }
  }

  private func present(_ scan: Scan) {
    let id = scan.app.identity
    guard ignored.remove(id) == nil, windows[id] == nil else { return }
    let window = NagoriPanel(
      purpose: .cleanup,
      size: NSSize(
        width: scan.items.isEmpty ? 370 : 470, height: scan.items.isEmpty ? 230 : 390))
    window.title = "Clean up \(scan.app.url.deletingPathExtension().lastPathComponent)"
    window.minSize =
      scan.items.isEmpty ? NSSize(width: 350, height: 220) : NSSize(width: 440, height: 340)
    window.contentView = NSHostingView(
      rootView: CleanupView(scan: scan) { [weak window] in window?.close() })
    window.onClose = { [weak self] in self?.windows[id] = nil }
    windows[id] = window
    NagoriWindows.shared.show(window)
  }

  func openPrivacy() {
    if let url = URL(
      string: "x-apple.systempreferences:com.apple.preference.security?Privacy_AllFiles")
    {
      NSWorkspace.shared.open(url)
    }
  }
}
