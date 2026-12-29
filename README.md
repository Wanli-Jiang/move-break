# MoveBreak

A small, silent macOS menu-bar app for hourly movement breaks.

- A visible reminder card without a Dock icon or automatic keyboard focus changes.
- Four rotating, guided ten-minute routines with step-by-step instructions.
- Pause reminders for lunch, then restart a fresh sixty-minute interval.
- Pause, resume, or hide an ongoing break countdown.
- Show the next reminder time in the menu.
- Optional **Launch at Login**, managed by macOS.
- No accounts, analytics, advertising, or in-app network requests.

The interface and exercise instructions are currently in Simplified Chinese.
Windows and additional interface languages are not implemented.

## Download and run

Requirements: **macOS 13 or later**, on Apple Silicon or Intel.

1. Download the universal macOS ZIP from this repository's **Releases** page.
2. Unzip it and move **MoveBreak.app** into **Applications**.
3. Open the app. Find **活动** in the menu bar; there is intentionally no Dock icon.
4. Open **活动 → 打开控制面板** for the reminder controls.
5. To start it when signing in, enable **活动 → 登录后启动** and allow the login item in macOS settings if requested.

Release packages use an **ad-hoc signature** and are **not Apple-notarized**.
macOS may block the first launch. Review the source and download origin before
following [Apple's guidance for opening an unnotarized app](https://support.apple.com/en-us/102445).
Ad-hoc signing does not establish the publisher's identity.

Verify the downloaded archive with its SHA-256 file:

```sh
shasum -a 256 -c MoveBreak-v0.1.0-macos-universal.zip.sha256
```

## Everyday controls

| Menu item | What it does |
| --- | --- |
| 重新计时：60 分钟后提醒 | Resume reminders and replace the next deadline with now + 60 minutes. |
| 午休 / 暂停提醒 | Pause reminders until explicitly resumed; dismiss the current break. |
| 现在活动 10 分钟 | Open a break now and schedule the next hourly reminder. |
| 显示本次活动卡片 | Reopen an ongoing break without resetting its progress. |
| 查看完整活动计划 | Open the bundled Chinese movement guide. |
| 登录后启动 | Toggle the optional macOS login item. |
| 退出 MoveBreak | Quit. Login startup applies only if separately enabled. |

The pause button **inside a break card** only pauses that ten-minute countdown.
The **menu-bar pause** pauses future reminders. Paused reminder state and the next
deadline are saved locally and survive an app restart. Resuming after lunch starts
a new hour rather than replaying missed reminders.

## Movement plans

Each break contains two minutes of walking, three one-minute movement slots,
another four minutes of walking, and one minute of looking away from screens.
Themes rotate through shoulders/neck, waist/hips, hands/forearms, and legs.

See the [full movement guide](Resources/GUIDE.zh-CN.md) and the public references
in [routines.json](Resources/routines.json). The sequence and timings are this
project's arrangement, not a clinical prescription or an endorsement from those
reference providers. Use a comfortable range of movement. Stop if a movement
causes pain, numbness, or dizziness, and follow any existing medical restrictions.

## Build locally

Build dependencies: Xcode Command Line Tools with a Swift compiler and macOS SDK,
plus Python 3 for packaging. The compiled app has no Python or third-party runtime dependency.

```sh
./scripts/build-release.sh 0.1.0
./.build/MoveBreak.app/Contents/MacOS/MoveBreak --self-test
python3 scripts/privacy-check.py
```

The script cross-compiles both architectures, creates a universal app, strips
debug symbols, applies an ad-hoc signature, and writes the ZIP and SHA-256 file
to `dist/`. Build-path prefixes are remapped. ZIP entries use fixed timestamps
and contain no extended attributes or user/group identifiers.

An optional local UI startup check initializes the menu and hidden reminder card,
then quits without showing a reminder, enabling login startup, or changing reminder preferences:

```sh
./.build/MoveBreak.app/Contents/MacOS/MoveBreak --smoke-test
```

The GitHub Actions workflow builds and checks the app and retains release assets
as workflow artifacts. It does not publish a GitHub Release automatically.

## Privacy

MoveBreak stores only reminder preferences in its own local macOS preferences
domain, `org.movebreak.MoveBreak`: the next reminder timestamp, pause state,
and next routine index. It does not read other apps, personal documents,
browser data, health sensors, or credentials. It does not transmit preferences
or usage events. Opening a reference link in a browser is a user-initiated action.

The repository and release packages contain no personal settings, existing app
data, developer certificates, or local logs. The packaging check also scans
for common home-directory paths, private addresses, credentials, and optionally
additional private strings supplied from outside the repository.

Like any GitHub project, the repository owner, GitHub activity, and release
uploader account are visible to people who can access the repository. Source
and archive sanitization cannot conceal GitHub account ownership.

## License

[MIT + No Capture License (MITNC-1.1)](LICENSE), SPDX identifier
`LicenseRef-MITNC-1.1`. This is a source-available license with exclusions; see
[the upstream license](https://github.com/the-shop/mitnc/blob/v1.1/LICENSE)
for its terms. Linked reference material remains with its respective owners; no third-party
exercise illustrations, recordings, or full articles are bundled.
