import XCTest
@testable import InterviewIQ

final class ReminderTests: XCTestCase {
    func testReminderWaitsTwoDays() {
        XCTAssertEqual(ReminderService.inactivity, 172_800)
        XCTAssertEqual(ReminderService.delay, ReminderService.inactivity)
    }

    func testReminderHasATitleAndMessage() {
        let content = ReminderService.content()
        XCTAssertFalse(content.title.isEmpty)
        XCTAssertFalse(content.body.isEmpty)
    }

    func testRemindersAreOnUntilTurnedOff() {
        let defaults = UserDefaults.standard
        defaults.removeObject(forKey: ReminderService.enabledKey)
        XCTAssertTrue(ReminderService.isEnabled)
        ReminderService.isEnabled = false
        XCTAssertFalse(ReminderService.isEnabled)
        defaults.removeObject(forKey: ReminderService.enabledKey)
    }
}
