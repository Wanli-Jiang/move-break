import Foundation

struct L10n {
    let lang: ResolvedLanguage

    private var isZH: Bool { lang == .simplifiedChinese }

    // Status bar
    var statusTitleActive: String { isZH ? "活动" : "Move" }
    var statusTitlePaused: String { isZH ? "活动·暂停" : "Paused" }
    var statusAccessibility: String { isZH ? "活动提醒" : "MoveBreak reminder" }

    func statusTitleCountdown(minutes: Int) -> String {
        isZH ? "活动 \(minutes)m" : "\(minutes)m"
    }

    func statusTitleBreakRunning(clock: String) -> String {
        isZH ? "活动 \(clock)" : clock
    }

    // Menu items
    var menuPausedStatus: String {
        isZH ? "提醒已暂停：回来后点“重新计时”" : "Reminders paused — click Restart when back"
    }

    func menuNextStatus(timeText: String, minutes: Int) -> String {
        isZH
            ? "下次提醒 \(timeText)（约 \(minutes) 分钟后）"
            : "Next reminder at \(timeText) (in ~\(minutes) min)"
    }

    func menuBreakInProgress(clock: String) -> String {
        isZH ? "本轮活动进行中：剩余 \(clock)" : "Break in progress: \(clock) remaining"
    }

    func menuBreakPaused(clock: String) -> String {
        isZH ? "本轮活动已暂停：剩余 \(clock)" : "Break paused: \(clock) remaining"
    }

    var menuOpenControls: String { isZH ? "打开控制面板…" : "Open Control Panel…" }

    func menuRestart(minutes: Int) -> String {
        isZH ? "重新计时：\(minutes) 分钟后提醒" : "Restart Interval (\(minutes) min)"
    }

    var menuPauseReminders: String { isZH ? "午休 / 暂停提醒" : "Lunch / Pause Reminders" }

    func menuResumeReminders(minutes: Int) -> String {
        isZH ? "继续提醒：从现在计 \(minutes) 分钟" : "Resume Reminders (\(minutes) min)"
    }

    var menuDelaySubmenu: String { isZH ? "延后下次提醒" : "Delay Next Reminder" }

    func menuDelayOption(minutes: Int) -> String {
        isZH ? "延后 +\(minutes) 分钟" : "+\(minutes) minutes"
    }

    var menuRemindNow: String { isZH ? "现在活动 10 分钟" : "Start 10-Min Break Now" }
    var menuReopenCard: String { isZH ? "显示本次活动卡片" : "Show Active Break Card" }
    var menuIntervalSubmenu: String { isZH ? "提醒间隔" : "Reminder Interval" }

    func menuIntervalOption(minutes: Int) -> String {
        isZH ? "每 \(minutes) 分钟" : "Every \(minutes) min"
    }

    var menuShowCountdown: String { isZH ? "菜单栏显示倒计时" : "Show Countdown in Menu Bar" }
    var menuLanguageSubmenu: String { isZH ? "语言 / Language" : "Language / 语言" }
    var menuLanguageSystem: String { isZH ? "跟随系统" : "Follow System" }
    var menuLanguageEnglish: String { "English" }
    var menuLanguageChinese: String { "简体中文" }
    var menuOpenGuide: String { isZH ? "完整活动计划与参考…" : "Movement Guide & References…" }
    var menuLaunchAtLogin: String { isZH ? "登录后启动" : "Launch at Login" }
    var menuQuit: String { isZH ? "退出 MoveBreak" : "Quit MoveBreak" }

    // Reminder card
    var cardWindowTitle: String {
        isZH ? "活动提醒 · 10 分钟具体计划" : "MoveBreak · 10-Minute Guided Routine"
    }

    func cardBadge(index: Int, total: Int) -> String {
        isZH
            ? "定时活动 · 第 \(index + 1) / \(total) 组 · 全程静音"
            : "Movement Break · Routine \(index + 1) of \(total) · Silent"
    }

    var cardReadyPhase: String {
        isZH
            ? "先看一遍步骤，再离开屏幕；动作做完即可休息，不必凑满次数。"
            : "Glance through the steps, then step away from the screen. Rest once reps feel complete."
    }

    var cardFooterSummary: String {
        isZH
            ? "每组 10 分钟：6 分钟慢走 + 3 分钟分部位活动 + 1 分钟远眺"
            : "10 minutes total: 6 min easy walking + 3 min gentle mobility + 1 min distant gaze"
    }

    var cardSafety: String {
        isZH
            ? "轻柔、无痛、不憋气；出现疼痛、麻木或头晕就停止。\n使用稳固椅子或桌沿；有医嘱限制时按医嘱调整。"
            : "Stay gentle, pain-free, and breathe naturally; stop if you feel pain, numbness, or dizziness.\nUse a sturdy chair or desk edge and follow any existing medical restrictions."
    }

    var cardStartButton: String { isZH ? "开始活动 · 10 分钟" : "Start 10-Min Break" }
    var cardSwitchButton: String { isZH ? "换一组" : "Switch Routine" }
    var cardSnoozeButton: String { isZH ? "延后" : "Snooze" }

    func cardSnoozeOption(minutes: Int) -> String {
        isZH ? "延后 \(minutes) 分钟" : "Snooze \(minutes) min"
    }

    var cardSkipButton: String { isZH ? "本次跳过" : "Skip" }
    var cardPauseButton: String { isZH ? "暂停计时" : "Pause" }
    var cardResumeButton: String { isZH ? "继续计时" : "Resume" }
    var cardHideButton: String { isZH ? "收起卡片" : "Hide Card" }
    var cardStopButton: String { isZH ? "停止本次" : "End Break" }
    var cardDoneButton: String { isZH ? "完成并关闭" : "Done & Close" }

    var cardPausedPhase: String {
        isZH ? "已暂停；准备好后点“继续计时”。" : "Paused — click Resume when ready."
    }

    func cardRunningPhase(stepIndex: Int, stepCount: Int, title: String, remaining: String) -> String {
        isZH
            ? "第 \(stepIndex + 1)/\(stepCount) 步：\(title) · 本步剩余 \(remaining)"
            : "Step \(stepIndex + 1) of \(stepCount): \(title) · \(remaining) left"
    }

    var cardFinishedHeadline: String { isZH ? "本次活动完成" : "Break Complete" }
    var cardFinishedPhase: String {
        isZH ? "肩膀放松，确认身体舒适后再继续工作。" : "Relax your shoulders and make sure you feel comfortable before returning to work."
    }

    func cardFinishedClock(durationMinutes: Int) -> String {
        isZH ? "\(durationMinutes) 分钟 ✓" : "\(durationMinutes) min ✓"
    }

    func cardFinishedFooter(nextTitle: String, intervalMinutes: Int) -> String {
        isZH
            ? "已重新计 \(intervalMinutes) 分钟 · 下次轮换到：\(nextTitle)"
            : "Next reminder in \(intervalMinutes) min · Up next: \(nextTitle)"
    }

    // Control panel
    var controlsWindowTitle: String {
        isZH ? "MoveBreak · 控制面板" : "MoveBreak · Control Panel"
    }

    var controlsHeading: String { isZH ? "活动提醒控制面板" : "MoveBreak Controls" }

    func controlsPausedBody(intervalMinutes: Int) -> String {
        isZH
            ? "提醒已暂停\n回来后点“重新计时”，再完整等 \(intervalMinutes) 分钟。"
            : "Reminders are paused.\nClick Restart when you return to begin a fresh \(intervalMinutes)-minute interval."
    }

    func controlsActiveBody(nextLine: String, intervalMinutes: Int) -> String {
        isZH
            ? "\(nextLine)\n每 \(intervalMinutes) 分钟活动 10 分钟 · 全程静音 · 休眠超过 15 分钟自动重置"
            : "\(nextLine)\n10-minute break every \(intervalMinutes) min · Silent · Resets after 15+ min away"
    }

    func controlsPauseButton(paused: Bool, intervalMinutes: Int) -> String {
        if paused {
            return isZH ? "继续提醒（\(intervalMinutes) 分钟后）" : "Resume (\(intervalMinutes) min)"
        }
        return isZH ? "午休 / 暂停提醒" : "Lunch / Pause"
    }

    var controlsDelay10Button: String { isZH ? "延后 +10 分钟" : "Delay +10 min" }
    var controlsIntervalLabel: String { isZH ? "提醒间隔" : "Interval" }
    var controlsLanguageLabel: String { isZH ? "界面语言" : "Language" }
    var controlsCountdownCheckbox: String { isZH ? "在菜单栏显示剩余时间" : "Show countdown in menu bar" }
    var controlsLoginCheckbox: String { isZH ? "登录 macOS 时自动启动" : "Launch MoveBreak at login" }
    var controlsGuideButton: String { isZH ? "查看完整计划与参考…" : "Movement Guide & References…" }
    var controlsHint: String {
        isZH
            ? "吃饭或离席前暂停，回来后点重新计时；息屏/休眠超过 15 分钟会自动重新计时。\n关闭此面板仍会继续提醒；卡片内的暂停仅控制本轮 10 分钟。"
            : "Pause before lunch and restart when back; sleeping or locking for 15+ min resets automatically.\nClosing this panel keeps reminders active; pausing inside a card only pauses that break."
    }

    // Login error alert
    var loginAlertTitle: String {
        isZH ? "无法更改登录启动设置" : "Could Not Update Launch at Login"
    }

    var loginAlertBody: String {
        isZH
            ? "请将 MoveBreak 放入 Applications 文件夹后重试，并检查系统设置中的登录项。"
            : "Move MoveBreak.app into your Applications folder and try again, then check Login Items in System Settings."
    }

    // Guide window
    var guideWindowTitle: String {
        isZH ? "MoveBreak · 完整活动计划与参考资料" : "MoveBreak · Movement Guide & References"
    }

    var guideHeading: String { isZH ? "10 分钟温和活动计划" : "10-Minute Gentle Movement Guide" }

    var guideIntro: String {
        isZH
            ? "四组动作依次循环，每组包含 2 分钟慢走热身、3 个各 1 分钟分部位动作、4 分钟离屏慢走和 1 分钟远眺。动作保持舒适范围，做完建议次数即可自然休息；出现疼痛、麻木或头晕请立即停止。"
            : "Four routines rotate in order: 2 minutes of easy walking, three 1-minute mobility slots, 4 minutes of screen-free walking, and 1 minute of distant gazing. Stay within a comfortable range and stop immediately if you feel pain, numbness, or dizziness."
    }

    var guideOpenMarkdown: String { isZH ? "打开 Markdown 原文" : "Open Markdown File" }
    var guideEyeRestHeading: String { isZH ? "20-20-20 护眼提示" : "20-20-20 Eye Rest Note" }

    var guideEyeRestBody: String {
        isZH
            ? "眼睛不必等到整点提醒才休息。AAO 建议：每用眼 20 分钟，看向约 6 米（20 英尺）外的物体至少 20 秒。MoveBreak 仅按你设定的提醒间隔运作，不增加额外弹窗。"
            : "Your eyes do not have to wait for each scheduled break. The AAO recommends looking at something at least 20 feet (~6 meters) away for at least 20 seconds every 20 minutes. MoveBreak keeps its own cadence without adding extra popups."
    }

    var guideReferencesHeading: String { isZH ? "公开参考资料" : "Public References" }

    var guideReferencesNote: String {
        isZH
            ? "以下公开健康资料支持温和活动与用眼休息；本应用的四组轮换与时间编排并非机构临床处方或背书。点击条目将在默认浏览器中打开。"
            : "These public health references inform gentle movement and eye rest; MoveBreak's routine sequence and timings are this project's own arrangement, not a clinical prescription or endorsement. Click any item to open it in your browser."
    }

    var guideResourceBasename: String { isZH ? "GUIDE.zh-CN" : "GUIDE.en" }
}
