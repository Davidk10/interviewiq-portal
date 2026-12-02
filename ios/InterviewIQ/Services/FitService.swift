import Foundation
import Supabase

/// Scores a résumé against a job through the same database function and scoring workflow as the web portal.
enum FitService {
    static let freeScoreLimit = 2
    static let maxResumeBytes = 5 * 1024 * 1024
    static let scoringURL = URL(string: "https://davidk93.app.n8n.cloud/webhook/resume-fit-eval")!
    static let membershipURL = URL(string: "https://portal.kestechgroup.com/")!

    enum FitError: LocalizedError, Equatable {
        case noResume
        case fileTooBig
        case unreadableFile
        case freeLimitReached
        case failed(String)

        var errorDescription: String? {
            switch self {
            case .noResume: "Add your résumé first."
            case .fileTooBig: "That file is over 5 MB. Choose a smaller PDF or Word file."
            case .unreadableFile: "We couldn't read that file. Try another PDF or Word file."
            case .freeLimitReached: "You've used your free résumé scores."
            case let .failed(message): message
            }
        }
    }

    private struct CreateParams: Encodable {
        let p_job_title: String
        let p_company: String?
        let p_job_description: String?
        let p_job_url: String?
        let p_resume_path: String
    }

    /// A database function that returns one row can arrive as an object or a one-item list.
    private struct OneOrMany<T: Decodable>: Decodable {
        let first: T?
        init(from decoder: Decoder) throws {
            if let list = try? [T](from: decoder) { first = list.first } else { first = try? T(from: decoder) }
        }
    }

    private struct EvalRequest: Encodable {
        let fitCheckId: UUID
        let isMember: Bool
    }

    private struct EvalResponse: Decodable {
        let success: Bool?
        let score: Double?
        let label: String?
        let suggestions: FitSuggestions?
        let message: String?
        let error: String?

        enum CodingKeys: String, CodingKey { case success, score, label, suggestions, message, error }

        init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            success = try? c.decodeIfPresent(Bool.self, forKey: .success)
            score = try? c.decodeIfPresent(Double.self, forKey: .score)
            label = try? c.decodeIfPresent(String.self, forKey: .label)
            suggestions = FitSuggestions.decode(from: c, key: .suggestions)
            message = try? c.decodeIfPresent(String.self, forKey: .message)
            error = try? c.decodeIfPresent(String.self, forKey: .error)
        }
    }

    static func recent(userID: UUID) async throws -> [FitCheck] {
        try await supabase
            .from("fit_checks")
            .select("id, job_title, company_name, score, label, status, resume_path, created_at, suggestions")
            .eq("user_id", value: userID.uuidString)
            .order("created_at", ascending: false)
            .limit(50)
            .execute()
            .value
    }

    /// Uploads a PDF or Word résumé to the member's own folder and returns the path the scorer reads.
    static func upload(resume url: URL, userID: UUID) async throws -> String {
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        guard let data = try? Data(contentsOf: url) else { throw FitError.unreadableFile }
        guard data.count <= maxResumeBytes else { throw FitError.fileTooBig }
        let ext = url.pathExtension.lowercased()
        let type: String = switch ext {
        case "pdf": "application/pdf"
        case "doc": "application/msword"
        case "docx": "application/vnd.openxmlformats-officedocument.wordprocessingml.document"
        default: throw FitError.unreadableFile
        }
        let path = "\(userID.uuidString.lowercased())/fit-\(Int(Date().timeIntervalSince1970 * 1000)).\(ext)"
        try await supabase.storage.from("resumes").upload(path, data: data, options: FileOptions(contentType: type, upsert: true))
        return "resumes/\(path)"
    }

    static func score(job: Job, resumePath: String, isMember: Bool) async throws -> FitCheck {
        let created: FitCheck
        do {
            let reply: OneOrMany<FitCheck> = try await supabase.rpc("create_fit_check", params: CreateParams(
                p_job_title: job.title,
                p_company: job.companyName,
                p_job_description: job.description?.nilIfEmpty,
                p_job_url: job.postingURL?.absoluteString,
                p_resume_path: resumePath
            )).execute().value
            guard let row = reply.first else { throw FitError.failed("We couldn't start the score. Please try again.") }
            created = row
        } catch let error as FitError {
            throw error
        } catch {
            if "\(error)".contains("FREE_LIMIT_REACHED") { throw FitError.freeLimitReached }
            throw FitError.failed("We couldn't start the score. Check your connection and try again.")
        }

        var request = URLRequest(url: scoringURL, timeoutInterval: 120)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONEncoder().encode(EvalRequest(fitCheckId: created.id, isMember: isMember))

        let (data, response) = try await URLSession.shared.data(for: request)
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        let result = try? JSONDecoder().decode(EvalResponse.self, from: data)
        guard (200..<300).contains(status), result?.success == true, let score = result?.score else {
            throw FitError.failed(result?.message ?? result?.error ?? "Scoring didn't finish. Please try again.")
        }
        return FitCheck(id: created.id, jobTitle: created.jobTitle ?? job.title, companyName: created.companyName ?? job.companyName,
                        score: Int(score.rounded()), label: result?.label, status: "ready",
                        resumePath: resumePath, createdAt: .now, suggestions: result?.suggestions)
    }
}
