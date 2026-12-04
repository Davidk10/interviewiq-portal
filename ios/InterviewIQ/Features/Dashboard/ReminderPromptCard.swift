import SwiftUI
import UserNotifications

/// Asks, in our own words, before iOS shows its permission prompt.
/// The dashboard decides whether to show it: a view that draws nothing never runs its own `task`.
struct ReminderPromptCard: View {
    let turnOn: () -> Void
    let notNow: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label("Keep your practice going", systemImage: "bell.badge").font(.headline)
            Text("Get one reminder if you haven't opened InterviewIQ for 2 days. You can turn it off in Account.")
                .font(.subheadline)
                .foregroundStyle(Theme.textSecondary)
            Button("Turn On Reminders", action: turnOn)
                .buttonStyle(SecondaryButtonStyle())
            Button("Not now", action: notNow)
                .font(.footnote)
                .foregroundStyle(Theme.textSecondary)
                .frame(maxWidth: .infinity)
        }
        .card(padding: 16)
    }
}
