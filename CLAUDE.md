# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project Overview

Frej is a SwiftUI weather app that renders weather as an artistic clock face: 24 hours of forecast laid out around the dial as colored rays, sun/star fields, clouds, rain, snow, lightning, fog, and wind. Targets iOS, watchOS, and macCatalyst from a single codebase.

Note the naming: the **scheme and bundle target** are still called `SunHail` (legacy name visible in `FrejApp.swift` and `xcodebuild -list`), while the **app, source folder, and product** are `Frej`. Use `-scheme SunHail` for command-line builds.

## Development Commands

The canonical workflow is Xcode (Build/Run/Test/Archive via the IDE). For headless invocation:

```sh
# Build
xcodebuild -project Frej.xcodeproj -scheme SunHail -destination 'generic/platform=iOS' build

# Test (unit + UI)
xcodebuild -project Frej.xcodeproj -scheme SunHail -destination 'platform=iOS Simulator,name=iPhone 15' test

# Run a single test
xcodebuild -project Frej.xcodeproj -scheme SunHail \
    -destination 'platform=iOS Simulator,name=iPhone 15' \
    -only-testing:FrejTests/FrejTests/testExample test

# List schemes/targets/configs
xcodebuild -project Frej.xcodeproj -list
```

Deployment target: iOS 17. Targeted device family: iPhone + iPad (`1,2`).

## Architecture

### Entry point and view tree
`FrejApp.swift` (`@main SunHailApp`) → `ContentView` → `FrejView`. Everything visible is composed inside `FrejView`, which owns all state. There is no separate view-model layer — `FrejView` directly holds weather, sunrise/sunset, location, and UI state as `@State`/`@StateObject`.

### Single-file UI core
`Frej/FrejView.swift` (~1500 lines) contains the bulk of the app: the main `FrejView`, the per-location `Foo` view, and the building blocks `Clock`, `Daylight`, `Night`, `Temperature`, `Rays`, `ColoredRays`, `StarRays`, `Bolt`, `ClockDial`. Visual constants (densities, diameters, color literals) sit at the top of this file as private `let`s — not in a separate config. When tweaking visuals, edit those constants in place.

### Per-location data sharding
The app supports multiple saved locations plus a GPS location, swipeable as vertical pages. State is keyed by `SavedLocation.id` (UUID):

- `weatherByLocation: [UUID: [Date: Weather]]`
- `sunriseByLocation` / `sunsetByLocation: [UUID: [NaiveDate: Date]]`
- `utcOffsetByLocation: [UUID: Int]`
- `lastFetchedByLocation: [UUID: Date]` — drives the 1-hour cache check in `fetchWeatherForLocation`

`allLocations` prepends the GPS location (if available) to `userSettings.savedLocations`; `selectedLocationIndex` indexes into that combined list.

### Persistence
`UserSettings` (an `ObservableObject` defined inline in `FrejView.swift`) is the single persistence layer — it mirrors UserDefaults via `didSet` for `unit`, `hasChosenUnit`, `savedLocations` (JSON-encoded), `selectedLocationIndex`, and `showUVRays`. There is no Core Data, no file storage, no Keychain.

### Weather pipeline
1. `LocationProvider` (third-party, see `LocationProvider-LICENSE`) publishes `CLLocation`.
2. `fetchWeatherForLocation(_:)` builds an Open-Meteo URL, decodes `OMWeatherData` (`OMHourly` + `OMDaily` + `utc_offset_seconds`), checks the 1-hour cache.
3. The Open-Meteo `weathercode` integer is mapped to the local `WeatherType` enum in a `switch` inside the fetch closure (clear/mainlyClear/lightCloud/cloud/rain/snow/lightning/fog). When adding a weather type, the mapping must be updated *and* `Weather.icon()` extended *and* color helpers in `Weather.swift` (`_textColor`, `_iconColor`) extended.
4. `Weather` structs are keyed by `Date` and stored in `weatherByLocation`.

### Visual model
The clock dial maps the 24 forecast hours around 360°. Most shapes (`Sun`, `Cloud`, `Rain`, `Snow`, `Lightning`, `Wind`, `Fog`, `ClearNight`, `SnowClouds`) are custom `Path`-based `Shape`s defined in `Frej/Icons.swift`. Repeated radial elements (sun rays, stars, rain streaks, fog bands) are produced by `Rays`, `ColoredRays`, and `StarRays` parameterized by density, start/end degrees, and wiggle flags. A seeded RNG (`star_field_random_numbers`, top of `FrejView.swift`) keeps the star field stable across redraws.

### Update cycle
A `Timer.publish(every: 10, ...)` in `FrejView` drives a `@State now: Date`. The 10-second cadence is intentional — the clock hand is hour-of-day, not seconds. Don't drop it to e.g. 1s without understanding the redraw cost across all the radial paths. Weather fetches are gated by the 1-hour cache regardless of timer fires.

### WeatherSource modes
`enum WeatherSource { case real, fake, demo }` lets `FrejView` swap in synthetic data via `fakeWeather()` / `demoWeather()` instead of calling Open-Meteo. Useful for screenshots and debugging visuals without waiting for network or for specific weather conditions to occur.

### Platform conditionals
`#if os(iOS)`, `#if os(watchOS)`, `#if targetEnvironment(macCatalyst)` are scattered throughout for layout/sizing differences. Always grep for matching conditionals when changing a piece of UI — watchOS in particular often has tighter line widths and font sizes a few lines below the iOS branch.

## Testing

`FrejTests/FrejTests.swift` and `FrejUITests/FrejlUITests.swift` (note misspelled filename) are essentially empty scaffolding from Xcode templates. There is no real test coverage today; don't assume tests will catch regressions.

## API

Open-Meteo (`https://api.open-meteo.com/v1/forecast`), no auth, called with `timezone=auto&timeformat=unixtime` and `past_days=1`. Requested hourly fields: `temperature_2m, precipitation, weathercode, cloudcover, windspeed_10m, uv_index`. Daily: `sunrise, sunset`. The 1-hour cache is per-location and lives only in memory (`lastFetchedByLocation`) — a fresh launch always re-fetches.

## Android

The same Swift sources are compiled for Android with [Skip](https://skip.dev) in Fuse (native) mode, as in the Levels project: Swift is cross-compiled with the Swift SDK for Android and SwiftUI is rendered through Jetpack Compose. The iOS app still builds from `Frej.xcodeproj`, which knows nothing about the package.

- `Package.swift` (root) has a `Frej` target with `path: "Frej"` and an explicit `sources:` list. A new shared source file must be added to **both** the Xcode target and that list. `Frej/SkipRoot.swift` holds the bridged root view and app delegate that `Android/app/src/main/kotlin/Main.kt` starts from; `Skip.env` holds the shared name, ids and version. The Android app id is `net.kodare.frej` (`ANDROID_APPLICATION_ID`, permanent on Google Play), unlike the iOS bundle id `net.kodare.sunhail`.
- Platform splits use `#if os(Android)`. Skip lacks several APIs Frej uses, with stand-ins compiled only on Android:
  - `Canvas` (most of the dial): `Frej/AndroidCanvas.swift` records the drawing into a display list that `Frej/Skip/DisplayListCanvas.kt` replays on a Compose canvas. Paths drawn in a Canvas are built as `CanvasPath` (a typealias for `Path` on iOS), because Skip's `Path` can't be read back.
  - CoreLocation, `CLGeocoder`, the bit of Combine used for locations, `TimelineView`, `#colorLiteral` and reading a `Color`'s components: `Frej/AndroidSupport.swift`. Location and geocoding use the platform `LocationManager` and `Geocoder` (no Google Play services) in `Frej/Skip/AndroidLocation.kt`. Android's geocoder has no locality in Sweden and the UK, so the town is taken from the formatted address there.
  - Skip has no `ObservableObject`/`@StateObject` (so `UserSettings` is `@Observable`), no `@Entry`, `NavigationView`, `EditButton`, `contentShape` or previews, and can't bridge `private` `@State`.
- `Frej/Skip/*.kt` is copied into the module's Gradle project (package `frej.module`) and called from `#if SKIP` blocks, which Skip transpiles to Kotlin.

**Unreleased Skip fixes:** `Package.swift` depends on local checkouts `../skip` and `../skip-fuse-ui` (siblings of this repo) that carry fixes not yet released upstream (PRs from the `boxed` forks):
- `CGAffineTransform.concatenating` applied its transforms in reverse order, which misplaced the moon's lit phase.
- `CGPoint`/`CGSize`/`CGRect` were ambiguous in files importing Foundation alongside SwiftUI.
- Native Swift calling internal members of `#if SKIP` code crashed at launch, because Kotlin mangles internal JVM names.

The local `skip` only takes effect with `SKIPLOCAL=""`, which builds Skip's transpiler from source; without it the prebuilt one is used and the app crashes at launch. Switch back to the released packages once a Skip release contains the fixes.

Toolchain as in Levels: Skip via Homebrew, swiftly with the Swift version in `.swift-version`, JDK 21, Android SDK with NDK.

```sh
export SKIPLOCAL="" PATH=~/.swiftly/bin:$PATH JAVA_HOME=/opt/homebrew/opt/openjdk@21 ANDROID_HOME=/opt/homebrew/share/android-commandlinetools
gradle -p Android assembleDebug     # APKs land in .build/Android/app/outputs/apk/
SKIP_EXPORT_ARCHS=aarch64 gradle -p Android assembleRelease   # 64-bit ARM only, for installing on a phone
adb install -r .build/Android/app/outputs/apk/release/app-release.apk
adb shell am start -n net.kodare.frej/frej.module.MainActivity
```

Release builds compile everything for three ABIs (`arm64-v8a`, `armeabi-v7a`, `x86_64`), so they are slow; `SKIP_EXPORT_ARCHS` limits that for local installs. The 32-bit `armeabi-v7a` build is where 64-bit integer literals overflow `Int`. Without `Android/app/keystore.properties` release builds are signed with the debug key.

On the emulator, the fused location provider only asks for network accuracy, so `geo fix` (GPS) doesn't reach the app. Inject a location into the fused provider instead:

```sh
adb shell appops set com.android.shell android:mock_location allow
adb shell cmd location providers add-test-provider fused
adb shell cmd location providers set-test-provider-enabled fused true
adb shell cmd location providers set-test-provider-location fused --location 59.33,18.07 --accuracy 50
```

Swift's `print` doesn't reach logcat. Native crashes show up in `adb logcat -b crash` with the Swift fatal error as `Abort message:`.
