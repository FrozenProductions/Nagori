import SwiftUI

struct AppBrowser: View {
  let onSelect: (URL) -> Void
  @Environment(\.dismiss) private var dismiss
  @State private var apps: [URL] = []
  @State private var query = ""

  var body: some View {
    VStack {
      HStack {
        Text("Applications").font(.title2.bold())
        Spacer()
        Button("Cancel") { dismiss() }.keyboardShortcut(.cancelAction)
      }
      TextField("Search applications", text: $query).textFieldStyle(.roundedBorder)
      let results = apps.filter {
        query.isEmpty || $0.lastPathComponent.localizedStandardContains(query)
      }
      List(results, id: \.self) { url in
        Button {
          onSelect(url)
        } label: {
          HStack {
            Image(nsImage: NSWorkspace.shared.icon(forFile: url.path))
              .resizable().frame(width: 32, height: 32)
            Text(url.deletingPathExtension().lastPathComponent)
            Spacer()
            Image(systemName: "chevron.right").foregroundStyle(.tertiary)
          }.contentShape(.rect)
        }.buttonStyle(.plain).help(url.path)
      }
      .listStyle(.plain)
      .overlay { if results.isEmpty { ContentUnavailableView.search(text: query) } }
    }
    .padding(20).frame(width: 410, height: 420)
    .task { apps = await Scan.applications() }
  }
}
