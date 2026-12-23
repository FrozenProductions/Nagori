import SwiftUI

struct WindowGlass: NSViewRepresentable {
  func makeNSView(context: Context) -> NSGlassEffectView {
    let surface = NSGlassEffectView()
    surface.style = .regular
    surface.cornerRadius = 26
    return surface
  }

  func updateNSView(_ surface: NSGlassEffectView, context: Context) {}
}
