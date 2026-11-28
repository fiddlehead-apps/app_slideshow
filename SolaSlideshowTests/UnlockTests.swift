import Foundation
import LocalAuthentication
import Testing
@testable import SolaSlideshow

/// What a failed Face ID / Touch ID / passcode prompt means for the app.
struct UnlockTests {
    @Test func missingPasscodeIsUnavailable() {
        #expect(Unlock.outcome(for: LAError(.passcodeNotSet)) == .unavailable)
    }

    @Test(arguments: [LAError.Code.userCancel, .systemCancel, .appCancel, .authenticationFailed, .userFallback])
    func otherErrorsStaySilent(_ code: LAError.Code) {
        #expect(Unlock.outcome(for: LAError(code)) == .cancelled)
    }

    @Test func foreignErrorStaysSilent() {
        #expect(Unlock.outcome(for: CocoaError(.fileNoSuchFile)) == .cancelled)
    }
}
