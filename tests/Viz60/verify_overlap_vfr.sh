#!/bin/bash
# Compare the retained overlap XCUITest screenshots with the selected synthetic source.
# Usage: verify_overlap_vfr.sh result.xcresult test.log source.mp4 output-directory
set -euo pipefail
if [[ $# -ne 4 || -e "$4" ]]; then
  echo 'Provide result bundle, xcodebuild log, source fixture, and a new output directory.' >&2
  exit 2
fi
export DEVELOPER_DIR="${DEVELOPER_DIR:-/Applications/Xcode.app/Contents/Developer}"
mkdir -p "$4/attachments"
xcrun xcresulttool export attachments --path "$1" --output-path "$4/attachments" > "$4/export.log"
root="$(cd "$(dirname "$0")/../.." && pwd)"
xcrun swiftc -parse-as-library "$root/tests/Viz60/VerifyAlternatingVFRFrames.swift" -o "$4/compare"
python3 - "$2" "$3" "$4" <<'PY'
import json, pathlib, re, subprocess, sys
log, source, destination = sys.argv[1:]
root = pathlib.Path(destination)
manifest = json.loads((root / 'attachments' / 'manifest.json').read_text())
attachments = [a for entry in manifest for a in entry['attachments'] if 'overlap-vfr-' in a['suggestedHumanReadableName']]
paths = {int(re.search(r'overlap-vfr-(\d+)', a['suggestedHumanReadableName']).group(1)): root / 'attachments' / a['exportedFileName'] for a in attachments}
pattern = r'VIZ60_OVERLAP_SCREEN index=(\d+) requested=([\d,]+) s submitted=([\d.]+) rect=\(([^)]*)\) superseded=(\d+)'
samples = re.findall(pattern, pathlib.Path(log).read_text())
expected = {i for i in range(150) if i % 10 in (4, 9)}
if len(samples) != len(expected) or set(paths) != expected or {int(s[0]) for s in samples} != expected:
    raise SystemExit('Expected 30 distinct screenshot samples')
args = [str(root / 'compare'), source]
for index, label, submitted, rect, superseded in samples:
    if rect != '61.0, 159.66666666666666, 280.0, 280.0':
        raise SystemExit(f'Unrecognized preview geometry {rect}; do not use fixed crop')
    if abs(float(label.replace(',', '.')) - float(submitted)) > 0.1:
        raise SystemExit(f'Timeline label disagrees with submission: {index}')
    requested = float(label.replace(',', '.'))
    if min(abs(requested - boundary) for boundary in (0, 0.5, 1.4, 1.6, 2.5, 3)) < 0.099:
        raise SystemExit(f'Request too close to a fixture boundary: {index}')
    args.extend([str(paths[int(index)]), str(requested)])
result = subprocess.run(args, text=True, stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
(root / 'comparison.log').write_text(result.stdout)
print(result.stdout, end='')
raise SystemExit(result.returncode)
PY
