import ActivityKit
import SwiftUI
import WidgetKit

// ─── OUTCALL Brand Colors ───────────────────────────────────────────────────
private extension Color {
    static let outcallGreen = Color(red: 0.18, green: 0.31, blue: 0.31)   // #2E4F4F
    static let outcallGold = Color(red: 0.91, green: 0.57, blue: 0.18)    // #E8922D (accentGold)
    static let outcallGoldLight = Color(red: 0.94, green: 0.72, blue: 0.38)
    static let outcallSuccess = Color(red: 0.37, green: 0.97, blue: 0.71) // #5FF7B6
    static let outcallWarning = Color(red: 1.00, green: 0.84, blue: 0.31) // #FFD54F
    static let outcallError = Color(red: 1.00, green: 0.32, blue: 0.32)   // #FF5252
    static let outcallCardBg = Color(red: 0.10, green: 0.10, blue: 0.10, opacity: 0.85)
}

private extension View {
    @ViewBuilder
    func outcallWidgetBackground(_ color: Color) -> some View {
        if #available(iOS 17.0, *) {
            self.containerBackground(color, for: .widget)
        } else {
            self.background(color)
        }
    }
}

private let sharedDefaults = UserDefaults(suiteName: "group.com.neo3151.huntingcalls")

// MARK: - Standard Home Screen & Lock Screen Widget

struct OutcallWidgetEntry: TimelineEntry {
    let date: Date
    let challengeTitle: String
    let streak: Int
    let solunarPeriod: String
    let solunarRating: Int
}

struct OutcallWidgetProvider: TimelineProvider {
    func placeholder(in context: Context) -> OutcallWidgetEntry {
        OutcallWidgetEntry(
            date: Date(),
            challengeTitle: "Mallard Duck — Greeting",
            streak: 5,
            solunarPeriod: "Major: 6:30 AM - 8:30 AM",
            solunarRating: 4
        )
    }

    func getSnapshot(in context: Context, completion: @escaping (OutcallWidgetEntry) -> Void) {
        completion(fetchCurrentEntry())
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<OutcallWidgetEntry>) -> Void) {
        let entry = fetchCurrentEntry()
        // Refresh every 30 minutes
        let nextUpdate = Calendar.current.date(byAdding: .minute, value: 30, to: Date()) ?? Date()
        let timeline = Timeline(entries: [entry], policy: .after(nextUpdate))
        completion(timeline)
    }

    private func fetchCurrentEntry() -> OutcallWidgetEntry {
        let defaults = sharedDefaults
        let title = defaults?.string(forKey: "widget_challenge_title") ?? "Mallard Duck — Greeting"
        let streak = defaults?.integer(forKey: "widget_streak") ?? 0
        let solunar = defaults?.string(forKey: "widget_solunar_period") ?? "Peak Wildlife: Active"
        let rating = defaults?.integer(forKey: "widget_solunar_rating") ?? 4

        return OutcallWidgetEntry(
            date: Date(),
            challengeTitle: title,
            streak: streak,
            solunarPeriod: solunar,
            solunarRating: rating
        )
    }
}

struct OutcallHomeWidgetView: View {
    let entry: OutcallWidgetEntry
    @Environment(\.widgetFamily) var family

    var body: some View {
        switch family {
        case .systemSmall:
            smallWidget
        case .systemMedium:
            mediumWidget
        case .accessoryCircular:
            circularLockScreenWidget
        case .accessoryRectangular:
            rectangularLockScreenWidget
        default:
            mediumWidget
        }
    }

    // Small Home Screen Widget
    var smallWidget: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Image(systemName: "flame.fill")
                    .foregroundStyle(Color.outcallGold)
                Text("\(entry.streak)d Streak")
                    .font(.caption.bold())
                    .foregroundStyle(Color.outcallGold)
                Spacer()
                Image(systemName: "waveform")
                    .foregroundStyle(Color.outcallSuccess)
            }

            Spacer()

            Text("DAILY CHALLENGE")
                .font(.system(size: 9, weight: .bold))
                .foregroundStyle(.secondary)

            Text(entry.challengeTitle)
                .font(.subheadline.bold())
                .foregroundStyle(.white)
                .lineLimit(2)

            Spacer()

            HStack {
                Text("Tap to Practice")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(Color.outcallGoldLight)
                Spacer()
                Image(systemName: "mic.fill")
                    .font(.system(size: 10))
                    .foregroundStyle(Color.outcallGoldLight)
            }
        }
        .padding(12)
        .outcallWidgetBackground(Color.outcallCardBg)
        .widgetURL(URL(string: "outcall://challenge"))
    }

    // Medium Home Screen Widget
    var mediumWidget: some View {
        HStack(spacing: 14) {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 6) {
                    Image(systemName: "flame.fill")
                        .foregroundStyle(Color.outcallGold)
                    Text("\(entry.streak) Day Streak")
                        .font(.subheadline.bold())
                        .foregroundStyle(Color.outcallGold)
                }

                Spacer()

                Text("TODAY'S CALL")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(.secondary)

                Text(entry.challengeTitle)
                    .font(.headline.bold())
                    .foregroundStyle(.white)
                    .lineLimit(2)

                HStack(spacing: 4) {
                    Image(systemName: "mic.circle.fill")
                        .foregroundStyle(Color.outcallSuccess)
                    Text("Ready for scoring")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            Divider().overlay(Color.white.opacity(0.15))

            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Image(systemName: "moon.stars.fill")
                        .foregroundStyle(Color.outcallGoldLight)
                    Text("Solunar")
                        .font(.caption.bold())
                        .foregroundStyle(Color.white)
                }

                Text(entry.solunarPeriod)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)

                Spacer()

                HStack(spacing: 2) {
                    ForEach(0..<5) { i in
                        Image(systemName: i < entry.solunarRating ? "star.fill" : "star")
                            .font(.system(size: 9))
                            .foregroundStyle(Color.outcallGold)
                    }
                }
            }
            .frame(width: 110)
        }
        .padding(14)
        .outcallWidgetBackground(Color.outcallCardBg)
        .widgetURL(URL(string: "outcall://challenge"))
    }

    // Lock Screen Circular Widget
    var circularLockScreenWidget: some View {
        Gauge(value: Double(min(entry.streak, 30)), in: 0...30) {
            Image(systemName: "flame.fill")
        } currentValueLabel: {
            Text("\(entry.streak)")
                .font(.system(size: 12, weight: .bold))
        }
        .gaugeStyle(.accessoryCircular)
        .outcallWidgetBackground(Color.clear)
        .widgetURL(URL(string: "outcall://challenge"))
    }

    // Lock Screen Rectangular Widget
    var rectangularLockScreenWidget: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 4) {
                Image(systemName: "flame.fill")
                Text("OUTCALL • \(entry.streak)d streak")
                    .font(.caption.bold())
            }
            Text(entry.challengeTitle)
                .font(.headline)
                .lineLimit(1)
            Text(entry.solunarPeriod)
                .font(.caption2)
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
        .outcallWidgetBackground(Color.clear)
        .widgetURL(URL(string: "outcall://challenge"))
    }
}

struct OutcallHomeWidget: Widget {
    let kind: String = "OutcallHomeWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: OutcallWidgetProvider()) { entry in
            OutcallHomeWidgetView(entry: entry)
        }
        .configurationDisplayName("OUTCALL Daily Challenge")
        .description("Keep track of your call training streak, daily challenge, and peak solunar hours.")
        .supportedFamilies([
            .systemSmall,
            .systemMedium,
            .accessoryCircular,
            .accessoryRectangular
        ])
    }
}

// MARK: - Live Activity & Dynamic Island

/// Attributes required by the `live_activities` Flutter plugin.
struct LiveActivitiesAppAttributes: ActivityAttributes, Identifiable {
    public typealias LiveDeliveryData = ContentState

    public struct ContentState: Codable, Hashable {
        var appGroupId: String?
    }

    var id = UUID()
}

extension LiveActivitiesAppAttributes {
    func prefixedKey(_ key: String) -> String {
        "\(id)_\(key)"
    }
}

private extension ActivityViewContext<LiveActivitiesAppAttributes> {
    var sharedDefaults: UserDefaults? {
        let suite = state.appGroupId ?? "group.com.neo3151.huntingcalls"
        return UserDefaults(suiteName: suite)
    }

    func string(_ key: String) -> String? {
        sharedDefaults?.string(forKey: attributes.prefixedKey(key))
    }

    func number(_ key: String) -> NSNumber? {
        sharedDefaults?.object(forKey: attributes.prefixedKey(key)) as? NSNumber
    }

    var title: String { string("title") ?? "OUTCALL" }
    var subtitle: String { string("subtitle") ?? "" }
    var status: String { string("status") ?? "session" }
    var deepLinkUrl: URL? {
        if let link = string("link"), let url = URL(string: link) {
            return url
        }
        return URL(string: "outcall://record")
    }

    var startDate: Date? {
        guard let ts = number("startedAt")?.doubleValue, ts > 0 else { return nil }
        return Date(timeIntervalSince1970: ts)
    }

    var metric: Int? { number("metric")?.intValue }
    var streak: Int? { number("streak")?.intValue }

    var progress: Double? {
        guard let p = number("progress")?.doubleValue, p >= 0 else { return nil }
        return min(p, 1)
    }

    var statusColor: Color {
        switch status {
        case "recording": return .outcallError
        case "countdown": return .outcallGold
        case "score":
            if let m = metric {
                if m >= 85 { return .outcallSuccess }
                if m >= 50 { return .outcallWarning }
                return .outcallError
            }
            return .outcallGold
        default:
            return .outcallGold
        }
    }

    var statusIcon: String {
        switch status {
        case "recording": return "mic.fill"
        case "countdown": return "timer"
        case "score": return "rosette"
        default: return "waveform"
        }
    }
}

/// Trailing slot shared by the lock-screen view and the island:
private struct TrailingStatus: View {
    let context: ActivityViewContext<LiveActivitiesAppAttributes>
    var compact = false

    var body: some View {
        if let metric = context.metric {
            VStack(alignment: .trailing, spacing: 0) {
                Text("\(metric)")
                    .font((compact ? Font.caption2 : Font.title3).bold().monospacedDigit())
                    .foregroundStyle(context.statusColor)
                if !compact && context.status == "score" {
                    Text("PTS")
                        .font(.system(size: 8, weight: .bold))
                        .foregroundStyle(.secondary)
                }
            }
        } else if let streak = context.streak, streak > 0 {
            HStack(spacing: 2) {
                Image(systemName: "flame.fill")
                    .font(compact ? .system(size: 9) : .caption)
                    .foregroundStyle(Color.outcallGold)
                Text("\(streak)")
                    .font((compact ? Font.caption2 : Font.subheadline).bold().monospacedDigit())
                    .foregroundStyle(Color.outcallGold)
            }
        } else if let start = context.startDate {
            Text(start, style: .timer)
                .font((compact ? Font.caption2 : Font.title3).monospacedDigit())
                .foregroundStyle(context.statusColor)
                .frame(maxWidth: compact ? 44 : nil)
        } else {
            Text("CALL")
                .font(.system(size: 9, weight: .bold))
                .foregroundStyle(context.statusColor)
        }
    }
}

struct OutcallLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: LiveActivitiesAppAttributes.self) { context in
            // Lock screen / notification banner presentation.
            HStack(spacing: 12) {
                ZStack {
                    Circle()
                        .fill(context.statusColor.opacity(0.18))
                        .frame(width: 44, height: 44)
                    Image(systemName: context.statusIcon)
                        .foregroundStyle(context.statusColor)
                        .font(.title3)
                }

                VStack(alignment: .leading, spacing: 2) {
                    Text(context.title)
                        .font(.headline)
                        .lineLimit(1)
                    if !context.subtitle.isEmpty {
                        Text(context.subtitle)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                    if let progress = context.progress {
                        ProgressView(value: progress)
                            .tint(context.statusColor)
                            .padding(.top, 2)
                    }
                }

                Spacer()

                TrailingStatus(context: context)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .activityBackgroundTint(Color.outcallCardBg)
            .widgetURL(context.deepLinkUrl)
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    HStack(spacing: 6) {
                        Image(systemName: context.statusIcon)
                            .foregroundStyle(context.statusColor)
                        Text(context.title)
                            .font(.subheadline.weight(.semibold))
                            .lineLimit(1)
                    }
                }
                DynamicIslandExpandedRegion(.trailing) {
                    TrailingStatus(context: context)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    VStack(alignment: .leading, spacing: 6) {
                        if !context.subtitle.isEmpty {
                            Text(context.subtitle)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                        }
                        if let progress = context.progress {
                            ProgressView(value: progress)
                                .tint(context.statusColor)
                        }
                        // Quick Action Links
                        HStack(spacing: 8) {
                            Link(destination: URL(string: "outcall://challenge")!) {
                                HStack(spacing: 3) {
                                    Image(systemName: "calendar")
                                    Text("Daily")
                                }
                                .font(.system(size: 11, weight: .semibold))
                                .padding(.horizontal, 8)
                                .padding(.vertical, 4)
                                .background(Color.outcallGold.opacity(0.18))
                                .foregroundStyle(Color.outcallGold)
                                .clipShape(Capsule())
                            }
                            Link(destination: URL(string: "outcall://leaderboard")!) {
                                HStack(spacing: 3) {
                                    Image(systemName: "trophy")
                                    Text("Rankings")
                                }
                                .font(.system(size: 11, weight: .semibold))
                                .padding(.horizontal, 8)
                                .padding(.vertical, 4)
                                .background(Color.outcallSuccess.opacity(0.18))
                                .foregroundStyle(Color.outcallSuccess)
                                .clipShape(Capsule())
                            }
                            Link(destination: URL(string: "outcall://record")!) {
                                HStack(spacing: 3) {
                                    Image(systemName: "mic")
                                    Text("Practice")
                                }
                                .font(.system(size: 11, weight: .semibold))
                                .padding(.horizontal, 8)
                                .padding(.vertical, 4)
                                .background(Color.blue.opacity(0.18))
                                .foregroundStyle(Color.blue)
                                .clipShape(Capsule())
                            }
                        }
                        .padding(.top, 2)
                    }
                }
            } compactLeading: {
                Image(systemName: context.statusIcon)
                    .foregroundStyle(context.statusColor)
            } compactTrailing: {
                TrailingStatus(context: context, compact: true)
            } minimal: {
                Image(systemName: context.statusIcon)
                    .foregroundStyle(context.statusColor)
            }
            .keylineTint(context.statusColor)
            .widgetURL(context.deepLinkUrl)
        }
    }
}

// MARK: - Widget Bundle
@main
struct OutcallWidgetBundle: WidgetBundle {
    var body: some Widget {
        OutcallLiveActivity()
        OutcallHomeWidget()
    }
}
