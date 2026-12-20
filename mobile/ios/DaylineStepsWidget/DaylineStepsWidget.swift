import WidgetKit
import SwiftUI

private let daylineGroup = "group.com.dayline.mobile"

struct DaylineStepEntry: TimelineEntry {
    let date: Date
    let steps: Int
    let goal: Int
    let lastUpdated: String
}

struct DaylineStepProvider: TimelineProvider {
    func placeholder(in context: Context) -> DaylineStepEntry {
        DaylineStepEntry(date: .now, steps: 6248, goal: 10000, lastUpdated: "")
    }

    func getSnapshot(in context: Context, completion: @escaping (DaylineStepEntry) -> Void) {
        completion(loadEntry())
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<DaylineStepEntry>) -> Void) {
        let entry = loadEntry()
        // iOS controls when timelines are refreshed; this is a requested refresh, not a deadline.
        completion(Timeline(entries: [entry], policy: .after(Date.now.addingTimeInterval(30 * 60))))
    }

    private func loadEntry() -> DaylineStepEntry {
        let defaults = UserDefaults(suiteName: daylineGroup)
        let formatter = DateFormatter()\n        formatter.calendar = Calendar.current\n        formatter.locale = Locale(identifier: "en_US_POSIX")\n        formatter.timeZone = TimeZone.current\n        formatter.dateFormat = "yyyy-MM-dd"\n        let dayKey = formatter.string(from: .now)
        let storedDay = defaults?.string(forKey: "dayline_steps_date") ?? ""
        let count = storedDay == dayKey ? defaults?.integer(forKey: "dayline_steps_today") ?? 0 : 0
        let goal = max(defaults?.integer(forKey: "dayline_steps_goal") ?? 10000, 1)
        return DaylineStepEntry(date: .now, steps: count, goal: goal,
                                lastUpdated: defaults?.string(forKey: "dayline_steps_updated") ?? "")
    }
}

struct DaylineStepWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: DaylineStepEntry

    var body: some View {
        switch family {
        case .accessoryCircular:
            Gauge(value: min(Double(entry.steps), Double(entry.goal)), in: 0...Double(entry.goal)) {
                Image(systemName: "figure.walk")
            } currentValueLabel: {
                Text(entry.steps.formatted(.number.notation(.compactName)))
            }
            .gaugeStyle(.accessoryCircular)
            .widgetLabel { Text("из \(entry.goal.formatted())") }
        case .accessoryRectangular:
            VStack(alignment: .leading, spacing: 3) {
                Label("Dayline · Шаги", systemImage: "figure.walk")
                Text("\(entry.steps.formatted()) / \(entry.goal.formatted())")
                    .font(.headline)
                ProgressView(value: Double(entry.steps), total: Double(entry.goal))
            }
        default:
            VStack(alignment: .leading, spacing: 6) {
                Label("DAYLINE", systemImage: "figure.walk").font(.caption.bold())
                Text(entry.steps.formatted()).font(.system(size: 28, weight: .bold, design: .rounded))
                ProgressView(value: Double(entry.steps), total: Double(entry.goal))
                Text("Цель \(entry.goal.formatted()) шагов").font(.caption)
            }
            .padding()
            .containerBackground(.ultraThinMaterial, for: .widget)
        }
    }
}

@main
struct DaylineStepsWidget: Widget {
    let kind = "DaylineStepsWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: DaylineStepProvider()) { entry in
            DaylineStepWidgetView(entry: entry)
        }
        .configurationDisplayName("Dayline — шаги")
        .description("Прогресс шагов за сегодня.")
        .supportedFamilies([.accessoryCircular, .accessoryRectangular, .systemSmall, .systemMedium])
    }
}
