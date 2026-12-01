#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
if [[ "$(uname -s)" != Darwin ]] || ! command -v xcodebuild >/dev/null; then
   echo 'macOS and Xcode are required.' >&2
   exit 2
fi
command -v xcodegen >/dev/null || { echo 'Install XcodeGen on this Mac first.' >&2; exit 2; }
udid="${IPAD_SIMULATOR_UDID:-}"
if [[ -z "$udid" ]]; then
    udid="$(xcrun simctl list devices available --json | python3 -c '
import json,sys
devices=json.load(sys.stdin).get("devices",{})
def version(key): return tuple(int(i) for i in key.split(".iOS-")[-1].split("-"))
for runtime in sorted((k for k in devices if ".iOS-" in k),key=version,reverse=True):
 candidates=[d for d in devices[runtime] if d.get("isAvailable",True) and d["name"].startswith("iPad")]
 if candidates:
  print(next((d for d in candidates if d["state"]=="Booted"), candidates[0])["udid"])
  break
')"
fi
[[ -n "$udid" ]] || { echo 'No available iPad simulator. Install an iOS simulator runtime.' >&2; exit 2; }
out="${VALIDATION_OUTPUT:-$(mktemp -d)}"
mkdir -p "$out"
out="$(cd "$out" && pwd)"
xcodegen generate --spec native-validation.yml
xcodebuild -version
xcrun simctl list devices | grep -F "$udid" || true
printf 'Writing results to %s\n' "$out"
xcodebuild -project QYDiagnosticVerification.xcodeproj -scheme QYDiagnosticVerification \
  -configuration Debug -destination "platform=iOS Simulator,id=$udid" \
  -parallel-testing-enabled NO -derivedDataPath "$out/DerivedData" \
  -resultBundlePath "$out/QYDiagnosticVerification.xcresult" test | tee "$out/xcodebuild.log"
