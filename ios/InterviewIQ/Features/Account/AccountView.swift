import SwiftUI

struct AccountView: View {
    @Environment(AppModel.self) private var model
    @State private var confirmSignOut = false
    @State private var confirmDelete = false
    @State private var isDeleting = false
    @State private var deleteError: String?
    @State private var showName = false
    @State private var remindersOn = false
    @State private var remindersBlocked = false
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        NavigationStack {
            List {
                Section {
                    HStack(spacing: 14) {
                        Text(initial)
                            .font(.title2.bold())
                            .frame(width: 52, height: 52)
                            .background(Theme.brandGradient, in: Circle())
                        VStack(alignment: .leading, spacing: 3) {
                            Text(fullName ?? "Add your name")
                                .font(.body.weight(.semibold))
                                .foregroundStyle(fullName == nil ? Theme.cyan : Theme.textPrimary)
                            Text(model.email).font(.subheadline).foregroundStyle(Theme.textSecondary)
                                .lineLimit(1).truncationMode(.middle)
                            if let since = model.profile?.createdAt {
                                Text("Member since \(since.shortDisplay)")
                                    .font(.footnote)
                                    .foregroundStyle(Theme.textMuted)
                            }
                        }
                        Spacer(minLength: 0)
                        Button(fullName == nil ? "Add" : "Edit") { showName = true }
                            .font(.subheadline.weight(.semibold))
                            .buttonStyle(.borderless)
                    }
                    .padding(.vertical, 6)
                }

                Section("Plan") {
                    HStack {
                        Text(planName).font(.body.weight(.semibold))
                        Spacer()
                        Pill(text: planStatus, color: isMember ? Theme.success : Theme.textSecondary)
                    }
                    Text(planDetail).font(.footnote).foregroundStyle(Theme.textMuted)
                    if !isMember {
                        Link(destination: FitService.membershipURL) {
                            Label("See Membership", systemImage: "arrow.up.right.square")
                        }
                    }
                }

                Section {
                    Toggle(isOn: Binding(get: { remindersOn }, set: { value in Task { await setReminders(value) } })) {
                        Label("Practice reminders", systemImage: "bell")
                    }
                    if remindersBlocked, let settings = URL(string: UIApplication.openSettingsURLString) {
                        Link("Allow notifications in Settings", destination: settings)
                    }
                } footer: {
                    Text("One reminder if you haven't opened the app for 2 days.")
                }

                Section {
                    Link(destination: AppConfig.supportURL) {
                        Label("Contact support", systemImage: "envelope")
                    }
                }

                Section {
                    Button("Sign Out", role: .destructive) { confirmSignOut = true }
                    Button(role: .destructive) {
                        confirmDelete = true
                    } label: {
                        if isDeleting { ProgressView() } else { Text("Delete My Account") }
                    }
                    .disabled(isDeleting)
                } footer: {
                    Text(appVersion).frame(maxWidth: .infinity).padding(.top, 12)
                }
            }
            .scrollContentBackground(.hidden)
            .screenBackground()
            .navigationTitle("Account")
            .confirmationDialog("Sign out of InterviewIQ?", isPresented: $confirmSignOut, titleVisibility: .visible) {
                Button("Sign Out", role: .destructive) { Task { await model.signOut() } }
            }
            .confirmationDialog("Delete your account?", isPresented: $confirmDelete, titleVisibility: .visible) {
                Button("Delete Account and Data", role: .destructive) { Task { await deleteAccount() } }
            } message: {
                Text("This permanently deletes your profile, résumés, scores and interview history. It does not cancel a paid subscription; manage that at portal.kestechgroup.com first.")
            }
            .alert("Couldn't delete your account", isPresented: Binding(get: { deleteError != nil }, set: { if !$0 { deleteError = nil } })) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(deleteError ?? "")
            }
            .sheet(isPresented: $showName) { NameSheet().environment(model) }
            .task { await loadReminderState() }
            .onChange(of: scenePhase) { _, phase in if phase == .active { Task { await loadReminderState() } } }
        }
    }

    private func loadReminderState() async {
        let status = await ReminderService.authorizationStatus()
        remindersOn = status == .authorized && ReminderService.isEnabled
        remindersBlocked = status == .denied
    }

    private func setReminders(_ on: Bool) async {
        if on {
            ReminderService.isEnabled = true
            if await ReminderService.authorizationStatus() == .notDetermined {
                await ReminderService.requestPermission()
            } else {
                await ReminderService.restartCountdown()
            }
        } else {
            ReminderService.isEnabled = false
            ReminderService.cancel()
        }
        await loadReminderState()
    }

    private var isMember: Bool { model.profile?.isMember == true }

    private var fullName: String? {
        let parts = [model.profile?.firstName, model.profile?.lastName]
            .compactMap { $0?.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
        return parts.isEmpty ? nil : parts.joined(separator: " ")
    }

    private var initial: String {
        String((fullName ?? model.email).prefix(1)).uppercased()
    }

    private var planName: String { model.profile?.planLabel ?? "Free" }

    private var planStatus: String {
        switch model.profile?.subscriptionStatus {
        case "active" where isMember: "Active"
        case "past_due": "Payment due"
        case "canceled": "Canceled"
        default: isMember ? "Active" : "Free plan"
        }
    }

    private var planDetail: String {
        if isMember { return "Unlimited résumé scores, practice calls (30 minutes a day), phone interviews and full transcripts." }
        let used = min(model.freeScoresUsed, FitService.freeScoreLimit)
        let calls = model.freeCalls.map { "\($0.left) of \($0.limit) free practice calls left" } ?? "2 free practice calls"
        return "\(used) of \(FitService.freeScoreLimit) free résumé scores used. \(calls): 5 minutes each, by phone or in the web portal."
    }

    private func deleteAccount() async {
        isDeleting = true
        defer { isDeleting = false }
        do {
            try await model.deleteAccount()
        } catch {
            deleteError = "Something went wrong, and your account was not deleted. Please try again or contact support."
        }
    }

    private var appVersion: String {
        let info = Bundle.main.infoDictionary
        let version = info?["CFBundleShortVersionString"] as? String ?? "—"
        let build = info?["CFBundleVersion"] as? String ?? "—"
        return "InterviewIQ \(version) (\(build))"
    }
}
