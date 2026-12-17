#!/usr/bin/env bash
# End-to-end reproducer: Compose resources missing from Kotlin 2.5.0 Swift export's Swift package.
# Needs: Xcode with an iOS 18.4 simulator runtime, xcodegen (brew install xcodegen), JDK 25.
set -euo pipefail
cd "$(dirname "$0")"
ROOT=$PWD

step() { printf '\n=== %s\n' "$*"; }

step "1. Gradle: export the Swift package, build the classic XCFramework (control), aggregate resources"
./gradlew -q --console=plain \
  :shared:exportDebugSwiftPackage \
  :shared:assembleReproFrameworkDebugXCFramework \
  :shared:iosSimulatorArm64AggregateResources 2>&1 | grep -vE 'packageRoot|^w: |^WARNING' || true

step "2. Swift package (shared/SwiftPackage/Debug): .cvr files / composeResources dirs"
find shared/SwiftPackage/Debug -name '*.cvr' -o -name '*composeResources*' -o -name '*compose-resources*' | sed 's/^/  /'
echo "  count: $(find shared/SwiftPackage/Debug -name '*.cvr' | wc -l | tr -d ' ')"

step "3. Control, classic XCFramework: .cvr files"
find shared/build/XCFrameworks/debug -name '*.cvr' | sed 's/^/  /'

step "4. Runtime: iOS app that depends on the Swift package"
UDID=$(xcrun simctl create repro-cmp-res-script "iPhone 16" com.apple.CoreSimulator.SimRuntime.iOS-18-4)
trap 'xcrun simctl shutdown "$UDID" >/dev/null 2>&1 || true; xcrun simctl delete "$UDID"' EXIT
xcrun simctl boot "$UDID"
(cd app && xcodegen generate --quiet)

run_app() {
  (cd app && xcodebuild build -quiet -project ReproApp.xcodeproj -scheme ReproApp \
      -destination "id=$UDID" -derivedDataPath "$ROOT/app/dd" "$@" >/dev/null)
  xcrun simctl install "$UDID" app/dd/Build/Products/Debug-iphonesimulator/ReproApp.app
  xcrun simctl launch --console-pty --terminate-running-process "$UDID" repro.cmp.resources.app 2>&1 | grep REPRO_RESULT
}

echo "-- 4a. As exported (expected: MissingResourceException)"
run_app COPY_COMPOSE_RESOURCES=NO
echo "-- 4b. With the workaround copy phase (expected: OK)"
run_app COPY_COMPOSE_RESOURCES=YES COMPOSE_RESOURCES_TARGET=iosSimulatorArm64
