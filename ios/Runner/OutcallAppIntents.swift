import AppIntents
import Foundation

// MARK: - App Intents (Siri, Shortcuts & Action Button)

@available(iOS 16.0, *)
struct StartCallPracticeIntent: AppIntent {
    static var title: LocalizedStringResource = "Start Hunting Call Practice"
    static var description = IntentDescription("Immediately opens OUTCALL into active hunting call recording mode.")

    static var openAppWhenRun: Bool = true

    @MainActor
    func perform() async throws -> some IntentResult {
        if let url = URL(string: "outcall://record") {
            await UIApplication.shared.open(url)
        }
        return .result()
    }
}

@available(iOS 16.0, *)
struct StartDailyChallengeIntent: AppIntent {
    static var title: LocalizedStringResource = "Start Today's Daily Challenge"
    static var description = IntentDescription("Opens today's featured wildlife hunting call challenge.")

    static var openAppWhenRun: Bool = true

    @MainActor
    func perform() async throws -> some IntentResult {
        if let url = URL(string: "outcall://challenge") {
            await UIApplication.shared.open(url)
        }
        return .result()
    }
}

@available(iOS 16.0, *)
struct ViewGlobalRankingsIntent: AppIntent {
    static var title: LocalizedStringResource = "View Hunting Leaderboards"
    static var description = IntentDescription("Opens the global OUTCALL leaderboard rankings.")

    static var openAppWhenRun: Bool = true

    @MainActor
    func perform() async throws -> some IntentResult {
        if let url = URL(string: "outcall://leaderboard") {
            await UIApplication.shared.open(url)
        }
        return .result()
    }
}

// MARK: - App Shortcuts Provider

@available(iOS 16.0, *)
struct OutcallShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: StartCallPracticeIntent(),
            phrases: [
                "Practice hunting call in \(.applicationName)",
                "Start call practice with \(.applicationName)",
                "Record a call on \(.applicationName)"
            ],
            shortTitle: "Practice Call",
            systemImageName: "mic.fill"
        )
        AppShortcut(
            intent: StartDailyChallengeIntent(),
            phrases: [
                "Start daily challenge in \(.applicationName)",
                "Today's call challenge on \(.applicationName)"
            ],
            shortTitle: "Daily Challenge",
            systemImageName: "calendar"
        )
        AppShortcut(
            intent: ViewGlobalRankingsIntent(),
            phrases: [
                "Show hunting leaderboards in \(.applicationName)",
                "Check rankings on \(.applicationName)"
            ],
            shortTitle: "Rankings",
            systemImageName: "trophy.fill"
        )
    }
}
