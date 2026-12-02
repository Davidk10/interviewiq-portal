import Foundation
import Observation
import Supabase

/// App-wide state: auth session, profile and interviews.
@MainActor
@Observable
final class AppModel {
    enum AuthState: Equatable {
        case loading
        case signedOut
        case signedIn(userID: UUID, email: String)
    }

    private(set) var authState: AuthState = .loading
    private(set) var profile: UserProfile?
    private(set) var interviews: [Interview] = []
    private(set) var fitChecks: [FitCheck] = []
    private(set) var isRefreshing = false
    var loadError: String?
    /// Set to show the booking screen from anywhere in the app.
    var bookingRequest: BookingRequest?

    private var authTask: Task<Void, Never>?

    var email: String {
        if case let .signedIn(_, email) = authState { return email }
        return ""
    }

    var userID: UUID? {
        if case let .signedIn(id, _) = authState { return id }
        return nil
    }

    /// The member's first name, or empty when we haven't asked yet. Never the email prefix.
    var displayName: String {
        profile?.firstName?.trimmingCharacters(in: .whitespaces) ?? ""
    }

    /// True once the profile has loaded and it has no first name.
    var needsName: Bool { profile != nil && displayName.isEmpty }

    /// Résumé scores that count against the free limit.
    var freeScoresUsed: Int { fitChecks.filter(\.isReady).count }

    func start() {
        guard authTask == nil else { return }
        authTask = Task { [weak self] in
            for await (_, session) in supabase.auth.authStateChanges {
                guard let self else { return }
                // A stored session may be expired; the SDK refreshes it before the next request.
                if let session {
                    let previous = self.authState
                    self.authState = .signedIn(userID: session.user.id, email: session.user.email ?? "")
                    // Load data on sign-in or account switch, not on every token refresh.
                    if previous != self.authState { await self.refresh() }
                } else {
                    self.authState = .signedOut
                    self.profile = nil
                    self.interviews = []
                    self.fitChecks = []
                }
            }
        }
    }

    func refresh() async {
        guard case let .signedIn(userID, _) = authState else { return }
        isRefreshing = true
        defer { isRefreshing = false }
        do {
            async let profile = InterviewRepository.profile(userID: userID)
            async let interviews = InterviewRepository.interviews(userID: userID)
            self.profile = try await profile
            self.interviews = try await interviews
            loadError = nil
            // Fit scores are secondary: a failure here must not hide the rest of the app.
            if let checks = try? await FitService.recent(userID: userID) { self.fitChecks = checks }
        } catch {
            loadError = "Couldn't load your interviews. Pull down to try again."
        }
    }

    func startBooking(with draft: JobDraft? = nil) {
        bookingRequest = BookingRequest(draft: draft)
    }

    // MARK: Profile

    private struct NameParams: Encodable {
        let p_first_name: String
        let p_last_name: String?
    }

    func saveName(first: String, last: String) async throws {
        let first = first.trimmingCharacters(in: .whitespacesAndNewlines)
        let last = last.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !first.isEmpty else { return }
        try await supabase.rpc("update_own_profile", params: NameParams(p_first_name: first, p_last_name: last.isEmpty ? nil : last)).execute()
        await refresh()
    }

    /// Permanently deletes the account and its data through the same server function as the web portal.
    func deleteAccount() async throws {
        try await supabase.functions.invoke("delete-account", options: FunctionInvokeOptions(method: .post))
        await signOut()
    }

    // MARK: Auth

    func sendCode(to email: String) async throws {
        try await supabase.auth.signInWithOTP(email: email)
    }

    func verify(email: String, code: String) async throws {
        _ = try await supabase.auth.verifyOTP(email: email, token: code, type: .email)
    }

    /// Handles a magic-link or Universal Link that opens the app.
    func handle(url: URL) async {
        _ = try? await supabase.auth.session(from: url)
    }

    func signOut() async {
        try? await supabase.auth.signOut()
    }
}
