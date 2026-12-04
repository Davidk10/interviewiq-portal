import SwiftUI

/// The pop-up a free account sees when it books a phone interview.
enum FreeCallOffer: Identifiable, Equatable {
    /// Free calls remain: sign up for one, either now or for a time the member picks next.
    case join(scheduling: Bool)
    case usedUp

    var id: String {
        switch self {
        case .join(let scheduling): scheduling ? "join-later" : "join-now"
        case .usedUp: "used-up"
        }
    }

    func title(for allowance: FreeCallAllowance?) -> String {
        switch self {
        case .usedUp: "You've used your free calls"
        case .join: (allowance?.used ?? 0) == 0 ? "Get 2 free practice calls" : "Use your last free call"
        }
    }

    func actionLabel(for allowance: FreeCallAllowance?) -> String {
        switch self {
        case .usedUp: "See Membership"
        case .join(let scheduling):
            if (allowance?.used ?? 0) == 0 {
                scheduling ? "Sign Up Free & Pick a Time" : "Sign Up Free & Call Me"
            } else {
                scheduling ? "Pick a Time" : "Call Me Now"
            }
        }
    }
}

struct FreeCallsSheet: View {
    let offer: FreeCallOffer
    let allowance: FreeCallAllowance?
    /// The number that will be called, formatted for display.
    let phone: String
    let accept: (_ scheduling: Bool) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var showDataUse = false

    var body: some View {
        ScrollView {
            VStack(spacing: 18) {
                Image(systemName: offer == .usedUp ? "checkmark.seal.fill" : "gift.fill")
                    .font(.system(size: 44))
                    .foregroundStyle(Theme.brandGradient)
                    .padding(.top, 28)
                Text(offer.title(for: allowance))
                    .font(.title2.bold())
                    .multilineTextAlignment(.center)

                switch offer {
                case .join(let scheduling): join(scheduling: scheduling)
                case .usedUp: usedUp
                }

                Button("Not now") { dismiss() }
                    .font(.subheadline)
                    .foregroundStyle(Theme.textSecondary)
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 24)
        }
        .screenBackground()
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .sheet(isPresented: $showDataUse) { DataUseView() }
    }

    @ViewBuilder private func join(scheduling: Bool) -> some View {
        Text("Free members can practise with our AI interviewer by phone. No card needed.")
            .font(.subheadline)
            .foregroundStyle(Theme.textSecondary)
            .multilineTextAlignment(.center)

        VStack(alignment: .leading, spacing: 12) {
            benefit("phone.fill", countLine)
            benefit("clock.fill", "Each call lasts up to 5 minutes")
            benefit("chart.bar.fill", "A scored feedback report afterward")
            benefit("globe.americas.fill", "US and Canada phone numbers")
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .card(padding: 16)

        VStack(spacing: 8) {
            Text("By continuing you agree to get an automated AI call at \(phone), and confirm it is your number. The call is recorded and transcribed to score it.")
                .font(.caption)
                .foregroundStyle(Theme.textMuted)
                .multilineTextAlignment(.center)
            Button("How your data is used") { showDataUse = true }
                .font(.caption.weight(.semibold))
        }

        Button(offer.actionLabel(for: allowance)) {
            accept(scheduling)
            dismiss()
        }
        .buttonStyle(.primary)
    }

    @ViewBuilder private var usedUp: some View {
        Text("You've had your 2 free practice calls. A Monthly Membership gives you phone interviews, practice calls, unlimited résumé scores and full transcripts.")
            .font(.subheadline)
            .foregroundStyle(Theme.textSecondary)
            .multilineTextAlignment(.center)
        Link(destination: FitService.membershipURL) {
            Text(offer.actionLabel(for: allowance))
        }
        .buttonStyle(.primary)
    }

    private var countLine: String {
        guard let allowance, allowance.used > 0 else { return "2 free calls, on the phone or on the web" }
        return "\(allowance.left) of \(allowance.limit) free calls left"
    }

    private func benefit(_ icon: String, _ text: String) -> some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .foregroundStyle(Theme.cyan)
                .frame(width: 22)
            Text(text).font(.subheadline)
        }
    }
}
