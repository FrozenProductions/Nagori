import SwiftUI

@main
struct NagoriApp: App {
  @NSApplicationDelegateAdaptor(NagoriDelegate.self) private var delegate

  var body: some Scene {
    // AppKit owns both panels. Keep SwiftUI's standard app commands without a status item.
    Settings { EmptyView() }
      .commands { CommandGroup(replacing: .appSettings) {} }
  }
}
