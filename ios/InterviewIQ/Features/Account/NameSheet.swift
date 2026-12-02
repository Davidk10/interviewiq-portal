import SwiftUI

/// Asks what to call the member. Used on first launch and from the Account screen.
struct NameSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss

    @State private var first = ""
    @State private var last = ""
    @State private var isSaving = false
    @State private var errorMessage: String?

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 16) {
                Text("What should we call you?").font(.title2.bold())
                Text("We use your name on your dashboard and when the interviewer greets you.")
                    .font(.subheadline)
                    .foregroundStyle(Theme.textSecondary)

                LabeledField(title: "First name", isRequired: true) {
                    TextField("First name", text: $first)
                        .textContentType(.givenName)
                        .textInputAutocapitalization(.words)
                }
                LabeledField(title: "Last name") {
                    TextField("Optional", text: $last)
                        .textContentType(.familyName)
                        .textInputAutocapitalization(.words)
                }

                if let errorMessage {
                    Label(errorMessage, systemImage: "exclamationmark.circle.fill").font(.footnote).foregroundStyle(Theme.danger)
                }

                Button {
                    Task { await save() }
                } label: {
                    if isSaving { ProgressView().tint(.white) } else { Text("Save") }
                }
                .buttonStyle(.primary)
                .disabled(first.trimmingCharacters(in: .whitespaces).isEmpty || isSaving)

                Spacer()
            }
            .padding()
            .screenBackground()
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Not Now") { dismiss() } } }
            .onAppear {
                first = model.profile?.firstName ?? ""
                last = model.profile?.lastName ?? ""
            }
        }
        .presentationDetents([.medium, .large])
    }

    private func save() async {
        isSaving = true
        defer { isSaving = false }
        do {
            try await model.saveName(first: first, last: last)
            dismiss()
        } catch {
            errorMessage = "We couldn't save your name. Please try again."
        }
    }
}
