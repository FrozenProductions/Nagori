import AppKit
import ServiceManagement

enum LoginItem {
  private static let registeredKey = "didRegisterLoginItem"

  static func isLoginLaunch(_ event: NSAppleEventDescriptor?) -> Bool {
    guard let event, event.eventID == kAEOpenApplication else { return false }
    return event.paramDescriptor(forKeyword: keyAELaunchedAsLogInItem) != nil
      || event.paramDescriptor(forKeyword: keyAEPropData)?.enumCodeValue == keyAELaunchedAsLogInItem
  }

  static func registerIfNeeded() {
    guard Bundle.main.bundleURL.pathExtension == "app",
      !UserDefaults.standard.bool(forKey: registeredKey)
    else { return }

    let service = SMAppService.mainApp
    do {
      let status = service.status
      if status != .enabled && status != .requiresApproval { try service.register() }
      let result = service.status
      switch result {
      case .enabled, .requiresApproval:
        NSLog(
          result == .enabled ? "Nagori login item enabled" : "Nagori login item requires approval")
        // Respect subsequent changes made in System Settings.
        UserDefaults.standard.set(true, forKey: registeredKey)
      default:
        NSLog("Nagori login item unavailable (status %ld)", result.rawValue)
      }
    } catch {
      NSLog("Unable to register Nagori at login: %@", error.localizedDescription)
    }
  }
}
