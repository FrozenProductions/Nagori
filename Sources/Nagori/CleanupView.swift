import SwiftUI

struct CleanupView: View {
  let scan: Scan
  let dismiss: () -> Void
  @State private var isRemoving = false
  @State private var message = ""
  @State private var failed = false
  @State private var partial = false

  var body: some View {
    Group {
      if scan.items.isEmpty {
        VStack(spacing: 10) {
          Image(nsImage: NSWorkspace.shared.icon(forFile: scan.app.url.path))
            .resizable().frame(width: 48, height: 48)
          Text("\(scan.app.url.deletingPathExtension().lastPathComponent) is in Trash")
            .font(.headline).lineLimit(1).truncationMode(.middle)
          Text("No related files found in accessible folders.")
            .foregroundStyle(.secondary)
          Button("Done", action: dismiss).buttonStyle(.glass)
            .keyboardShortcut(.defaultAction).padding(.top, 4)
        }
        .padding(20)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
      } else {
        ReviewView(scan: scan, isRemoving: $isRemoving, onBack: dismiss, onFinish: finish)
      }
    }
    .background { WindowGlass().ignoresSafeArea().allowsHitTesting(false) }
    .alert("Cleanup incomplete", isPresented: $failed) {
      Button("OK") { if partial { dismiss() } }
    } message: {
      Text(message)
    }
  }

  private func finish(_ result: Result<[String], Error>) {
    isRemoving = false
    switch result {
    case .success(let errors):
      if errors.isEmpty {
        dismiss()
        return
      }
      partial = true
      message = errors.joined(separator: "\n")
    case .failure(let error):
      message = error.localizedDescription
    }
    failed = true
  }
}
