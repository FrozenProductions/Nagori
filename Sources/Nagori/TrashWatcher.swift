import Foundation

// Keep directory enumeration and bundle reads off the UI thread.
actor TrashWatcher {
  private let directory: URL
  private let onArrival: @MainActor @Sendable (Scan) -> Void
  private let onDeparture: @MainActor @Sendable (String) -> Void
  private let onFailure: @MainActor @Sendable () -> Void
  private var source: DispatchSourceFileSystemObject?
  private var previous = Set<String>()
  private var refresh: Task<Void, Never>?

  init(
    directory: URL, onFailure: @escaping @MainActor @Sendable () -> Void,
    onDeparture: @escaping @MainActor @Sendable (String) -> Void,
    onArrival: @escaping @MainActor @Sendable (Scan) -> Void
  ) {
    self.directory = directory
    self.onDeparture = onDeparture
    self.onFailure = onFailure
    self.onArrival = onArrival
  }

  func start() throws {
    stop()
    let fd = open(directory.path, O_EVTONLY | O_DIRECTORY | O_NOFOLLOW)
    guard fd >= 0 else { throw POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO) }
    let watch = DispatchSource.makeFileSystemObjectSource(
      fileDescriptor: fd, eventMask: [.write, .rename, .delete, .revoke],
      queue: .global(qos: .utility))
    watch.setCancelHandler { close(fd) }
    watch.setEventHandler { [weak self] in
      let invalid = !watch.data.intersection([.delete, .rename, .revoke]).isEmpty
      Task { await self?.schedule(invalid: invalid) }
    }
    source = watch
    watch.resume()
    do {
      previous = Set(try applications().map(\.identity))
    } catch {
      stop()
      throw error
    }
  }

  func stop() {
    refresh?.cancel()
    refresh = nil
    source?.cancel()
    source = nil
  }

  private func schedule(invalid: Bool) {
    guard source != nil else { return }
    refresh?.cancel()
    refresh = Task {
      do {
        try await Task.sleep(for: .milliseconds(200))
        if invalid { try start() } else { try await update() }
      } catch is CancellationError {
        return
      } catch {
        stop()
        await onFailure()
      }
    }
  }

  private func applications() throws -> [Item] {
    try FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)
      .compactMap { url in
        guard url.pathExtension.lowercased() == "app" else { return nil }
        return Item(url, category: "Application")
      }
  }

  private func update() async throws {
    let apps = try applications()
    let newApps = apps.filter { !previous.contains($0.identity) }
    let current = Set(apps.map(\.identity))
    let removed = previous.subtracting(current)
    previous = current
    for id in removed { await onDeparture(id) }
    for app in newApps {
      guard let scan = try? Scan(app.url, leftoversOnly: true),
        scan.app.identity == app.identity
      else { continue }
      await onArrival(scan)
    }
  }
}
