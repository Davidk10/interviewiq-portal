import Foundation

enum AppConfig {
    static let supabaseURL = URL(string: "https://vadpkpvbtybsfsygarup.supabase.co")!
    // Publishable key (same as the web portal). Public by design; Row Level Security protects the data.
    static let supabaseAnonKey = "sb_publishable_wbT3JA6f-U7PUkCm1uRJxg_RmaGRiD1"

    /// Must match Supabase → Authentication → Sign In / Providers → Email → "Email OTP Length".
    static let signInCodeLength = 8

    static let supportEmail = "Support@Kestechgroup.com"
    static let supportURL = URL(string: "mailto:Support@Kestechgroup.com")!
}
