import XCTest
@testable import InterviewIQ

final class JobFormattingTests: XCTestCase {
    private func job(min: Double? = nil, max: Double? = nil, period: String? = "year", estimate: Bool? = nil, description: String? = nil) throws -> Job {
        func number(_ value: Double?) -> String { value.map { "\($0)" } ?? "null" }
        let desc = description.map { "\"" + $0.replacingOccurrences(of: "\n", with: "\\n") + "\"" } ?? "null"
        let json = """
        {"id":"\(UUID().uuidString)","title":"Warehouse Associate","slug":"warehouse-associate","description":\(desc),
         "salary_min":\(number(min)),"salary_max":\(number(max)),"salary_period":\(period.map { "\"\($0)\"" } ?? "null"),
         "salary_is_estimate":\(estimate.map { "\($0)" } ?? "null")}
        """
        return try JSONDecoder().decode(Job.self, from: Data(json.utf8))
    }

    func testEqualLowAndHighShowOneNumber() throws {
        XCTAssertEqual(try job(min: 87800, max: 87800, estimate: false).salaryText, "$87.8k/yr")
    }

    func testEstimatesAreLabelledAndRounded() throws {
        XCTAssertEqual(try job(min: 87800, max: 87800, estimate: true).salaryText, "Est. $88k/yr")
    }

    func testHourlyPayShowsDollarsAndCents() throws {
        XCTAssertEqual(try job(min: 17, max: 23, period: "hour", estimate: false).salaryText, "$17–$23/hr")
        XCTAssertEqual(try job(min: 23.34, max: 23.34, period: "hour", estimate: false).salaryText, "$23.34/hr")
    }

    func testNoPayShowsNothing() throws {
        XCTAssertNil(try job().salaryText)
    }

    func testCutOffDescriptionStopsAtTheLastSentence() throws {
        let sentence = "Operate a forklift and keep the dock safe and tidy. "
        let teaser = String(repeating: sentence, count: 9) + "Your Work Shapes the Wor"
        let listing = try job(description: teaser)
        XCTAssertTrue(listing.isDescriptionPartial)
        XCTAssertTrue(listing.descriptionPreview?.hasSuffix("tidy.") == true)
    }

    func testShortCompleteDescriptionIsKept() throws {
        let listing = try job(description: "Drive forklifts.")
        XCTAssertFalse(listing.isDescriptionPartial)
        XCTAssertEqual(listing.descriptionPreview, "Drive forklifts.")
    }
}
