# MoveBreak

Read this in [Simplified Chinese](README.zh-CN.md).

A small, silent macOS menu-bar app for guided movement breaks.

- A visible, non-activating reminder card with no Dock icon and no automatic keyboard focus changes.
- Four rotating, guided ten-minute routines with step-by-step instructions and an in-app guide with public references.
- Configurable reminder intervals (30 / 45 / 60 / 90 minutes), quick snooze (5 / 10 / 15 minutes), and upcoming-reminder delay.
- Lunch pause, fresh-interval restart, and automatic reset after 15+ minutes of sleep or screen lock.
- Optional live countdown in the menu bar, Light and Dark appearance support, and active-screen positioning.
- Built-in English and Simplified Chinese interface and routines (follows macOS system language by default, or switchable anytime).
- Optional **Launch at Login**, managed by macOS.
- No accounts, analytics, advertising, extra system permissions, or in-app network requests.

## Download and run

Requirements: **macOS 13 or later**, on Apple Silicon or Intel.

1. Download the universal macOS ZIP from this repository's **Releases** page.
2. Unzip it and move **MoveBreak.app** into **Applications**.
3. Open the app. Find the walking icon (**Move**) in the menu bar; there is intentionally no Dock icon.
4. Open **Move → Open Control Panel…** for reminder controls, interval selection, countdown display, and language settings.
5. To start it when signing in, enable **Launch at Login** in the menu or Control Panel and allow the login item in macOS settings if requested.

Release packages use an **ad-hoc signature** and are **not Apple-notarized**.
macOS may block the first launch. Review the source and download origin before
following [Apple's guidance for opening an unnotarized app](https://support.apple.com/en-us/102445).
Ad-hoc signing does not establish the publisher's identity.

Verify the downloaded archive with its SHA-256 file:

```sh
shasum -a 256 -c MoveBreak-v0.2.0-macos-universal.zip.sha256
```

## Everyday controls

| Menu item | What it does |
| --- | --- |
| Open Control Panel… | Open the live status and settings panel (actions, interval, language, menu-bar countdown, login item). |
| Restart Interval (60 min) | Resume reminders and replace the next deadline with now + your chosen interval. |
| Lunch / Pause Reminders | Pause future reminders until explicitly resumed; dismiss any open break card. |
| Delay Next Reminder | Push the upcoming reminder forward by +5 / +10 / +15 / +30 minutes without pulling it earlier. |
| Start 10-Min Break Now | Open a break now and refresh the next scheduled reminder. |
| Show Active Break Card | Reopen a collapsed ongoing break without resetting its countdown. |
| Reminder Interval | Choose a 30, 45, 60, or 90 minute cadence. |
| Show Countdown in Menu Bar | Toggle live remaining minutes next to the menu-bar icon. |
| Language | Follow macOS system language, or switch immediately between English and Simplified Chinese. |
| Movement Guide & References… | Open the native in-app movement guide and clickable public health references. |
| Launch at Login | Toggle the optional macOS login item. |
| Quit MoveBreak | Quit. Login startup applies only if separately enabled. |

Inside a break card, **Snooze** defers the current routine by 5, 10, or 15 minutes without skipping it, while **Pause** only pauses that ten-minute countdown. After a ten-minute break finishes, the next full interval starts from break completion. Paused state, interval, language, and next deadline are saved locally and survive app restarts. Sleeping or locking your Mac for 15+ minutes automatically resets to a fresh interval on wake instead of popping up a stale reminder immediately.

## Movement plans

Each break contains two minutes of easy walking, three one-minute gentle mobility slots,
another four minutes of easy walking, and one minute of looking away from screens.
Themes rotate through neck/upper back, lower back/hips, wrists/forearms/shoulders, and legs/full body.

See the [full movement guide](Resources/GUIDE.en.md) ([Simplified Chinese guide](Resources/GUIDE.zh-CN.md)) and the public references
in [routines.json](Resources/routines.json). The sequence and timings are this
project's arrangement, not a clinical prescription or an endorsement from those
reference providers. Use a comfortable range of movement. Stop if a movement
causes pain, numbness, or dizziness, and follow any existing medical restrictions.

## Build locally

Build dependencies: Xcode Command Line Tools with a Swift compiler and macOS SDK,
plus Python 3 for packaging. The compiled app has no Python or third-party runtime dependency.

```sh
./scripts/build-release.sh
./.build/MoveBreak.app/Contents/MacOS/MoveBreak --self-test
python3 scripts/privacy-check.py
```

The script reads the version from `VERSION` (or an optional CLI argument such as `./scripts/build-release.sh 0.2.0`),
cross-compiles both architectures, generates `AppIcon.icns`, creates a universal app, strips
debug symbols, applies an ad-hoc signature, and writes the ZIP and SHA-256 file
to `dist/`. Build-path prefixes are remapped. ZIP entries use fixed timestamps
and contain no extended attributes or user/group identifiers.

An optional local UI startup check initializes the menu, bilingual reminder card, control panel,
and guide window off-screen using an isolated temporary preferences suite, then quits without
showing a window, enabling login startup, or changing real preferences:

```sh
./.build/MoveBreak.app/Contents/MacOS/MoveBreak --smoke-test
```

The GitHub Actions workflow builds and checks the app and retains release assets
as workflow artifacts. It does not publish a GitHub Release automatically.

## Privacy

MoveBreak stores only reminder preferences in its own local macOS preferences
domain, `org.movebreak.MoveBreak`: the next reminder timestamp, pause state,
interval length, next routine index, menu-bar countdown toggle, and language preference.
It does not read other apps, personal documents, browser data, health sensors, or credentials,
and requests no Accessibility or Screen Recording permissions. It does not transmit preferences
or usage events. Opening a reference link in a browser is always a user-initiated action.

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
