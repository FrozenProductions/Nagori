import SwiftUI

struct ReviewView: View {
  let scan: Scan
  @Binding var isRemoving: Bool
  let onBack: () -> Void
  let onFinish: (Result<[String], Error>) -> Void
  let beforeRemoval: () -> Void
  @State private var selected: Set<URL>
  @State private var sizes: [URL: Int64] = [:]
  @State private var unknown = Set<URL>()
  @State private var confirm = false

  init(
    scan: Scan, isRemoving: Binding<Bool>, onBack: @escaping () -> Void,
    onFinish: @escaping (Result<[String], Error>) -> Void,
    beforeRemoval: @escaping () -> Void = {}
  ) {
    self.scan = scan
    _isRemoving = isRemoving
    self.onBack = onBack
    self.onFinish = onFinish
    self.beforeRemoval = beforeRemoval
    _selected = State(initialValue: Set(scan.related.map(\.id)))
  }

  private var name: String { scan.app.url.deletingPathExtension().lastPathComponent }
  private var selection: Set<URL> { scan.leftoversOnly ? selected : selected.union([scan.app.url]) }
  private var total: String {
    guard selection.isDisjoint(with: unknown) else { return "Size unavailable" }
    guard selection.isSubset(of: sizes.keys) else { return "Calculating…" }
    return selection.compactMap { sizes[$0] }.reduce(0, +).formatted(.byteCount(style: .file))
  }

  var body: some View {
    VStack(spacing: 14) {
      HStack {
        if !scan.leftoversOnly {
          Button("Back", systemImage: "chevron.left", action: onBack)
            .labelStyle(.iconOnly).buttonStyle(.glass).controlSize(.large)
            .keyboardShortcut(.cancelAction)
        }
        Image(nsImage: NSWorkspace.shared.icon(forFile: scan.app.url.path))
          .resizable().frame(width: 50, height: 50)
        VStack(alignment: .leading) {
          Text(name).font(.title2.bold())
          Text(scan.bundleID).foregroundStyle(.secondary).textSelection(.enabled)
        }.lineLimit(1)
        Spacer(minLength: scan.leftoversOnly ? 0 : 24)
      }
      HStack {
        Text(scan.leftoversOnly ? "App in Trash · Remaining files" : "Review files").font(.headline)
        Spacer()
        if !scan.related.isEmpty {
          let allSelected = selected.count == scan.related.count
          Button(allSelected ? "Deselect All" : "Select All") {
            selected = allSelected ? [] : Set(scan.related.map(\.id))
          }.buttonStyle(.link)
        }
      }
      ScrollView {
        VStack(spacing: 0) {
          ForEach(scan.items) { item in
            let isApp = item.id == scan.app.id
            HStack(spacing: 10) {
              Toggle(item.category, isOn: isApp ? .constant(true) : $selected[contains: item.id])
                .labelsHidden().disabled(isApp)
              VStack(alignment: .leading, spacing: 3) {
                Text(item.category).fontWeight(.medium)
                Text(item.url.path(percentEncoded: false))
                  .font(.caption).foregroundStyle(.secondary)
                  .lineLimit(1).truncationMode(.middle).help(item.url.path)
              }
              Spacer()
              Text(
                sizes[item.id]?.formatted(.byteCount(style: .file))
                  ?? (unknown.contains(item.id) ? "—" : "…")
              )
              .monospacedDigit().fixedSize()
              Button("Reveal in Finder", systemImage: "magnifyingglass") {
                NSWorkspace.shared.activateFileViewerSelecting([item.url])
              }.labelStyle(.iconOnly).buttonStyle(.borderless).help("Reveal in Finder")
            }
            .padding(12)
            .task { await measure(item) }
            if item.id != scan.items.last?.id { Divider().padding(.leading, 36) }
          }
          if scan.related.isEmpty {
            Divider()
            Text("No matching files found in accessible Library folders.")
              .foregroundStyle(.secondary).padding()
          }
        }
      }
      .background(.regularMaterial, in: .rect(cornerRadius: 16))
      HStack {
        VStack(alignment: .leading) {
          Text(total).font(.headline).contentTransition(.numericText())
          Text("\(selection.count) selected").foregroundStyle(.secondary)
        }
        Spacer()
        if scan.leftoversOnly {
          Button("Keep Files", action: onBack).keyboardShortcut(.cancelAction).buttonStyle(.glass)
            .controlSize(.large)
        }
        if isRemoving { ProgressView().controlSize(.small) }
        Button("Move to Trash", systemImage: "trash") { confirm = true }
          .buttonStyle(.glassProminent).tint(.red).controlSize(.large).disabled(selection.isEmpty)
      }
    }
    .padding(20)
    .disabled(isRemoving)
    .alert(
      scan.leftoversOnly ? "Move selected files to Trash?" : "Move \(name) to Trash?",
      isPresented: $confirm
    ) {
      Button("Cancel", role: .cancel) {}
      Button("Move to Trash", role: .destructive, action: remove)
    } message: {
      Text(
        "This includes \(selected.count) related items. They may contain personal data or be shared with other copies of this app."
      )
    }
  }

  private func measure(_ item: Item) async {
    do {
      if let bytes = try await item.measure() {
        sizes[item.id] = bytes
      } else {
        unknown.insert(item.id)
      }
    } catch { unknown.insert(item.id) }
  }

  private func remove() {
    beforeRemoval()
    isRemoving = true
    Task {
      do { onFinish(.success(try await scan.trash(selection))) } catch { onFinish(.failure(error)) }
    }
  }
}

extension Set where Element == URL {
  fileprivate subscript(contains url: URL) -> Bool {
    get { contains(url) }
    set {
      if newValue { insert(url) } else { remove(url) }
    }
  }
}
