import Foundation
import Testing
@testable import SolaSlideshow

/// One image that never arrives must not hold up the copies of everything after it.
struct TimeoutTests {
    @Test func fastWorkReturnsItsResult() async throws {
        let value = try await Timeout.run(.seconds(5)) { 42 }
        #expect(value == 42)
    }

    @Test func errorsOfTheWorkComeThrough() async {
        await #expect(throws: ImageError.unreadable) {
            try await Timeout.run(.seconds(5)) { () async throws -> Int in throw ImageError.unreadable }
        }
    }

    /// Work that ignores cancellation, like a read that is already under way: the timeout
    /// still returns on time instead of waiting for it.
    @Test func givesUpOnWorkThatIgnoresCancellation() async {
        let start = ContinuousClock.now
        await #expect(throws: ImageError.timedOut) {
            try await Timeout.run(.milliseconds(100)) {
                await withCheckedContinuation { (c: CheckedContinuation<Int, Never>) in
                    DispatchQueue.global().asyncAfter(deadline: .now() + 3) { c.resume(returning: 1) }
                }
            }
        }
        #expect(ContinuousClock.now - start < .seconds(2))
    }
}
