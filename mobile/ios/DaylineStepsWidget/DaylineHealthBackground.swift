import Foundation
import HealthKit
import WidgetKit

final class DaylineHealthBackground {
    static let shared = DaylineHealthBackground()

    private let store = HKHealthStore()
    private let appGroup = "group.com.dayline.mobile"
    private var observerStarted = false

    private init() {}

    func start() {
        guard HKHealthStore.isHealthDataAvailable(),
              let stepType = HKObjectType.quantityType(forIdentifier: .stepCount),
              !observerStarted else { return }

        observerStarted = true
        store.enableBackgroundDelivery(for: stepType, frequency: .hourly) { _, _ in }

        let query = HKObserverQuery(sampleType: stepType, predicate: nil) { [weak self] _, completion, _ in
            guard let self else {
                completion()
                return
            }
            self.refreshToday {
                completion()
            }
        }
        store.execute(query)
        refreshToday {}
    }

    private func refreshToday(completion: @escaping () -> Void) {
        guard let stepType = HKObjectType.quantityType(forIdentifier: .stepCount) else {
            completion()
            return
        }

        let now = Date()
        let start = Calendar.current.startOfDay(for: now)
        let predicate = HKQuery.predicateForSamples(withStart: start, end: now, options: .strictStartDate)
        let query = HKStatisticsQuery(
            quantityType: stepType,
            quantitySamplePredicate: predicate,
            options: .cumulativeSum
        ) { [weak self] _, statistics, _ in
            guard let self else {
                completion()
                return
            }

            let count = Int(statistics?.sumQuantity()?.doubleValue(for: HKUnit.count()) ?? 0)
            let formatter = DateFormatter()
            formatter.locale = Locale(identifier: "en_US_POSIX")
            formatter.timeZone = TimeZone.current
            formatter.dateFormat = "yyyy-MM-dd"
            let defaults = UserDefaults(suiteName: self.appGroup)
            defaults?.set(formatter.string(from: now), forKey: "dayline_steps_date")
            defaults?.set(count, forKey: "dayline_steps_today")
            defaults?.set(max(defaults?.integer(forKey: "dayline_steps_goal") ?? 10000, 1), forKey: "dayline_steps_goal")
            defaults?.set(ISO8601DateFormatter().string(from: now), forKey: "dayline_steps_updated")

            DispatchQueue.main.async {
                if #available(iOS 14.0, *) {
                    WidgetCenter.shared.reloadAllTimelines()
                }
                completion()
            }
        }
        store.execute(query)
    }
}
