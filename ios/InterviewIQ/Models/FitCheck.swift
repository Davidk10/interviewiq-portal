import Foundation

/// One résumé-versus-job score (`public.fit_checks`), written by the scoring workflow.
struct FitCheck: Decodable, Identifiable, Equatable {
    let id: UUID
    let jobTitle: String?
    let companyName: String?
    let score: Int?
    let label: String?
    let status: String?
    let resumePath: String?
    let createdAt: Date?
    let suggestions: FitSuggestions?

    enum CodingKeys: String, CodingKey {
        case id, score, label, status, suggestions
        case jobTitle = "job_title"
        case companyName = "company_name"
        case resumePath = "resume_path"
        case createdAt = "created_at"
    }

    init(id: UUID, jobTitle: String?, companyName: String?, score: Int?, label: String?, status: String?,
         resumePath: String?, createdAt: Date?, suggestions: FitSuggestions?) {
        self.id = id; self.jobTitle = jobTitle; self.companyName = companyName; self.score = score
        self.label = label; self.status = status; self.resumePath = resumePath
        self.createdAt = createdAt; self.suggestions = suggestions
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(UUID.self, forKey: .id)
        jobTitle = try c.decodeIfPresent(String.self, forKey: .jobTitle)
        companyName = try c.decodeIfPresent(String.self, forKey: .companyName)
        score = (try? c.decodeIfPresent(Double.self, forKey: .score)).flatMap { $0 }.map { Int($0.rounded()) }
        label = try c.decodeIfPresent(String.self, forKey: .label)
        status = try c.decodeIfPresent(String.self, forKey: .status)
        resumePath = try c.decodeIfPresent(String.self, forKey: .resumePath)
        createdAt = try c.decodeIfPresent(Date.self, forKey: .createdAt)
        suggestions = FitSuggestions.decode(from: c, key: .suggestions)
    }

    var isReady: Bool { status == "ready" }
}

/// What the scorer says about the fit. Stored as JSON; older rows hold it as a JSON string.
struct FitSuggestions: Decodable, Equatable {
    struct ResumeFocus: Decodable, Equatable {
        let section: String?
        let issue: String?
        let guidance: String?
    }

    var summary: String?
    var strengths: [String] = []
    var gaps: [String] = []
    var suggestions: [String] = []
    var resumeFocus: [ResumeFocus] = []

    enum CodingKeys: String, CodingKey { case summary, strengths, gaps, suggestions, resumeFocus }

    init() {}

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        summary = try? c.decodeIfPresent(String.self, forKey: .summary)
        strengths = (try? c.decodeIfPresent([String].self, forKey: .strengths)) ?? []
        gaps = (try? c.decodeIfPresent([String].self, forKey: .gaps)) ?? []
        suggestions = (try? c.decodeIfPresent([String].self, forKey: .suggestions)) ?? []
        resumeFocus = (try? c.decodeIfPresent([ResumeFocus].self, forKey: .resumeFocus)) ?? []
    }

    /// Reads the field whether it arrives as an object or as a JSON string.
    static func decode<K: CodingKey>(from container: KeyedDecodingContainer<K>, key: K) -> FitSuggestions? {
        if let object = try? container.decodeIfPresent(FitSuggestions.self, forKey: key) { return object }
        if let text = try? container.decodeIfPresent(String.self, forKey: key),
           let data = text.data(using: .utf8),
           let object = try? JSONDecoder().decode(FitSuggestions.self, from: data) {
            return object
        }
        return nil
    }
}
