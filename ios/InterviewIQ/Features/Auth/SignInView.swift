import SwiftUI

/// Sign in, or create an account, with a one-time code sent by email.
struct SignInView: View {
    @Environment(AppModel.self) private var model

    private enum Step { case email, signUp, code }
    private enum Field { case firstName, lastName, email, code }

    @State private var step: Step = .email
    @State private var email = ""
    @State private var code = ""
    @State private var isSigningUp = false
    @State private var firstName = ""
    @State private var lastName = ""
    @State private var agreed = false
    @State private var showDataUse = false
    @State private var isWorking = false
    @State private var errorMessage: String?
    @State private var resendAvailableAt = Date.distantPast
    @FocusState private var focus: Field?

    static let codeLength = AppConfig.signInCodeLength

    var body: some View {
        ScrollView {
            VStack(spacing: 32) {
                header
                switch step {
                case .email: emailStep.transition(.move(edge: .leading).combined(with: .opacity))
                case .signUp: signUpStep.transition(.move(edge: .trailing).combined(with: .opacity))
                case .code: codeStep.transition(.move(edge: .trailing).combined(with: .opacity))
                }
                footer
            }
            .padding(.horizontal, 24)
            .padding(.top, 72)
            .animation(.snappy, value: step)
        }
        .scrollDismissesKeyboard(.interactively)
        .screenBackground()
        .onAppear { focus = .email }
        .sheet(isPresented: $showDataUse) { DataUseView() }
    }

    private var header: some View {
        VStack(spacing: 12) {
            BrandMark(size: 22)
            Text(title)
                .font(.largeTitle.bold())
                .multilineTextAlignment(.center)
            Text(subtitle)
                .font(.callout)
                .foregroundStyle(Theme.textMuted)
                .multilineTextAlignment(.center)
        }
    }

    private var title: String {
        switch step {
        case .email: "Member Portal"
        case .signUp: "Create your account"
        case .code: "Check your email"
        }
    }

    private var subtitle: String {
        switch step {
        case .email: "Sign in with your email. We'll send you a code."
        case .signUp: "It's free. We'll email you a code to confirm. No password needed."
        case .code: "Enter the \(Self.codeLength)-digit code we sent to \(email)."
        }
    }

    private var emailStep: some View {
        VStack(spacing: 14) {
            emailField

            errorText

            Button(action: sendCode) {
                if isWorking { ProgressView().tint(.white) } else { Text("Send Code") }
            }
            .buttonStyle(.primary)
            .disabled(isWorking || !isValidEmail)

            VStack(spacing: 10) {
                Text("New to InterviewIQ?")
                    .font(.footnote)
                    .foregroundStyle(Theme.textMuted)
                Button("Create an Account") { switchTo(signUp: true) }
                    .buttonStyle(SecondaryButtonStyle())
            }
            .padding(.top, 10)
        }
    }

    private var emailField: some View {
        TextField("you@example.com", text: $email)
            .textContentType(.emailAddress)
            .keyboardType(.emailAddress)
            .textInputAutocapitalization(.never)
            .autocorrectionDisabled()
            .submitLabel(.continue)
            .focused($focus, equals: .email)
            .onSubmit(sendCode)
            .signInField(isFocused: focus == .email)
    }

    private var signUpStep: some View {
        VStack(spacing: 14) {
            TextField("First name", text: $firstName)
                .textContentType(.givenName)
                .textInputAutocapitalization(.words)
                .submitLabel(.next)
                .focused($focus, equals: .firstName)
                .onSubmit { focus = .lastName }
                .signInField(isFocused: focus == .firstName)
            TextField("Last name (optional)", text: $lastName)
                .textContentType(.familyName)
                .textInputAutocapitalization(.words)
                .submitLabel(.next)
                .focused($focus, equals: .lastName)
                .onSubmit { focus = .email }
                .signInField(isFocused: focus == .lastName)
            emailField

            VStack(alignment: .leading, spacing: 8) {
                Toggle(isOn: $agreed) {
                    Text("I agree that AI services process my résumé, interview answers and recordings to score and coach me.")
                        .font(.footnote)
                        .foregroundStyle(Theme.textSecondary)
                }
                .tint(Theme.cyan)
                Button("How your data is used") { showDataUse = true }
                    .font(.footnote.weight(.semibold))
            }

            errorText

            Button(action: sendCode) {
                if isWorking { ProgressView().tint(.white) } else { Text("Create Account") }
            }
            .buttonStyle(.primary)
            .disabled(isWorking)

            Button("I already have an account") { switchTo(signUp: false) }
                .font(.footnote)
                .foregroundStyle(Theme.textSecondary)
        }
    }

    private func switchTo(signUp: Bool) {
        isSigningUp = signUp
        step = signUp ? .signUp : .email
        errorMessage = nil
        code = ""
        focus = signUp ? .firstName : .email
    }

    private var codeStep: some View {
        VStack(spacing: 14) {
            CodeField(code: $code, length: Self.codeLength)
                .focused($focus, equals: .code)
                .onChange(of: code) { _, newValue in
                    if newValue.count == Self.codeLength { verify() }
                }

            errorText

            Button(action: verify) {
                if isWorking { ProgressView().tint(.white) } else { Text(isSigningUp ? "Confirm" : "Sign In") }
            }
            .buttonStyle(.primary)
            .disabled(isWorking || code.count < Self.codeLength)

            HStack {
                Button("Use a different email") {
                    switchTo(signUp: isSigningUp)
                    focus = .email
                }
                Spacer()
                TimelineView(.periodic(from: .now, by: 1)) { context in
                    let remaining = Int(resendAvailableAt.timeIntervalSince(context.date).rounded(.up))
                    Button(remaining > 0 ? "Resend in \(remaining)s" : "Resend code", action: sendCode)
                        .disabled(remaining > 0 || isWorking)
                }
            }
            .font(.footnote)
            .foregroundStyle(Theme.textSecondary)
            .padding(.top, 4)
        }
    }

    @ViewBuilder private var errorText: some View {
        if let errorMessage {
            Text(errorMessage)
                .font(.footnote)
                .foregroundStyle(Theme.danger)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var footer: some View {
        VStack(spacing: 8) {
            Text("Trouble signing in?")
                .foregroundStyle(Theme.textFaint)
            Link(AppConfig.supportEmail, destination: AppConfig.supportURL)
        }
        .font(.footnote)
    }

    private var isValidEmail: Bool {
        let trimmed = email.trimmingCharacters(in: .whitespaces)
        return trimmed.contains("@") && trimmed.contains(".") && trimmed.count >= 5
    }

    /// Says what is missing on the sign-up form. Nil means ready.
    private var signUpProblem: String? {
        if firstName.trimmingCharacters(in: .whitespaces).isEmpty { return "Enter your first name." }
        if !isValidEmail { return "Enter a valid email address." }
        if !agreed { return "Turn on the agreement above to create your account." }
        return nil
    }

    private func sendCode() {
        guard !isWorking else { return }
        if isSigningUp, let problem = signUpProblem { errorMessage = problem; return }
        guard isValidEmail else { return }
        email = email.trimmingCharacters(in: .whitespaces).lowercased()
        isWorking = true
        errorMessage = nil
        Task {
            defer { isWorking = false }
            do {
                if isSigningUp {
                    try await model.sendSignUpCode(to: email, firstName: firstName, lastName: lastName)
                } else {
                    try await model.sendCode(to: email)
                }
                resendAvailableAt = .now.addingTimeInterval(60)
                step = .code
                focus = .code
            } catch {
                errorMessage = "We couldn't send a code. Check the email address and try again."
            }
        }
    }

    private func verify() {
        guard code.count == Self.codeLength, !isWorking else { return }
        isWorking = true
        errorMessage = nil
        Task {
            defer { isWorking = false }
            do {
                try await model.verify(email: email, code: code)
                // AppModel switches to the signed-in UI via the auth state stream.
            } catch {
                errorMessage = "That code didn't work. Check it, or tap Resend for a new one."
                code = ""
            }
        }
    }
}

private extension View {
    /// The tall rounded field used on the sign-in and sign-up forms.
    func signInField(isFocused: Bool) -> some View {
        padding(16)
            .background(Theme.cardRaised, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(isFocused ? Theme.cyan : Color(hex: 0x374151)))
    }
}

/// Plain-language summary of what the app collects and who processes it.
struct DataUseView: View {
    @Environment(\.dismiss) private var dismiss

    private static let sections: [(title: String, text: String)] = [
        ("What we keep", "Your name, email and phone number, résumés you upload, job details you enter, and your interview transcripts, scores and notes."),
        ("Who processes it", "Supabase stores your data. Google's AI scores résumés and interviews. ElevenLabs runs the AI interviewer and produces the call audio and transcript. Twilio connects phone calls. Stripe handles payments."),
        ("Free calls", "To keep free calls to 2 per person, we keep a scrambled copy of each number that gets a free call, even after the account is deleted."),
        ("Your choices", "You can delete your account and its data at any time from the Account tab. Questions: \(AppConfig.supportEmail)."),
    ]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    ForEach(Self.sections, id: \.title) { section in
                        VStack(alignment: .leading, spacing: 6) {
                            Text(section.title).font(.headline)
                            Text(section.text).font(.subheadline).foregroundStyle(Theme.textSecondary)
                        }
                        .card(padding: 16)
                    }
                }
                .padding()
            }
            .screenBackground()
            .navigationTitle("How your data is used")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        }
    }
}

/// One box per digit, backed by a hidden text field, so iOS can autofill the code from Mail.
private struct CodeField: View {
    @Binding var code: String
    let length: Int

    var body: some View {
        ZStack {
            TextField("", text: $code)
                .textContentType(.oneTimeCode)
                .keyboardType(.numberPad)
                .foregroundStyle(.clear)
                .tint(.clear)
                .frame(maxWidth: .infinity, minHeight: 58)
                .onChange(of: code) { _, newValue in
                    let digits = String(newValue.filter(\.isNumber).prefix(length))
                    if digits != newValue { code = digits }
                }
                .accessibilityLabel("Sign-in code")

            HStack(spacing: length > 6 ? 6 : 10) {
                ForEach(0..<length, id: \.self) { index in
                    let chars = Array(code)
                    let isActive = index == chars.count
                    Text(index < chars.count ? String(chars[index]) : "")
                        .font((length > 6 ? Font.title2 : Font.title).weight(.bold).monospacedDigit())
                        .frame(maxWidth: .infinity, minHeight: 54)
                        .background(Theme.cardRaised, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .strokeBorder(isActive ? Theme.cyan : Color(hex: 0x374151), lineWidth: isActive ? 2 : 1))
                }
            }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
    }
}
