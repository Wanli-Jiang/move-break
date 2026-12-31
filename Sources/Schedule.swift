import Foundation

struct ReminderSchedule: Equatable {
    static let presetIntervals = [30, 45, 60, 90]
    static let snoozeOptions = [5, 10, 15]
    static let delayOptions = [5, 10, 15, 30]
    static let defaultIntervalMinutes = 60
    static let minIntervalMinutes = 15
    static let maxIntervalMinutes = 180
    static let wakeResetThreshold: TimeInterval = 15 * 60
    static let staleLaunchThreshold: TimeInterval = 15 * 60

    var paused: Bool
    var next: Date
    var intervalMinutes: Int

    init(paused: Bool, next: Date, intervalMinutes: Int = defaultIntervalMinutes) {
        self.paused = paused
        self.next = next
        self.intervalMinutes = Self.clampInterval(intervalMinutes)
    }

    static func clampInterval(_ minutes: Int) -> Int {
        guard minutes > 0 else { return defaultIntervalMinutes }
        return min(maxIntervalMinutes, max(minIntervalMinutes, minutes))
    }

    var intervalSeconds: TimeInterval {
        TimeInterval(Self.clampInterval(intervalMinutes) * 60)
    }

    mutating func restart(at now: Date) {
        paused = false
        next = now.addingTimeInterval(intervalSeconds)
    }

    mutating func setInterval(minutes: Int, at now: Date) {
        intervalMinutes = Self.clampInterval(minutes)
        if !paused {
            next = now.addingTimeInterval(intervalSeconds)
        }
    }

    mutating func snooze(minutes: Int, at now: Date) {
        paused = false
        next = now.addingTimeInterval(TimeInterval(max(1, minutes) * 60))
    }

    mutating func delay(minutes: Int, at now: Date) {
        paused = false
        let base = max(now, next)
        next = base.addingTimeInterval(TimeInterval(max(1, minutes) * 60))
    }

    mutating func pause() {
        paused = true
    }

    func isDue(at now: Date) -> Bool {
        !paused && now >= next
    }

    mutating func normalizeAfterLaunch(storedNext: Date?, at now: Date) {
        guard let stored = storedNext, stored.timeIntervalSince1970 > 0 else {
            next = now.addingTimeInterval(intervalSeconds)
            return
        }
        if !paused && now.timeIntervalSince(stored) >= Self.staleLaunchThreshold {
            next = now.addingTimeInterval(intervalSeconds)
        } else {
            next = stored
        }
    }

    @discardableResult
    mutating func handleWake(sleptAt: Date?, at now: Date) -> Bool {
        guard !paused, let sleptAt = sleptAt else { return false }
        if now.timeIntervalSince(sleptAt) >= Self.wakeResetThreshold {
            restart(at: now)
            return true
        }
        return false
    }
}
