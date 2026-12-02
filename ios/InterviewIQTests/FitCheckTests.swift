import XCTest
@testable import InterviewIQ

final class FitCheckTests: XCTestCase {
    private let id = "8f0f6a3c-1b1e-4c1e-9d43-6e1b1b3c0a11"

    private func decode(_ json: String) throws -> FitCheck {
        try JSONDecoder().decode(FitCheck.self, from: Data(json.utf8))
    }

    func testDecodesSuggestionsStoredAsAnObject() throws {
        let check = try decode("""
        {"id":"\(id)","job_title":"Forklift Operator","score":72.0,"label":"Strong Fit","status":"ready",
         "suggestions":{"summary":"Good match.","strengths":["Forklift certified"],"gaps":["No WMS"],
         "suggestions":["Add a WMS course"],"resumeFocus":[{"section":"Skills","issue":"Too short","guidance":"List equipment"}]}}
        """)
        XCTAssertEqual(check.score, 72)
        XCTAssertTrue(check.isReady)
        XCTAssertEqual(check.suggestions?.strengths, ["Forklift certified"])
        XCTAssertEqual(check.suggestions?.resumeFocus.first?.section, "Skills")
    }

    func testDecodesSuggestionsStoredAsAJSONString() throws {
        let check = try decode("""
        {"id":"\(id)","score":55,"status":"ready","suggestions":"{\\"summary\\":\\"Partial.\\",\\"gaps\\":[\\"No CDL\\"]}"}
        """)
        XCTAssertEqual(check.suggestions?.summary, "Partial.")
        XCTAssertEqual(check.suggestions?.gaps, ["No CDL"])
    }

    func testPendingRowWithoutSuggestionsStillDecodes() throws {
        let check = try decode("""
        {"id":"\(id)","status":"pending","resume_path":"resumes/u/fit-1.pdf","suggestions":null}
        """)
        XCTAssertFalse(check.isReady)
        XCTAssertNil(check.score)
        XCTAssertEqual(check.resumePath, "resumes/u/fit-1.pdf")
        XCTAssertNil(check.suggestions)
    }
}
