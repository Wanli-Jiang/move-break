#!/bin/bash
set -euo pipefail
umask 022

ROOT=$(cd -- "$(dirname -- "$0")/.." && pwd -P)
DEFAULT_VERSION=$(tr -d '[:space:]' < "$ROOT/VERSION")
VERSION=${1:-$DEFAULT_VERSION}
if [[ ! "$VERSION" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
    echo 'Version must use the form 0.2.0' >&2
    exit 2
fi

SDK=$(xcrun --show-sdk-path)
WORK=$(mktemp -d /private/tmp/move-break-build.XXXXXX)
trap 'rm -rf -- "$WORK"' EXIT
mkdir -p "$WORK/Sources" "$ROOT/.build" "$ROOT/dist"
cp "$ROOT"/Sources/*.swift "$WORK/Sources/"
cp "$ROOT/scripts/make-icon.swift" "$WORK/make-icon.swift"
cd "$WORK"

SOURCES=(Sources/*.swift)
for ARCH in arm64 x86_64; do
    xcrun swiftc -O -whole-module-optimization -module-name MoveBreak \
        -target "$ARCH-apple-macos13.0" -sdk "$SDK" \
        -framework AppKit -framework ServiceManagement \
        -file-prefix-map "$WORK=/build/move-break" \
        -file-prefix-map "$ROOT=/src/move-break" \
        -debug-prefix-map "$WORK=/build/move-break" \
        -debug-prefix-map "$ROOT=/src/move-break" \
        "${SOURCES[@]}" -o "$WORK/MoveBreak-$ARCH"
done

xcrun swiftc -O -sdk "$SDK" \
    -framework CoreGraphics -framework ImageIO -framework UniformTypeIdentifiers \
    "$WORK/make-icon.swift" -o "$WORK/make-icon"
"$WORK/make-icon" "$WORK/AppIcon.iconset"

APP="$ROOT/.build/MoveBreak.app"
rm -rf -- "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
xcrun lipo -create "$WORK/MoveBreak-arm64" "$WORK/MoveBreak-x86_64" \
    -output "$APP/Contents/MacOS/MoveBreak"
xcrun strip -S -x "$APP/Contents/MacOS/MoveBreak"
iconutil -c icns "$WORK/AppIcon.iconset" -o "$APP/Contents/Resources/AppIcon.icns"
cp "$ROOT/Resources/routines.json" \
   "$ROOT/Resources/GUIDE.en.md" \
   "$ROOT/Resources/GUIDE.zh-CN.md" \
   "$ROOT/LICENSE" \
   "$APP/Contents/Resources/"

python3 - "$APP" "$VERSION" <<'PY'
from pathlib import Path
import plistlib
import sys

app, version = Path(sys.argv[1]), sys.argv[2]
info = {
    'CFBundleName': 'MoveBreak',
    'CFBundleDisplayName': 'MoveBreak',
    'CFBundleIdentifier': 'org.movebreak.MoveBreak',
    'CFBundleVersion': version,
    'CFBundleShortVersionString': version,
    'CFBundleExecutable': 'MoveBreak',
    'CFBundleIconFile': 'AppIcon',
    'CFBundlePackageType': 'APPL',
    'LSMinimumSystemVersion': '13.0',
    'LSUIElement': True,
    'LSMultipleInstancesProhibited': True,
    'NSHighResolutionCapable': True,
    'NSHumanReadableCopyright': 'MoveBreak contributors',
}
(app / 'Contents/Info.plist').write_bytes(plistlib.dumps(info))
PY

find "$APP" -type d -exec chmod 755 {} +
find "$APP" -type f -exec chmod 644 {} +
chmod 755 "$APP/Contents/MacOS/MoveBreak"
codesign --force --sign - --identifier org.movebreak.MoveBreak "$APP"
codesign --verify --strict "$APP"
"$APP/Contents/MacOS/MoveBreak" --self-test

python3 - "$APP" "$ROOT/dist" "$VERSION" <<'PY'
from pathlib import Path
import hashlib
import stat
import sys
import zipfile

app, output, version = Path(sys.argv[1]), Path(sys.argv[2]), sys.argv[3]
archive = output / f'MoveBreak-v{version}-macos-universal.zip'
with zipfile.ZipFile(archive, 'w', compression=zipfile.ZIP_DEFLATED, compresslevel=9) as bundle:
    for path in sorted(app.rglob('*')):
        if path.is_symlink():
            raise RuntimeError('Unexpected symbolic link in application')
        if not path.is_file():
            continue
        name = path.relative_to(app.parent).as_posix()
        entry = zipfile.ZipInfo(name, date_time=(2020, 1, 1, 0, 0, 0))
        entry.create_system = 3
        mode = 0o755 if path.name == 'MoveBreak' else 0o644
        entry.external_attr = (stat.S_IFREG | mode) << 16
        entry.compress_type = zipfile.ZIP_DEFLATED
        entry.extra = b''
        bundle.writestr(entry, path.read_bytes())
digest = hashlib.sha256(archive.read_bytes()).hexdigest()
archive.with_suffix(archive.suffix + '.sha256').write_text(digest + '  ' + archive.name + '\n')
print('Built:', archive.name)
print('SHA-256:', digest)
PY

python3 "$ROOT/scripts/privacy-check.py"
