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
    /// Nil until loaded; the server enforces the limit either way.
    private(set) var freeCalls: FreeCallAllowance?
    private(set) var isRefreshing = false
    var loadError: String?
    /// Set to show the booking screen from anywhere in the app.
    var bookingRequest: BookingRequest?

    private var authTask: Task<Void, Never>?
    /// Name typed on the sign-up form, saved to the profile once the new account is signed in.
    private var pendingName: (email: String, first: String, last: String)?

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
                    if previous != self.authState {
                        self.freeCalls = nil
                        await self.refresh()
                    }
                } else {
                    self.authState = .signedOut
                    self.profile = nil
                    self.interviews = []
                    self.fitChecks = []
                    self.freeCalls = nil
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
            self.profile = await applyingPendingName(to: try await profile, userID: userID)
            self.interviews = try await interviews
            loadError = nil
            // Fit scores are secondary: a failure here must not hide the rest of the app.
            if let checks = try? await FitService.recent(userID: userID) { self.fitChecks = checks }
            await refreshFreeCalls()
        } catch {
            loadError = "Couldn't load your interviews. Pull down to try again."
        }
    }

    func refreshFreeCalls() async {
        if let calls = try? await BookingService.freeCallAllowance() { freeCalls = calls }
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
        pendingName = nil
        try await supabase.auth.signInWithOTP(email: email)
    }

    /// Creates the account (or signs in, if the email already has one) and emails a code.
    func sendSignUpCode(to email: String, firstName: String, lastName: String) async throws {
        let first = firstName.trimmingCharacters(in: .whitespacesAndNewlines)
        let last = lastName.trimmingCharacters(in: .whitespacesAndNewlines)
        try await supabase.auth.signInWithOTP(
            email: email,
            shouldCreateUser: true,
            data: ["first_name": .string(first), "last_name": .string(last)]
        )
        pendingName = (email.lowercased(), first, last)
    }

    private func applyingPendingName(to loaded: UserProfile?, userID: UUID) async -> UserProfile? {
        guard let pending = pendingName, let loaded, loaded.email.lowercased() == pending.email else { return loaded }
        pendingName = nil
        // Never overwrite a name the account already has.
        guard (loaded.firstName ?? "").isEmpty else { return loaded }
        let params = NameParams(p_first_name: pending.first, p_last_name: pending.last.isEmpty ? nil : pending.last)
        guard (try? await supabase.rpc("update_own_profile", params: params).execute()) != nil else { return loaded }
        return (try? await InterviewRepository.profile(userID: userID)) ?? loaded
    }

    func verify(email: String, code: String) async throws {
        _ = try await supabase.auth.verifyOTP(email: email, token: code, type: .email)
    }

    /// Handles a magic-link or Universal Link that opens the app.
    func handle(url: URL) async {
        _ = try? await supabase.auth.session(from: url)
    }

    func signOut() async {
        ReminderService.cancel()
        try? await supabase.auth.signOut()
    }
}
