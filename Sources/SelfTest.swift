import Foundation

func runSelfTests(plan: Plan) -> Never {
    // 1. Validate bundled bilingual routines and references
    precondition(plan.routines.count == 4, "Expected 4 routines")
    precondition(!plan.references.isEmpty, "Expected public references")
    for routine in plan.routines {
        precondition(!routine.id.isEmpty)
        precondition(!routine.title.en.isEmpty && !routine.title.zhCN.isEmpty)
        precondition(routine.duration == 600 && routine.steps.count == 6)
        for step in routine.steps {
            precondition(step.seconds > 0)
            precondition(!step.title.en.isEmpty && !step.title.zhCN.isEmpty)
            precondition(!step.instruction.en.isEmpty && !step.instruction.zhCN.isEmpty)
        }
        precondition(routine.stepIndex(at: 0) == 0)
        precondition(routine.stepIndex(at: 119) == 0)
        precondition(routine.stepIndex(at: 120) == 1)
        precondition(routine.stepIndex(at: 179) == 1)
        precondition(routine.stepIndex(at: 180) == 2)
        precondition(routine.stepIndex(at: 599) == 5)
        precondition(routine.stepIndex(at: 600) == nil)
        precondition(routine.stepIndex(at: -1) == nil)
        precondition(routine.stepEnd(at: 0) == 120)
        precondition(routine.stepEnd(at: 5) == 600)
    }
    for ref in plan.references {
        precondition(!ref.name.en.isEmpty && !ref.name.zhCN.isEmpty)
        precondition(ref.url.hasPrefix("https://"))
    }

    // 2. Schedule boundaries, intervals, lunch pause, snooze, delay
    let base = Date(timeIntervalSince1970: 100_000)
    var schedule = ReminderSchedule(paused: false, next: base)
    schedule.restart(at: base)
    precondition(!schedule.isDue(at: base.addingTimeInterval(3599)))
    precondition(schedule.isDue(at: base.addingTimeInterval(3600)))

    schedule.pause()
    precondition(!schedule.isDue(at: base.addingTimeInterval(7200)))

    // Changing interval while paused keeps pause active and applies on resume
    schedule.setInterval(minutes: 45, at: base.addingTimeInterval(5000))
    precondition(schedule.paused)
    precondition(schedule.intervalMinutes == 45)
    let returnedFromLunch = base.addingTimeInterval(7200)
    schedule.restart(at: returnedFromLunch)
    precondition(!schedule.paused)
    precondition(schedule.next == returnedFromLunch.addingTimeInterval(45 * 60))
    precondition(!schedule.isDue(at: returnedFromLunch))

    // Snooze sets exact offset from now
    let snoozeStart = returnedFromLunch.addingTimeInterval(45 * 60)
    schedule.snooze(minutes: 10, at: snoozeStart)
    precondition(!schedule.paused)
    precondition(schedule.next == snoozeStart.addingTimeInterval(10 * 60))
    precondition(!schedule.isDue(at: snoozeStart.addingTimeInterval(599)))
    precondition(schedule.isDue(at: snoozeStart.addingTimeInterval(600)))

    // Delay pushes forward from max(now, next) without ever pulling earlier
    schedule.setInterval(minutes: 60, at: base)
    let tenMinLater = base.addingTimeInterval(600)
    schedule.delay(minutes: 15, at: tenMinLater)
    precondition(schedule.next == base.addingTimeInterval(75 * 60))

    // Delay when already past due shifts from now
    let overdueNow = base.addingTimeInterval(90 * 60)
    schedule.delay(minutes: 10, at: overdueNow)
    precondition(schedule.next == overdueNow.addingTimeInterval(10 * 60))

    // Interval clamping
    precondition(ReminderSchedule.clampInterval(0) == 60)
    precondition(ReminderSchedule.clampInterval(-10) == 60)
    precondition(ReminderSchedule.clampInterval(5) == 15)
    precondition(ReminderSchedule.clampInterval(999) == 180)

    // 3. Sleep/wake recovery and stale launch normalization
    var wakeSchedule = ReminderSchedule(paused: false, next: base.addingTimeInterval(1800), intervalMinutes: 60)
    let sleptAt = base.addingTimeInterval(1200)
    let shortWake = sleptAt.addingTimeInterval(5 * 60)
    precondition(!wakeSchedule.handleWake(sleptAt: sleptAt, at: shortWake))
    precondition(wakeSchedule.next == base.addingTimeInterval(1800))

    let longWake = sleptAt.addingTimeInterval(20 * 60)
    precondition(wakeSchedule.handleWake(sleptAt: sleptAt, at: longWake))
    precondition(wakeSchedule.next == longWake.addingTimeInterval(3600))

    var pausedWake = ReminderSchedule(paused: true, next: base, intervalMinutes: 60)
    precondition(!pausedWake.handleWake(sleptAt: base, at: base.addingTimeInterval(3600)))
    precondition(pausedWake.paused)

    var launchSchedule = ReminderSchedule(paused: false, next: base, intervalMinutes: 60)
    launchSchedule.normalizeAfterLaunch(storedNext: base.addingTimeInterval(-3600), at: base)
    precondition(launchSchedule.next == base.addingTimeInterval(3600))
    launchSchedule.normalizeAfterLaunch(storedNext: base.addingTimeInterval(-300), at: base)
    precondition(launchSchedule.next == base.addingTimeInterval(-300))
    launchSchedule.normalizeAfterLaunch(storedNext: base.addingTimeInterval(1200), at: base)
    precondition(launchSchedule.next == base.addingTimeInterval(1200))

    // 4. Language resolution & localization parity
    precondition(ResolvedLanguage.resolve(.english, preferredLanguages: ["zh-Hans-CN"]) == .english)
    precondition(ResolvedLanguage.resolve(.simplifiedChinese, preferredLanguages: ["en-US"]) == .simplifiedChinese)
    precondition(ResolvedLanguage.resolve(.system, preferredLanguages: ["zh-Hans-CN", "en-US"]) == .simplifiedChinese)
    precondition(ResolvedLanguage.resolve(.system, preferredLanguages: ["zh-Hant-TW"]) == .simplifiedChinese)
    precondition(ResolvedLanguage.resolve(.system, preferredLanguages: ["en-US"]) == .english)
    precondition(ResolvedLanguage.resolve(.system, preferredLanguages: ["ja-JP"]) == .english)

    for lang in [ResolvedLanguage.english, .simplifiedChinese] {
        let l10n = L10n(lang: lang)
        precondition(!l10n.cardWindowTitle.isEmpty)
        precondition(!l10n.controlsWindowTitle.isEmpty)
        precondition(!l10n.guideWindowTitle.isEmpty)
        precondition(!l10n.menuRestart(minutes: 60).isEmpty)
        precondition(!l10n.cardSnoozeOption(minutes: 10).isEmpty)
    }

    // 5. Isolated UserDefaults persistence round-trip
    let suiteName = "org.movebreak.selftest.\(UUID().uuidString)"
    defer { UserDefaults.standard.removePersistentDomain(forName: suiteName) }
    guard let tempDefaults = UserDefaults(suiteName: suiteName) else {
        fatalError("Failed to create isolated UserDefaults suite")
    }
    let store = PreferencesStore(defaults: tempDefaults)
    let savedSchedule = ReminderSchedule(paused: true, next: base.addingTimeInterval(2400), intervalMinutes: 45)
    store.saveSchedule(savedSchedule)
    store.saveNextRoutineIndex(3, count: 4)
    store.languageSetting = .english
    store.showMenuCountdown = true

    let reloaded = store.loadSchedule(at: base)
    precondition(reloaded.paused == true)
    precondition(reloaded.intervalMinutes == 45)
    precondition(Int(reloaded.next.timeIntervalSince1970) == Int(savedSchedule.next.timeIntervalSince1970))
    precondition(store.nextRoutineIndex(count: 4) == 3)
    precondition(store.languageSetting == .english)
    precondition(store.showMenuCountdown == true)

    print("PASS: bilingual routines; step boundaries; configurable intervals; snooze/delay; wake reset; language resolution; isolated preferences")
    exit(0)
}
