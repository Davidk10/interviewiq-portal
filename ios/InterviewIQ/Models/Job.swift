import Foundation

/// Active listing on the KES job board (`public.jobs`).
struct Job: Decodable, Identifiable, Hashable {
    let id: UUID
    let title: String
    let slug: String
    let description: String?
    let category: String?
    let employmentType: String?
    let city: String?
    let state: String?
    let isRemote: Bool?
    let salaryMin: Double?
    let salaryMax: Double?
    let salaryPeriod: String?
    let salaryIsEstimate: Bool?
    let sourceURL: String?
    let postedAt: Date?
    let company: Company?

    struct Company: Decodable, Hashable {
        let name: String?
    }

    enum CodingKeys: String, CodingKey {
        case id, title, slug, description, category, city, state
        case employmentType = "employment_type"
        case isRemote = "is_remote"
        case salaryMin = "salary_min"
        case salaryMax = "salary_max"
        case salaryPeriod = "salary_period"
        case salaryIsEstimate = "salary_is_estimate"
        case sourceURL = "source_url"
        case postedAt = "posted_at"
        case company = "companies"
    }

    /// Columns to select, including the company name through the `company_id` foreign key.
    static let columns = """
        id, title, slug, description, category, employment_type, city, state, is_remote,
        salary_min, salary_max, salary_period, salary_is_estimate, source_url, posted_at, companies:company_id(name)
        """

    static let categories: [(value: String, label: String)] = [
        ("warehouse", "Warehouse"),
        ("manufacturing", "Manufacturing"),
        ("logistics", "Logistics"),
        ("skilled_trades", "Skilled Trades"),
        ("engineering", "Engineering"),
        ("supervision", "Supervision"),
    ]

    var companyName: String? { company?.name?.isEmpty == false ? company?.name : nil }

    var categoryLabel: String? {
        Job.categories.first { $0.value == category }?.label
    }

    var location: String? {
        if isRemote == true { return "Remote" }
        let parts = [city, state].compactMap { $0?.isEmpty == false ? $0 : nil }
        return parts.isEmpty ? nil : parts.joined(separator: ", ")
    }

    /// Pay as shown on cards: one number when low and high match, hourly pay in dollars and cents,
    /// and "Est." in front of figures the source estimated rather than the employer stated.
    var salaryText: String? {
        guard let first = salaryMin ?? salaryMax, let second = salaryMax ?? salaryMin else { return nil }
        let low = min(first, second), high = max(first, second)
        let period = salaryPeriod?.lowercased()
        let hourly = period == "hour" || period == "hourly"
        let estimate = salaryIsEstimate == true

        func money(_ value: Double) -> String {
            if hourly {
                let digits = value.rounded() == value ? 0 : 2
                return "$" + value.formatted(.number.precision(.fractionLength(digits)))
            }
            guard value >= 1000 else {
                return value.formatted(.currency(code: "USD").precision(.fractionLength(0...2)))
            }
            // Estimates are rounded to the nearest thousand; stated pay keeps one decimal.
            let digits = estimate ? 0...0 : 0...1
            return "$" + (value / 1000).formatted(.number.precision(.fractionLength(digits))) + "k"
        }

        let range = abs(high - low) < 0.005 ? money(low) : money(low) + "–" + money(high)
        let suffix: String = switch period {
        case "hour", "hourly": "/hr"
        case "month", "monthly": "/mo"
        default: "/yr"
        }
        return (estimate ? "Est. " : "") + range + suffix
    }

    /// Clean text for the job screen: tidy line breaks, and stop at the last whole sentence when the
    /// source only supplied a cut-off teaser (the job feed gives about 500 characters).
    var descriptionPreview: String? {
        guard var text = description?.trimmingCharacters(in: .whitespacesAndNewlines), !text.isEmpty else { return nil }
        text = text.replacingOccurrences(of: "[ \\t]+", with: " ", options: .regularExpression)
            .replacingOccurrences(of: "\\n{3,}", with: "\n\n", options: .regularExpression)
        if isDescriptionPartial,
           let cut = text.lastIndex(where: { ".!?".contains($0) }),
           text.distance(from: text.startIndex, to: cut) > text.count / 2 {
            text = String(text[...cut])
        }
        return text
    }

    /// True when the text looks like a cut-off teaser rather than the whole listing.
    var isDescriptionPartial: Bool {
        guard let description else { return false }
        let trimmed = description.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.count >= 400 && trimmed.count <= 520 && !".!?".contains(trimmed.last ?? ".")
    }

    /// Public posting page: the original source if there is one, otherwise the KES job board page.
    var postingURL: URL? {
        if let sourceURL, let url = URL(string: sourceURL) { return url }
        return URL(string: "https://jobs.kestechgroup.com/jobs/\(slug)")
    }
}

/// The role a member wants to practice for, from any of the three entry methods.
struct JobDraft: Equatable {
    var title = ""
    var company = ""
    var description = ""
    var link = ""

    init() {}

    init(job: Job) {
        title = job.title
        company = job.companyName ?? ""
        description = job.description ?? ""
        link = job.postingURL?.absoluteString ?? ""
    }

    var isComplete: Bool { !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }

    /// Description sent to the interviewer. The booking function has no job-link parameter,
    /// so the link is appended to the description where the interview workflow can read it.
    var descriptionForBooking: String? {
        var text = description.trimmingCharacters(in: .whitespacesAndNewlines)
        let url = link.trimmingCharacters(in: .whitespacesAndNewlines)
        if !url.isEmpty && !text.contains(url) {
            text += (text.isEmpty ? "" : "\n\n") + "Job posting: \(url)"
        }
        return text.isEmpty ? nil : text
    }
}

enum PhoneNumber {
    /// Converts what a member types into E.164 (`+15551234567`), which the calling service requires.
    /// US numbers can be entered without a country code. Returns nil if it doesn't look like a phone number.
    static func e164(from input: String) -> String? {
        let trimmed = input.trimmingCharacters(in: .whitespaces)
        let digits = trimmed.filter(\.isNumber)
        if trimmed.hasPrefix("+") {
            return (8...15).contains(digits.count) ? "+" + digits : nil
        }
        if digits.count == 10 { return "+1" + digits }
        if digits.count == 11 && digits.hasPrefix("1") { return "+" + digits }
        return nil
    }

    /// Area codes in the +1 plan that free calls don't ring: Caribbean and premium numbers.
    private static let noFreeCallAreaCodes: Set<String> = [
        "242", "246", "264", "268", "284", "345", "441", "473", "649", "658", "664", "721", "758",
        "767", "784", "809", "829", "849", "868", "869", "876", "900", "976",
    ]

    /// Whether a free call may ring this E.164 number. Mirrors `free_dialable_phone` in the database.
    static func allowsFreeCall(_ e164: String) -> Bool {
        guard e164.wholeMatch(of: /\+1[2-9][0-9]{2}[2-9][0-9]{6}/) != nil else { return false }
        return !noFreeCallAreaCodes.contains(String(e164.dropFirst(2).prefix(3)))
    }

    /// `+15551234567` → `(555) 123-4567`; other countries are shown as stored.
    static func display(_ e164: String) -> String {
        let digits = e164.filter(\.isNumber)
        guard digits.count == 11, digits.hasPrefix("1") else { return e164 }
        let d = Array(digits.dropFirst())
        return "(\(String(d[0..<3]))) \(String(d[3..<6]))-\(String(d[6..<10]))"
    }
}
