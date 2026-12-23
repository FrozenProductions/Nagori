import AppKit
import Testing

@testable import Nagori

struct LoginItemTests {
  @Test func normalOpenShowsMainWindow() {
    #expect(!LoginItem.isLoginLaunch(nil))
    #expect(!LoginItem.isLoginLaunch(openEvent()))
  }

  @Test func loginOpensInBackground() {
    let event = openEvent()
    event.setParam(
      NSAppleEventDescriptor(enumCode: keyAELaunchedAsLogInItem), forKeyword: keyAEPropData)
    #expect(LoginItem.isLoginLaunch(event))
  }

  private func openEvent() -> NSAppleEventDescriptor {
    NSAppleEventDescriptor(
      eventClass: kCoreEventClass, eventID: kAEOpenApplication, targetDescriptor: nil,
      returnID: AEReturnID(kAutoGenerateReturnID), transactionID: AETransactionID(kAnyTransactionID)
    )
  }
}
