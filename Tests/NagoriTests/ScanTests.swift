import Foundation
import Testing

@testable import Nagori

struct ScanTests: Sendable {
  private var manager: FileManager { .default }
  private let root = FileManager.default.temporaryDirectory.resolvingSymlinksInPath().appending(
    path: UUID().uuidString)
  private var app: URL { root.appending(path: "Sample.app") }
  private var cache: URL { root.appending(path: "Caches/org.example.Sample") }

  private func fixture(id: String = "org.example.Sample") throws {
    let contents = app.appending(path: "Contents")
    let bin = contents.appending(path: "MacOS/Sample")
    try manager.createDirectory(
      at: bin.deletingLastPathComponent(), withIntermediateDirectories: true)
    try manager.createDirectory(at: cache, withIntermediateDirectories: true)
    try Data("test".utf8).write(to: cache.appending(path: "file"))
    try Data("#!/bin/sh".utf8).write(to: bin)
    try manager.setAttributes([.posixPermissions: 0o755], ofItemAtPath: bin.path)
    let info = [
      "CFBundleIdentifier": id, "CFBundleExecutable": "Sample", "CFBundlePackageType": "APPL",
    ]
    try PropertyListEncoder().encode(info).write(to: contents.appending(path: "Info.plist"))
  }

  @Test func exactMatchesOnly() async throws {
    defer { try? manager.removeItem(at: root) }
    try fixture()
    try manager.createDirectory(
      at: root.appending(path: "Caches/org.example.SampleBeta"), withIntermediateDirectories: true)
    try manager.createSymbolicLink(
      at: root.appending(path: "Logs"), withDestinationURL: root.appending(path: "Caches"))
    try manager.createSymbolicLink(at: cache.appending(path: "link"), withDestinationURL: app)
    let scan = try Scan(app, library: root)
    #expect(scan.items.map(\.category) == ["Application", "Caches"])
    let item = try #require(scan.items.last)
    #expect(try await item.measure() == 4)
  }

  @Test(arguments: ["com.apple.Test", "../escape", "org.example/bad", "single"])
  func rejectsInvalidIDs(id: String) throws {
    defer { try? manager.removeItem(at: root) }
    try fixture(id: id)
    #expect(throws: Scan.Failure.invalid) { try Scan(app, library: root) }
  }

  @Test func rejectsLinks() throws {
    defer { try? manager.removeItem(at: root) }
    try fixture()
    let link = root.appending(path: "Link.app")
    try manager.createSymbolicLink(at: link, withDestinationURL: app)
    #expect(throws: Scan.Failure.invalid) { try Scan(link, library: root) }
  }

  @Test func rejectsReplacedFilesBeforeMovingApp() async throws {
    defer { try? manager.removeItem(at: root) }
    try fixture()
    let scan = try Scan(app, library: root)
    try manager.moveItem(at: cache, to: root.appending(path: "old"))
    try manager.createDirectory(at: cache, withIntermediateDirectories: true)
    await #expect(throws: Scan.Failure.changed) {
      try await scan.trash(Set(scan.items.map(\.url))) { _ in Issue.record("Unexpected move") }
    }
  }

  @Test func movesOnlySelection() async throws {
    defer { try? manager.removeItem(at: root) }
    try fixture()
    let scan = try Scan(app, library: root)
    let errors = try await scan.trash([scan.app.url]) { url in
      try manager.moveItem(at: url, to: root.appending(path: "moved"))
    }
    #expect(errors.isEmpty)
    #expect(manager.fileExists(atPath: cache.path))
    #expect(!manager.fileExists(atPath: app.path))
  }

  @Test func stopsOnAppFailure() async throws {
    defer { try? manager.removeItem(at: root) }
    try fixture()
    let scan = try Scan(app, library: root)
    await #expect(throws: CocoaError.self) {
      try await scan.trash(Set(scan.items.map(\.url))) { url in
        #expect(url == scan.app.url)
        throw CocoaError(.fileWriteNoPermission)
      }
    }
  }

  @Test func reportsPartialFailure() async throws {
    defer { try? manager.removeItem(at: root) }
    try fixture()
    let scan = try Scan(app, library: root)
    let failures = try await scan.trash(Set(scan.items.map(\.url))) { url in
      guard url == scan.app.url else { throw CocoaError(.fileWriteNoPermission) }
      try manager.moveItem(at: url, to: root.appending(path: "moved"))
    }
    #expect(failures.count == 1)
    #expect(manager.fileExists(atPath: cache.path))
  }

  @Test func rejectsChangedIdentifier() async throws {
    defer { try? manager.removeItem(at: root) }
    try fixture()
    let scan = try Scan(app, library: root)
    try fixture(id: "org.example.Other")
    await #expect(throws: Scan.Failure.changed) {
      try await scan.trash([scan.app.url]) { _ in Issue.record("Unexpected move") }
    }
  }

  @Test func leftoverCleanupExcludesApp() async throws {
    defer { try? manager.removeItem(at: root) }
    try fixture()
    let scan = try Scan(app, leftoversOnly: true, library: root)
    #expect(scan.items.map(\.category) == ["Caches"])
    await #expect(throws: Scan.Failure.changed) {
      try await scan.trash([scan.app.id]) { _ in Issue.record("Unexpected app move") }
    }
    let errors = try await scan.trash(Set(scan.items.map(\.url))) { url in
      try manager.moveItem(at: url, to: root.appending(path: "moved"))
    }
    #expect(errors.isEmpty)
    #expect(manager.fileExists(atPath: app.path))
    #expect(!manager.fileExists(atPath: cache.path))
  }

  @Test func putBackPreventsCleanup() async throws {
    defer { try? manager.removeItem(at: root) }
    try fixture()
    let scan = try Scan(app, leftoversOnly: true, library: root)
    try manager.moveItem(at: app, to: root.appending(path: "restored.app"))
    await #expect(throws: Scan.Failure.invalid) {
      try await scan.trash(Set(scan.items.map(\.url))) { _ in Issue.record("Unexpected move") }
    }
  }

  @MainActor @Test func watchDirectoryChanges() async throws {
    defer { try? manager.removeItem(at: root) }
    try fixture()
    let trash = root.appending(path: "Trash")
    try manager.createDirectory(at: trash, withIntermediateDirectories: false)
    try manager.copyItem(at: app, to: trash.appending(path: "Existing.app"))
    var arrivals = [Scan]()
    var departures = [String]()
    let watcher = TrashWatcher(
      directory: trash, onFailure: { Issue.record("Watch failed") },
      onDeparture: { departures.append($0) }, onArrival: { arrivals.append($0) })
    try await watcher.start()
    let moved = trash.appending(path: "Sample.app")
    try manager.moveItem(at: app, to: moved)
    for _ in 0..<50 where arrivals.isEmpty { try await Task.sleep(for: .milliseconds(50)) }
    #expect(arrivals.count == 1)
    #expect(arrivals.first?.leftoversOnly == true)
    #expect(arrivals.first?.app.url.lastPathComponent == "Sample.app")
    try manager.moveItem(at: moved, to: app)
    for _ in 0..<50 where departures.isEmpty { try await Task.sleep(for: .milliseconds(50)) }
    await watcher.stop()
    #expect(departures.count == 1)
    #expect(departures.first == arrivals.first?.app.identity)
    #expect(arrivals.count == 1)
  }
}
