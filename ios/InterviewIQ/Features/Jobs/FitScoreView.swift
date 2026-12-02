import SwiftUI
import UniformTypeIdentifiers

/// Scores the member's résumé against one job. The first two scores are free.
struct FitScoreView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let job: Job

    private enum Stage { case ready, scoring, done }

    @State private var stage: Stage = .ready
    @State private var showImporter = false
    @State private var pickedURL: URL?
    @State private var errorMessage: String?
    @State private var limitReached = false
    @State private var result: FitCheck?

    private static let types: [UTType] = [.pdf, UTType(filenameExtension: "doc"), UTType(filenameExtension: "docx")].compactMap { $0 }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.spacing) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(job.title).font(.title3.bold())
                    Text(job.companyName ?? "Confidential").font(.subheadline).foregroundStyle(Theme.textSecondary)
                }

                switch stage {
                case .ready: form
                case .scoring: scoring
                case .done: if let result { resultView(result) }
                }
            }
            .padding()
        }
        .screenBackground()
        .navigationTitle("Résumé Fit")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { ToolbarItem(placement: .cancellationAction) { Button(stage == .done ? "Done" : "Close") { dismiss() } } }
        .fileImporter(isPresented: $showImporter, allowedContentTypes: Self.types) { outcome in
            if case let .success(url) = outcome { pickedURL = url; errorMessage = nil }
        }
        .interactiveDismissDisabled(stage == .scoring)
    }

    // MARK: Form

    private var savedResumePath: String? { model.fitChecks.compactMap(\.resumePath).first }

    private var form: some View {
        VStack(alignment: .leading, spacing: Theme.spacing) {
            Text("See how well your résumé matches this job, what to highlight, and what's missing.")
                .font(.subheadline)
                .foregroundStyle(Theme.textSecondary)

            VStack(alignment: .leading, spacing: 10) {
                Label("Your résumé", systemImage: "doc.text").font(.headline)
                if let pickedURL {
                    Label(pickedURL.lastPathComponent, systemImage: "checkmark.circle.fill")
                        .font(.subheadline)
                        .foregroundStyle(Theme.success)
                } else if savedResumePath != nil {
                    Text("We'll use the résumé you uploaded before.")
                        .font(.subheadline)
                        .foregroundStyle(Theme.textSecondary)
                } else {
                    Text("PDF or Word file, up to 5 MB.")
                        .font(.subheadline)
                        .foregroundStyle(Theme.textSecondary)
                }
                Button(pickedURL != nil || savedResumePath != nil ? "Choose a different file" : "Choose a File") {
                    showImporter = true
                }
                .font(.subheadline.weight(.semibold))
            }
            .card()

            usageLine

            if limitReached { limitCard }
            if let errorMessage {
                Label(errorMessage, systemImage: "exclamationmark.circle.fill")
                    .font(.footnote)
                    .foregroundStyle(Theme.danger)
            }

            Button {
                Task { await run() }
            } label: {
                Label("Get My Fit Score", systemImage: "sparkles")
            }
            .buttonStyle(.primary)
            .disabled(pickedURL == nil && savedResumePath == nil)
        }
    }

    @ViewBuilder private var usageLine: some View {
        if model.profile?.isMember == true {
            Text("Unlimited scores with your membership.").font(.footnote).foregroundStyle(Theme.textMuted)
        } else {
            Text("\(min(model.freeScoresUsed, FitService.freeScoreLimit)) of \(FitService.freeScoreLimit) free scores used")
                .font(.footnote)
                .foregroundStyle(Theme.textMuted)
        }
    }

    private var limitCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label("You've used your 2 free scores", systemImage: "lock.fill").font(.headline).foregroundStyle(Theme.warning)
            Text("Unlimited Monthly members get unlimited résumé scores and mock interviews.")
                .font(.subheadline)
                .foregroundStyle(Theme.textSecondary)
            Link(destination: FitService.membershipURL) {
                Label("See Membership", systemImage: "arrow.up.right.square")
            }
            .buttonStyle(SecondaryButtonStyle())
        }
        .card()
    }

    private var scoring: some View {
        VStack(spacing: 14) {
            ProgressView().controlSize(.large)
            Text("Scoring your résumé…").font(.headline)
            Text("This usually takes under a minute.").font(.subheadline).foregroundStyle(Theme.textMuted)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 60)
    }

    // MARK: Result

    private func resultView(_ check: FitCheck) -> some View {
        let tips = check.suggestions ?? FitSuggestions()
        return VStack(alignment: .leading, spacing: Theme.spacing) {
            VStack(spacing: 10) {
                ScoreRing(score: check.score, size: 150, lineWidth: 14)
                Text(check.label ?? "").font(.headline).foregroundStyle(color(for: check.score))
                if let summary = tips.summary, !summary.isEmpty {
                    Text(summary).font(.subheadline).foregroundStyle(Theme.textSecondary).multilineTextAlignment(.center)
                }
            }
            .frame(maxWidth: .infinity)

            bullets("Where you fit", tips.strengths, symbol: "checkmark.circle.fill", tint: Theme.success)
            bullets("Gaps to close", tips.gaps, symbol: "exclamationmark.triangle.fill", tint: Theme.warning)
            bullets("What to do next", tips.suggestions, symbol: "lightbulb.fill", tint: Theme.cyan)

            if model.profile?.isMember == true, !tips.resumeFocus.isEmpty {
                VStack(alignment: .leading, spacing: 12) {
                    Text("What to fix on your résumé").font(.headline)
                    ForEach(Array(tips.resumeFocus.enumerated()), id: \.offset) { _, item in
                        VStack(alignment: .leading, spacing: 4) {
                            Text(item.section ?? "Résumé").font(.subheadline.weight(.bold)).foregroundStyle(Theme.violet)
                            if let issue = item.issue { Text(issue).font(.footnote).foregroundStyle(Theme.textMuted) }
                            if let guidance = item.guidance { Text(guidance).font(.subheadline).foregroundStyle(Theme.textSecondary) }
                        }
                    }
                }
                .card()
            } else if model.profile?.isMember != true {
                VStack(alignment: .leading, spacing: 8) {
                    Label("Members get section-by-section résumé fixes", systemImage: "lock.fill")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Theme.purple)
                    Link("See Membership", destination: FitService.membershipURL).font(.subheadline.weight(.semibold))
                }
                .card()
            }

            Button {
                model.startBooking(with: JobDraft(job: job))
                dismiss()
            } label: {
                Label("Practice an Interview for This Job", systemImage: "phone.fill")
            }
            .buttonStyle(SecondaryButtonStyle())
        }
    }

    @ViewBuilder private func bullets(_ title: String, _ items: [String], symbol: String, tint: Color) -> some View {
        if !items.isEmpty {
            VStack(alignment: .leading, spacing: 12) {
                Text(title).font(.headline)
                ForEach(Array(items.enumerated()), id: \.offset) { _, item in
                    HStack(alignment: .top, spacing: 10) {
                        Image(systemName: symbol).foregroundStyle(tint).padding(.top, 2)
                        Text(item).font(.subheadline).foregroundStyle(Theme.textSecondary)
                    }
                }
            }
            .card()
        }
    }

    private func color(for score: Int?) -> Color {
        let value = score ?? 0
        return value >= 70 ? Theme.success : value >= 50 ? Theme.warning : Theme.danger
    }

    // MARK: Run

    private func run() async {
        errorMessage = nil
        limitReached = false
        guard let userID = model.userID else { return }
        stage = .scoring
        do {
            var path = savedResumePath
            if let pickedURL { path = try await FitService.upload(resume: pickedURL, userID: userID) }
            guard let path else { throw FitService.FitError.noResume }
            result = try await FitService.score(job: job, resumePath: path, isMember: model.profile?.isMember == true)
            stage = .done
            await model.refresh()
        } catch FitService.FitError.freeLimitReached {
            stage = .ready
            limitReached = true
        } catch {
            stage = .ready
            errorMessage = (error as? FitService.FitError)?.errorDescription ?? "Something went wrong. Please try again."
        }
    }
}
