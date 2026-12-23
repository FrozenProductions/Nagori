import AppKit

struct Scan: Sendable {
  private let library: URL
  let bundleID: String
  let app: Item
  let items: [Item]
  let leftoversOnly: Bool
  var related: [Item] { items.filter { $0.id != app.id } }

  enum Failure: LocalizedError {
    case invalid, changed, running
    var errorDescription: String? {
      switch self {
      case .invalid:
        "Choose an unpacked, non-Apple Mac app outside system folders. Links, nested apps and Nagori are excluded."
      case .changed: "The files changed since the scan. Review them again."
      case .running: "Quit the application before moving its files to Trash."
      }
    }
  }

  init(
    _ url: URL, leftoversOnly: Bool = false,
    library: URL = FileManager.default.homeDirectoryForCurrentUser.appending(path: "Library")
  ) throws {
    guard url.isFileURL, url.pathExtension.lowercased() == "app",
      let app = Item(url, category: "Application"),
      !app.url.path.lowercased().hasPrefix("/system/"),
      !app.url.path.lowercased().hasPrefix("/library/"),
      !app.url.deletingLastPathComponent().path.lowercased().contains(".app/"),
      app.url.deletingLastPathComponent().pathExtension.lowercased() != "app",
      let data = try? Data(contentsOf: app.url.appending(path: "Contents/Info.plist")),
      let info = try? PropertyListDecoder().decode(AppInfo.self, from: data),
      info.packageType == "APPL",
      !info.executable.isEmpty, !info.executable.contains("/"),
      info.executable != ".", info.executable != "..",
      FileManager.default.isExecutableFile(
        atPath: app.url.appending(path: "Contents/MacOS").appending(path: info.executable)
          .path)
    else { throw Failure.invalid }
    let id = info.identifier
    guard id != Bundle.main.bundleIdentifier, id.lowercased() != "com.apple",
      !id.lowercased().hasPrefix("com.apple."),
      id.wholeMatch(of: /[A-Za-z0-9_-]+(?:\.[A-Za-z0-9_-]+)+/) != nil
    else { throw Failure.invalid }
    self.leftoversOnly = leftoversOnly
    self.library = library
    bundleID = id
    self.app = app
    let paths = [
      ("Preferences", "\(id).plist"), ("Caches", id),
      ("Application Support", id), ("Logs", id),
      ("Saved Application State", "\(id).savedState"),
      ("HTTPStorages", id), ("HTTPStorages", "\(id).binarycookies"),
      ("WebKit", id), ("Cookies", "\(id).binarycookies"),
      ("Containers", id), ("Application Scripts", id),
    ]
    items =
      (leftoversOnly ? [] : [app])
      + paths.compactMap { folder, name in
        Item(library.appending(path: folder).appending(path: name), category: folder)
      }
  }

  @concurrent static func discover(_ url: URL) async throws -> Scan {
    try Scan(url)
  }

  @concurrent func trash(
    _ selection: Set<URL>,
    move: @Sendable (URL) throws -> Void = {
      try FileManager.default.trashItem(at: $0, resultingItemURL: nil)
    }
  ) async throws -> [String] {
    let current = try Scan(app.url, leftoversOnly: leftoversOnly, library: library)
    guard current.bundleID == bundleID, current.app.identity == app.identity,
      !selection.isEmpty, leftoversOnly || selection.contains(app.url),
      selection.isSubset(of: items.map(\.url))
    else {
      throw Failure.changed
    }
    let chosen = items.filter { selection.contains($0.url) }
    for item in chosen {
      guard current.items.contains(where: { $0.url == item.url && $0.identity == item.identity })
      else { throw Failure.changed }
    }
    guard NSRunningApplication.runningApplications(withBundleIdentifier: bundleID).isEmpty
    else { throw Failure.running }
    var errors = [String]()
    for item in chosen {
      do {
        guard Item(item.url, category: item.category)?.identity == item.identity
        else { throw Failure.changed }
        try move(item.url)
      } catch {
        if item.id == app.id { throw error }
        errors.append("\(item.url.path): \(error.localizedDescription)")
      }
    }
    return errors
  }

  @concurrent static func applications() async -> [URL] {
    let manager = FileManager.default
    let roots = manager.urls(for: .applicationDirectory, in: [.localDomainMask, .userDomainMask])
    return roots.flatMap { root in
      (try? manager.contentsOfDirectory(
        at: root, includingPropertiesForKeys: nil, options: .skipsHiddenFiles)) ?? []
    }.filter { $0.pathExtension == "app" && $0 != Bundle.main.bundleURL }
      .sorted {
        $0.lastPathComponent.localizedStandardCompare($1.lastPathComponent) == .orderedAscending
      }
  }
}
