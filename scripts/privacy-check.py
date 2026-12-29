#!/usr/bin/env python3
"""Check public sources and release ZIP contents without printing matched secrets."""
from pathlib import Path
import json
import os
import re
import sys
import zipfile

ROOT = Path(__file__).resolve().parent.parent
PATTERNS = {
    'personal home path': rb'/(?:Users|home)/[A-Za-z0-9_.-]+/',
    'private IPv4 address': rb'\b(?:10\.(?:\d{1,3}\.){2}\d{1,3}|192\.168\.\d{1,3}\.\d{1,3}|172\.(?:1[6-9]|2\d|3[01])\.\d{1,3}\.\d{1,3})\b',
    'private key': rb'-----BEGIN (?:RSA |EC |OPENSSH |DSA )?PRIVATE KEY-----',
    'GitHub credential': rb'\bgh[pousr]_[A-Za-z0-9]{20,}\b',
    'long-lived GitHub credential': rb'\bgithub_pat_[A-Za-z0-9_]{25,}\b',
    'cloud access key': rb'\b(?:AKIA|ASIA)[A-Z0-9]{16}\b',
    'internal hostname': rb'\b[A-Za-z0-9.-]+\.(?:internal|corp|localdomain)\b',
}
private_words = []
extra = os.environ.get('MOVEBREAK_PRIVATE_WORDS_FILE')
if extra:
    private_words = [str(word).lower().encode() for word in json.loads(Path(extra).read_text()) if word]

failures = []
def check(label, data):
    for description, expression in PATTERNS.items():
        if re.search(expression, data, re.IGNORECASE):
            failures.append((label, description))
    lower = data.lower()
    if any(word in lower for word in private_words):
        failures.append((label, 'external private-string blocklist'))

count = 0
for path in sorted(ROOT.rglob('*')):
    if not path.is_file() or any(part in {'.git', '.build', 'dist', '__pycache__'} for part in path.relative_to(ROOT).parts):
        continue
    check(path.relative_to(ROOT).as_posix(), path.read_bytes())
    count += 1

for archive in sorted((ROOT / 'dist').glob('*.zip')):
    with zipfile.ZipFile(archive) as bundle:
        for item in bundle.infolist():
            if not item.filename.startswith('MoveBreak.app/') or '..' in Path(item.filename).parts:
                failures.append((archive.name, 'unexpected archive path'))
            if item.extra or '__MACOSX' in item.filename or item.filename.endswith('.DS_Store'):
                failures.append((archive.name, 'unwanted archive metadata'))
            check(archive.name + ':' + item.filename, bundle.read(item))

if failures:
    for label, kind in failures:
        print('FAIL:', label, '-', kind, file=sys.stderr)
    raise SystemExit(1)
print(f'PASS: {count} source files and release ZIP contents checked; matched values are never printed')
