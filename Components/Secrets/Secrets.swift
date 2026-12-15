nonisolated enum Secrets {
    // beyerdigital Chat (Phase 1): Element's Sentry/PostHog/Rageshake telemetry endpoints
    // are intentionally disabled (set to nil) - no crash/analytics data is sent anywhere.
    // MapLibre key left as a harmless placeholder (location/map feature not set up yet).
    static let sentryDSN: String? = nil
    static let sentryRustDSN: String? = nil
    static let postHogHost: String? = nil
    static let postHogAPIKey: String? = nil
    static let rageshakeURL: String? = nil
    static let mapLibreAPIKey: String? = "your_key"

}
