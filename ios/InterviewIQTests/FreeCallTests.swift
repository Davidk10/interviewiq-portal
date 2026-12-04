import XCTest
@testable import InterviewIQ

final class FreeCallTests: XCTestCase {
    func testAllowanceDecodesAndCountsWhatIsLeft() throws {
        func allowance(used: Int) throws -> FreeCallAllowance {
            try JSONDecoder().decode(FreeCallAllowance.self, from: Data("{\"limit\":2,\"used\":\(used),\"member\":false}".utf8))
        }
        XCTAssertEqual(try allowance(used: 0).left, 2)
        XCTAssertEqual(try allowance(used: 2).left, 0)
        XCTAssertEqual(try allowance(used: 3).left, 0)
    }

    func testFreeCallsRingOnlyUSAndCanadaNumbers() {
        XCTAssertTrue(PhoneNumber.allowsFreeCall("+12125550123"))
        XCTAssertTrue(PhoneNumber.allowsFreeCall("+14165550123"))
        XCTAssertFalse(PhoneNumber.allowsFreeCall("+18765550123"))
        XCTAssertFalse(PhoneNumber.allowsFreeCall("+19005550123"))
        XCTAssertFalse(PhoneNumber.allowsFreeCall("+442079460958"))
        XCTAssertFalse(PhoneNumber.allowsFreeCall("+11125550123"))
    }

    func testPopUpWording() {
        let fresh = FreeCallAllowance(limit: 2, used: 0, member: false)
        let one = FreeCallAllowance(limit: 2, used: 1, member: false)
        XCTAssertEqual(FreeCallOffer.join(scheduling: false).title(for: fresh), "Get 2 free practice calls")
        XCTAssertEqual(FreeCallOffer.join(scheduling: false).actionLabel(for: fresh), "Sign Up Free & Call Me")
        XCTAssertEqual(FreeCallOffer.join(scheduling: true).actionLabel(for: one), "Pick a Time")
        XCTAssertEqual(FreeCallOffer.usedUp.actionLabel(for: nil), "See Membership")
    }

    func testRefusalsAreShownInPlainWords() {
        struct Marker: Error, CustomStringConvertible { let description: String }
        let used = Marker(description: "FREE_CALLS_USED: You have used your 2 free calls.")
        XCTAssertTrue(BookingService.isOutOfFreeCalls(used))
        XCTAssertEqual(BookingService.message(for: used), "You've used your 2 free calls.")
    }
}
