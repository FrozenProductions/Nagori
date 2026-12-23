import SwiftUI
import UniformTypeIdentifiers

struct CleanerView: View {
  let monitor: Monitor
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @State private var showAccess = false
  @State private var target: URL?
  @State private var scan: Scan?
  @State private var isHovering = false
  @State private var isBrowsing = false
  @State private var isRemoving = false
  @State private var message: String?
  @State private var didFinish = false

  var body: some View {
    ZStack {
      if let scan {
        ReviewView(
          scan: scan, isRemoving: $isRemoving, onBack: reset, onFinish: finish,
          beforeRemoval: { monitor.suppress(scan.app.identity) }
        )
        .transition(reduceMotion ? .opacity : .move(edge: .trailing).combined(with: .opacity))
      } else if target != nil {
        ProgressView("Finding files…")
      } else {
        VStack(spacing: 14) {
          Spacer()
          Image(systemName: didFinish ? "checkmark.circle" : "arrow.down.app")
            .font(.system(size: 46, weight: .light))
            .foregroundStyle(isHovering ? AnyShapeStyle(.tint) : AnyShapeStyle(.secondary))
            .scaleEffect(isHovering && !reduceMotion ? 1.12 : 1)
            .contentTransition(.symbolEffect(.replace))
            .accessibilityHidden(true)
          Text(didFinish ? "Moved to Trash" : isHovering ? "Release to review" : "Drop an app here")
            .font(.title2.weight(.semibold))
          HStack(spacing: 10) {
            Button("Choose App…", action: choose).keyboardShortcut("o")
            Button("Applications", systemImage: "square.grid.2x2") { isBrowsing = true }
              .keyboardShortcut("l")
          }
          .buttonStyle(.glass)
          .controlSize(.large)
          .padding(.top, 6)
          Spacer()
          if monitor.unavailable {
            Button("Enable Trash monitoring…", systemImage: "exclamationmark.circle") {
              showAccess = true
            }.buttonStyle(.plain).foregroundStyle(.secondary)
          }
        }
        .padding(22)
      }
    }
    .frame(minWidth: 420, maxWidth: .infinity, minHeight: 320, maxHeight: .infinity)
    .background { WindowGlass().ignoresSafeArea().allowsHitTesting(false) }
    .contentShape(.rect)
    .alert("Trash access needed", isPresented: $showAccess) {
      Button("Open Settings") { monitor.openPrivacy() }
      Button("Retry") { monitor.start() }
      Button("Cancel", role: .cancel) {}
    } message: {
      Text(
        "macOS blocked access to Trash. Add Nagori to Full Disk Access in System Settings, then quit and reopen Nagori. Manual cleanup works without this permission."
      )
    }
    .animation(reduceMotion ? nil : .snappy, value: scan?.app.id)
    .animation(reduceMotion ? nil : .smooth, value: isHovering)
    .dropDestination(for: URL.self) { urls, _ in
      guard target == nil, !isBrowsing, urls.count == 1, let url = urls.first else { return false }
      target = url
      return true
    } isTargeted: {
      isHovering = $0
    }
    .sheet(isPresented: $isBrowsing) {
      AppBrowser { url in
        isBrowsing = false
        target = url
      }
    }
    .task(id: target) { await load() }
    .alert(
      "Nagori", isPresented: Binding(get: { message != nil }, set: { if !$0 { message = nil } })
    ) {
      Button("OK") { message = nil }
    } message: {
      Text(message ?? "")
    }
  }

  private func choose() {
    let panel = NSOpenPanel()
    panel.directoryURL = URL(filePath: "/Applications")
    panel.allowedContentTypes = [.applicationBundle]
    panel.prompt = "Review"
    if panel.runModal() == .OK { target = panel.url }
  }

  private func load() async {
    guard let target else { return }
    didFinish = false
    do {
      let result = try await Scan.discover(target)
      guard !Task.isCancelled else { return }
      scan = result
    } catch {
      guard !Task.isCancelled else { return }
      message = error.localizedDescription
      reset()
    }
  }

  private func reset() {
    target = nil
    scan = nil
  }

  private func finish(_ result: Result<[String], Error>) {
    isRemoving = false
    switch result {
    case .success(let errors):
      reset()
      didFinish = true
      if !errors.isEmpty {
        message =
          "The app moved to Trash. These files could not be moved:\n"
          + errors.joined(separator: "\n")
      }
    case .failure(let error):
      if let scan { monitor.allow(scan.app.identity) }
      message = error.localizedDescription
    }
  }
}
