# Compose resources missing with Kotlin 2.5.0 Swift export (`swiftPackageIntegration`)

Reported as [CMP-11281](https://youtrack.jetbrains.com/issue/CMP-11281).

A minimal reproducer: Compose Multiplatform resources don't reach an iOS app that consumes a Kotlin module
through Swift export's generated Swift package. Reading any resource on iOS throws `MissingResourceException`.

Tested with Kotlin 2.5.0, Compose Multiplatform 1.13.0, Gradle 9.9.4 (JDK 25), Xcode 27.1 (27A9275), an iOS 18.4
simulator, macOS 26.7.3 on Apple Silicon.

## The problem

Kotlin 2.5.0 can export a module to Swift as a Swift package:

```kotlin
kotlin {
    export {
        @OptIn(ExperimentalSwiftExportDsl::class)
        swift {
            moduleName = "Repro"
            swiftPackageIntegration {}
        }
    }
}
```

`./gradlew :shared:exportDebugSwiftPackage` writes `shared/SwiftPackage/Debug/`: a `Package.swift`, the Swift API
sources, and `ReproKotlin.xcframework` holding the Kotlin code as a static library. It contains none of the
module's Compose resources: no `composeResources` folder, no `.cvr` files, no resource bundle. Nothing else copies
them into the app either.

So when the app calls a function that reads a string resource, it fails:

```
org.jetbrains.compose.resources.MissingResourceException: Missing resource with path:
.../ReproApp.app/compose-resources/composeResources/repro.resources/values/strings.commonMain.cvr
```

The same module built as a classic framework works: the Compose plugin copies the resources into
`ReproFramework.framework/composeResources/`.

## Why it happens

[CMP-8873](https://youtrack.jetbrains.com/issue/CMP-8873) fixed this for the earlier Swift export setup
([compose-multiplatform#5480](https://github.com/JetBrains/compose-multiplatform/pull/5480)). That fix recognises
the Swift export binary as a `StaticLibrary` with `baseName == "SwiftExportBinary"`, and hooks the resource copy to
the `embedSwiftExportForXcode` or `copy*SPMIntermediates` tasks. With `swiftPackageIntegration` on Kotlin 2.5.0:

- the binary is `StaticLibrary name=SwiftPackageBinaryDebugStatic baseName=SwiftPackageBinary`, so it isn't
  recognised (`./gradlew :shared:printNativeBinaries` lists it);
- neither of those tasks exists; the package is built by `exportDebugSwiftPackage` / `exportReleaseSwiftPackage`;
- the `*SwiftPackageMain` resource tasks do exist (`assembleIosSimulatorArm64SwiftPackageMainResources` and
  others), but they are `NO-SOURCE`, because the `swiftPackageMain` source set has no `composeResources`.

## What's in this repository

- `shared/`: a KMP module with one string in `src/commonMain/composeResources/values/strings.xml` and
  `suspend fun greeting(): String = getString(Res.string.greeting)`. It is built two ways: with Swift export,
  and, as the control, as a classic static framework in an XCFramework (`ReproFramework`).
- `app/`: an iOS app ([XcodeGen](https://github.com/yonaskolb/XcodeGen) spec) that depends on the exported Swift
  package, calls `greeting()`, prints `REPRO_RESULT ...` and exits. An opt-in build phase applies the workaround.
- `consumer/`: a SwiftPM package whose test target calls `greeting()`. It fails too, but a test bundle's
  `Bundle.main` is Xcode's test runner, so the app is the meaningful check.
- `repro.sh`: runs everything below.

## Run it

Needs Xcode with the iOS 18.4 simulator runtime, and XcodeGen (`brew install xcodegen`).

```bash
./repro.sh
```

It creates its own simulator and deletes it at the end. Expected output:

```
=== 2. Swift package (shared/SwiftPackage/Debug): .cvr files / composeResources dirs
  count: 0
=== 3. Control, classic XCFramework: .cvr files
  shared/build/XCFrameworks/debug/ReproFramework.xcframework/.../composeResources/repro.resources/values/strings.commonMain.cvr
=== 4. Runtime: iOS app that depends on the Swift package
-- 4a. As exported (expected: MissingResourceException)
REPRO_RESULT FAILED: Missing resource with path: .../compose-resources/composeResources/repro.resources/values/strings.commonMain.cvr
-- 4b. With the workaround copy phase (expected: OK)
REPRO_RESULT OK: Hello from Compose resources
```

## Expected

`greeting()` returns the string. Either the exported Swift package carries the module's Compose resources (for
example as a SwiftPM resource bundle that the iOS resource reader also searches), or the Compose Gradle plugin
offers a task the app can run to copy them into `<App>.app/compose-resources`, as it does for frameworks.

## Workaround

Compose's iOS resource reader looks in `Bundle.main.resourcePath/Frameworks/*.framework/composeResources`, then in
`Bundle.main.resourcePath/compose-resources`. So copy the module's aggregated resources into the app bundle from
an Xcode Run Script phase:

```bash
./gradlew :shared:iosSimulatorArm64AggregateResources   # iosArm64AggregateResources for devices
# app target, Run Script phase:
rsync -a --delete "$SRCROOT/../shared/build/kotlin-multiplatform-resources/aggregated-resources/iosSimulatorArm64/composeResources/" \
  "$TARGET_BUILD_DIR/$CONTENTS_FOLDER_PATH/compose-resources/composeResources/"
```

`repro.sh` step 4b checks it. It relies on the plugin's internal build directory layout, so it may break in a
later Compose release.
