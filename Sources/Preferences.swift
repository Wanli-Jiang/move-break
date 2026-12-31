import Foundation

final class PreferencesStore {
    private enum Key {
        static let nextRoutine = "nextRoutine"
        static let remindersPaused = "remindersPaused"
        static let nextReminderAt = "nextReminderAt"
        static let intervalMinutes = "intervalMinutes"
        static let language = "language"
        static let showMenuCountdown = "showMenuCountdown"
    }

    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    func loadSchedule(at now: Date) -> ReminderSchedule {
        let interval = ReminderSchedule.clampInterval(defaults.integer(forKey: Key.intervalMinutes))
        let paused = defaults.bool(forKey: Key.remindersPaused)
        let storedRaw = defaults.double(forKey: Key.nextReminderAt)
        let storedDate = storedRaw > 0 ? Date(timeIntervalSince1970: storedRaw) : nil
        var schedule = ReminderSchedule(paused: paused, next: now, intervalMinutes: interval)
        schedule.normalizeAfterLaunch(storedNext: storedDate, at: now)
        return schedule
    }

    func saveSchedule(_ schedule: ReminderSchedule) {
        defaults.set(schedule.paused, forKey: Key.remindersPaused)
        defaults.set(schedule.next.timeIntervalSince1970, forKey: Key.nextReminderAt)
        defaults.set(ReminderSchedule.clampInterval(schedule.intervalMinutes), forKey: Key.intervalMinutes)
    }

    func nextRoutineIndex(count: Int) -> Int {
        guard count > 0 else { return 0 }
        return max(0, defaults.integer(forKey: Key.nextRoutine)) % count
    }

    func saveNextRoutineIndex(_ index: Int, count: Int) {
        guard count > 0 else { return }
        let normalized = ((index % count) + count) % count
        defaults.set(normalized, forKey: Key.nextRoutine)
    }

    var languageSetting: LanguageSetting {
        get {
            guard let raw = defaults.string(forKey: Key.language),
                  let setting = LanguageSetting(rawValue: raw) else {
                return .system
            }
            return setting
        }
        set {
            defaults.set(newValue.rawValue, forKey: Key.language)
        }
    }

    var showMenuCountdown: Bool {
        get { defaults.bool(forKey: Key.showMenuCountdown) }
        set { defaults.set(newValue, forKey: Key.showMenuCountdown) }
    }
}
