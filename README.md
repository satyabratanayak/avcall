# AVcall

A production-grade 1:1 real-time audio/video meeting app built with Flutter and the Amazon Chime SDK.
Submitted as part of the Hipster Inc. Flutter senior engineer assessment.

---

## Table of Contents

1. [Prerequisites](#prerequisites)
2. [Environment Setup (.env files)](#environment-setup-env-files)
3. [VS Code Setup (launch.json)](#vs-code-setup-launchjson)
4. [Terminal Commands (dart-define)](#terminal-commands-dart-define)
5. [iOS — Running on a Real Device](#ios--running-on-a-real-device)
6. [iOS Debug Limitation](#ios-debug-limitation)
7. [Android Setup & Running](#android-setup--running)
8. [Deep Link Testing](#deep-link-testing)
9. [Architecture](#architecture)
10. [Troubleshooting](#troubleshooting)

---

## Prerequisites

Install all tools below **before** cloning the repo. Mismatched versions are the #1 cause of build failures.

### Core tools

| Tool               | Required version              | How to verify         |
| ------------------ | ----------------------------- | --------------------- |
| **Flutter**        | 3.38.10                       | `flutter --version`   |
| **Dart**           | 3.10.9 (bundled with Flutter) | `dart --version`      |
| **Xcode**          | 15.x or later                 | `xcodebuild -version` |
| **CocoaPods**      | 1.14.x or later               | `pod --version`       |
| **Android Studio** | Hedgehog (2023.1) or later    | Help → About          |
| **Java (JDK)**     | 11                            | `java -version`       |
| **Git**            | 2.x                           | `git --version`       |

> Install Flutter from https://docs.flutter.dev/get-started/install
> Switch to the exact version: `flutter version 3.38.10` (after installing FVM or direct download)

### Android SDK specifics

| Setting                 | Value                                |
| ----------------------- | ------------------------------------ |
| **compileSdk**          | 36                                   |
| **targetSdk**           | 36                                   |
| **minSdk**              | 24 (Android 7.0 — Chime SDK minimum) |
| **NDK version**         | 27.0.12077973                        |
| **Kotlin / JVM target** | Java 11                              |

Install the NDK: Android Studio → SDK Manager → SDK Tools → NDK (Side by side) → select `27.0.12077973`.

### iOS specifics

| Setting                   | Value             |
| ------------------------- | ----------------- |
| **iOS deployment target** | 13.0              |
| **Swift version**         | 5.0               |
| **Xcode minimum**         | 15.x              |
| **Physical device OS**    | iOS 13.0 or later |

> **Apple Silicon Mac (M1/M2/M3)?**
> If `pod install` fails, run once: `sudo arch -x86_64 gem install cocoapods`

---

## Environment Setup (.env files)

The app uses **two env files** — one per environment. API keys and server URLs are **never hard-coded** and **never committed to Git**.

### Step 1 — Copy the example files

Open Terminal, `cd` into the project root, then:

```bash
cp .env.dev.example  .env.dev
cp .env.prod.example .env.prod
```

### Step 2 — Edit `.env.dev` (local / development server)

```env
# If your server is running on localhost.
# Find your IP: System Settings → Wi-Fi → Details
# Or run: ipconfig getifaddr en0
BASE_URL=http://192.168.x.x:3000/api

# API key sent as the x-api-key request header
API_KEY=YOUR_DEV_API_KEY_HERE
```

> Replace `192.168.x.x` with your actual LAN IP.
> Replace `YOUR_DEV_API_KEY_HERE` with the key from your backend team.

### Step 3 — Edit `.env.prod` (production server)

```env
# Production server — base URL is already set, just add the key.
BASE_URL=https://assess.hipster-dev.com/api

API_KEY=YOUR_PROD_API_KEY_HERE
```

### How it works under the hood

`--dart-define-from-file=.env.dev` reads every `KEY=VALUE` pair and injects them as compile-time constants (`String.fromEnvironment('KEY')`). No parsing library needed.

**Key resolution priority at runtime:**

```
Priority 1 → dart-define (build-time)     ← always wins; also persisted to Keychain/Keystore
Priority 2 → Secure storage               ← Keychain (iOS) or Keystore (Android)
Priority 3 → Nothing found                ← app throws MissingApiKeyException at startup
```

After the first launch with `--dart-define-from-file`, the key is stored in hardware-backed secure storage. Subsequent installs (e.g. from TestFlight) will read it from there without needing `--dart-define-from-file` again.

### What `.gitignore` protects

```
.env.dev      ← git-ignored (contains real keys)
.env.prod     ← git-ignored (contains real keys)
```

`.env.dev.example` and `.env.prod.example` **are** committed — they contain no real values.

---

## VS Code Setup (launch.json)

The repository ships a ready-made `.vscode/launch.json`. Open the project in VS Code and four configurations appear in the **Run and Debug** sidebar (`⌘⇧D` / `Ctrl+Shift+D`):

| Config name                 | Mode    | Env file    | Target                           |
| --------------------------- | ------- | ----------- | -------------------------------- |
| **Dev Debug**               | debug   | `.env.dev`  | any connected device / simulator |
| **Prod Debug**              | debug   | `.env.prod` | any connected device / simulator |
| **Prod Release — DeviceID** | release | `.env.prod` | specific iPhone (by UDID)        |

The full `launch.json`:

```json
{
  "version": "0.2.0",
  "configurations": [
    {
      "name": "Dev Debug",
      "request": "launch",
      "type": "dart",
      "program": "lib/main.dart",
      "flutterMode": "debug",
      "toolArgs": ["--dart-define-from-file=.env.dev"]
    },
    {
      "name": "Prod Debug",
      "request": "launch",
      "type": "dart",
      "program": "lib/main.dart",
      "flutterMode": "debug",
      "toolArgs": ["--dart-define-from-file=.env.prod"]
    },
    {
      "name": "Prod Release — DeviceID",
      "request": "launch",
      "type": "dart",
      "program": "lib/main.dart",
      "flutterMode": "release",
      "deviceId": "YOUR_DEVICE_UDID_HERE",
      "toolArgs": ["--dart-define-from-file=.env.prod"]
    }
  ]
}
```

### Finding your device UDID

**Terminal (easiest):**

```bash
flutter devices
```

Copy the long hex string, e.g. `00008140-001404D80242801C`.

**Xcode:**
Window → Devices and Simulators → select your iPhone → copy the **Identifier** field.

**Finder (iOS 14+):**
Connect iPhone → open Finder → click the device → click the model name; it cycles through UDID.

Paste the UDID into `"deviceId"` in the two release configurations.

### Selecting and running a configuration

1. Open **Run and Debug** (`⌘⇧D`)
2. Click the dropdown at the top → choose a config
3. Press **▶** (or `F5`)

> **⚠️ iOS physical device** — always use a `"flutterMode": "release"` config.
> See [iOS Debug Limitation](#ios-debug-limitation--github-issue).

---

## Terminal Commands (dart-define)

Run all commands from the project root (`avcall/`).

### First-time setup

```bash
# Install Dart/Flutter dependencies
flutter pub get

# iOS only — install CocoaPods dependencies
cd ios && pod install && cd ..
```

### Run in debug mode (simulator / Android emulator / Android device)

```bash
# Dev server
flutter run --dart-define-from-file=.env.dev

# Prod server
flutter run --dart-define-from-file=.env.prod
```

### Run in release mode on a specific iOS device

```bash
# Step 1: list connected devices
flutter devices

# Step 2: run in release mode (required for iOS physical device with Chime SDK)
flutter run --release --dart-define-from-file=.env.prod -d <DEVICE_UDID>
```

Example:

```bash
flutter run --release --dart-define-from-file=.env.prod -d 00008140-001404D80242801C
```

### Build Android APK

```bash
flutter build apk --release --dart-define-from-file=.env.prod
# Output: build/app/outputs/flutter-apk/app-release.apk
```

### Build Android App Bundle (Play Store)

```bash
flutter build appbundle --release --dart-define-from-file=.env.prod
```

### Build iOS for App Store / TestFlight

```bash
flutter build ios --release --dart-define-from-file=.env.prod
# Then: open ios/Runner.xcworkspace → Product → Archive → Distribute
```

---

## iOS — Running on a Real Device

Follow these steps **in order** the first time you run on a physical iPhone.

### Step 1 — Connect and trust the device

1. Connect iPhone to Mac via USB (data cable — not charge-only).
2. Unlock the phone.
3. If prompted **"Trust This Computer?"** → tap **Trust** and enter your passcode.

### Step 2 — Verify Flutter sees the device

```bash
flutter devices
```

Expected output:

```
iPhone 15 Pro (mobile) • 00008140-001404D80242801C • ios • iOS 17.4
```

### Step 3 — Set the Development Team in Xcode

1. Open `ios/Runner.xcworkspace` in Xcode (**always open `.xcworkspace`, never `.xcodeproj`**).
2. In the Project Navigator (left panel) click **Runner**.
3. Select the **Runner** target → **Signing & Capabilities** tab.
4. Set **Team** to your Apple Developer account.
   - Free Apple ID accounts work for device testing (7-day cert, no App Store).
   - Paid developer accounts ($99/year) are required for TestFlight / App Store.
5. **Bundle Identifier** should read `com.hipster.avcall`.
   If you change it, also update `applicationId` in `android/app/build.gradle.kts`.
6. Xcode auto-creates a provisioning profile. If it shows an error, click **"Try Again"**.

### Step 4 — Trust the developer certificate on the device

1. On the iPhone: **Settings → General → VPN & Device Management**.
2. Under **Developer App**, tap your Apple ID email.
3. Tap **Trust "[your@email.com]"** → **Trust**.

> Required once per developer account per physical device.

### Step 5 — Run in release mode

```bash
flutter run --release --dart-define-from-file=.env.prod -d <DEVICE_UDID>
```

Or select **"Prod Release — Device A"** in VS Code and press ▶.

### Step 6 — Verify

1. App launches and displays the home screen.
2. Tap **Agent** → **Create Meeting** — a meeting ID and invite link should appear.
3. Open the Event Log at the bottom of the call screen after joining — `onAudioSessionStarted` confirms audio is live.

---

## iOS Debug Limitation

### ⚠️ Debug mode does NOT work on a real iOS device

Issue Summary:
This occurs on iOS v26.4 and appears to be related to code signing verification. The issue is specific to Debug mode when running on a physical iPhone via USB.

Observations:

1. Occurs when debugging via USB using VS Code.
2. Does not occur when using Xcode.
3. Does not occur on the Simulator.
4. Does not occur in Release or Profile modes.

_Active GitHub issue:_
👉 https://github.com/flutter/flutter/issues/184254

```bash
# ✅ Works on real iOS device
flutter run --release  --dart-define-from-file=.env.prod -d <UDID>
flutter run --profile  --dart-define-from-file=.env.prod -d <UDID>

# ❌ Crashes / no audio on real iOS device
flutter run --debug    --dart-define-from-file=.env.prod -d <UDID>
```

**iOS Simulator is fine in debug mode** — it has no real audio hardware and the constraint does not apply:

```bash
# ✅ Works in simulator
flutter run --debug --dart-define-from-file=.env.dev
```

### Compatibility matrix

| Target                  | `--debug` | `--profile` | `--release` |
| ----------------------- | --------- | ----------- | ----------- |
| iOS Simulator           | ✅        | ✅          | ✅          |
| Android Emulator        | ✅        | ✅          | ✅          |
| Android Physical device | ✅        | ✅          | ✅          |
| **iOS Physical device** | ❌ crash  | ✅          | ✅          |

---

## Android Setup & Running

### Check your environment

```bash
flutter doctor -v
```

Ensure:

- Android toolchain — ✅ (no issues)
- Android SDK 36 is installed
- NDK 27.0.12077973 is installed
- A device or emulator appears in `flutter devices`

### First-time Android setup

1. **Android Studio → SDK Manager → SDK Platforms** → install **API 36**.
2. **SDK Tools** → install **NDK (Side by side)** → `27.0.12077973`.
3. Accept all licenses:
   ```bash
   flutter doctor --android-licenses
   ```
4. Enable **USB Debugging** on your Android device:
   Settings → About Phone → tap **Build Number** 7 times → Developer Options → USB Debugging: on.
5. Connect device via USB and confirm the trust dialog on the device.

### Run

```bash
# Debug on connected Android device
flutter run --dart-define-from-file=.env.dev

# Release on Android
flutter run --release --dart-define-from-file=.env.prod
```

### End-to-end test

1. Launch the app on two devices.
2. **Device A** → Agent → Create Meeting → copy invite link.
3. **Device B** → Client → paste link → Join Call.
4. Both devices reach `Connected`.
5. Event Log shows `onAudioSessionStarted`.

---

## Architecture

See [ARCHITECTURE.md](ARCHITECTURE.md) for folder structure, layer diagram, state machine, and deep link flow.

See [NATIVE_ISSUES.md](NATIVE_ISSUES.md) for platform-specific bug documentation and fixes.

See [FailureMatrix.md](FailureMatrix.md) for all failure scenarios and their handling.

---

## Troubleshooting

### `MissingApiKeyException` on launch

```
MissingApiKeyException: No API key found.
```

**Cause:** The app was launched without `--dart-define-from-file` and no key was previously stored.

**Fix:**

```bash
flutter run --dart-define-from-file=.env.dev
# or
flutter run --dart-define-from-file=.env.prod
```

---

### App crashes immediately on iOS physical device

Likely cause: running in `--debug` mode. See [iOS Debug Limitation](#ios-debug-limitation--github-issue).

**Fix:**

```bash
flutter run --release --dart-define-from-file=.env.prod -d <DEVICE_UDID>
```

---

### "Cannot reach the server" on a physical device

Physical devices cannot reach `localhost` or `127.0.0.1` on your Mac.

**Fix:** Use your Mac's LAN IP in `.env.dev`:

```bash
ipconfig getifaddr en0   # prints e.g. 192.168.1.42
```

```env
# .env.dev
BASE_URL=http://192.168.1.42:3000/api
```

Both Mac and device must be on the same Wi-Fi network.

---

### `flutter doctor` shows Android SDK missing

```bash
# Open Android Studio → SDK Manager → install API 36 + NDK 27.0.12077973
flutter doctor --android-licenses
flutter doctor -v
```

---

### `pod install` fails

```bash
cd ios
pod deintegrate
pod cache clean --all
pod install
cd ..
```

Apple Silicon only:

```bash
arch -x86_64 pod install
```

---

### Xcode: "No signing certificate" or "provisioning profile not found"

1. Open `ios/Runner.xcworkspace` in Xcode.
2. Runner target → **Signing & Capabilities** → set **Team**.
3. Make sure your Apple ID is added: Xcode → Settings → Accounts → **+**.
4. Click **"Try Again"** on the provisioning profile error.

---

### Xcode: "Untrusted Developer" on device

On iPhone: **Settings → General → VPN & Device Management → Developer App → Trust**.

---

### Device not appearing in `flutter devices`

```bash
idevicepair unpair
idevicepair pair
flutter devices
```

Also check: use a data cable (Lightning/USB-C), not a charge-only cable. Try a different USB port on the Mac.

---

### iOS: audio works but remote video never appears

1. Open the **Event Log** panel (bottom of call screen).
2. Look for `onVideoTileAdded` with `isLocalTile: false`.
3. If missing: both sides need to tap **Cam On** before the SDK emits tile events.
4. Confirm camera permission: **Settings → AVcall → Camera → Allow**.

---

### Android: audio doesn't start / "STARTED is invalid"

This is a documented Amazon Chime SDK Android bug. Refer to [NATIVE_ISSUES.md](NATIVE_ISSUES.md) — the fix is already applied in `AwsChimePlugin.kt`.

---

### Deep link doesn't open the app — iOS

1. Confirm GitHub Pages redirect is live: `https://satyabratanayak.github.io/c/`
2. Test the custom scheme directly in simulator:
   ```bash
   xcrun simctl openurl booted "hipstercall://join?data=test"
   ```
3. Confirm `hipstercall` is listed under `CFBundleURLSchemes` in `ios/Runner/Info.plist`.

---

### Deep link doesn't open the app — Android

```bash
adb shell am start -W -a android.intent.action.VIEW \
  -d "hipstercall://join?data=test" \
  com.hipster.avcall
```

Confirm `hipstercall` scheme is in `<intent-filter>` in `android/app/src/main/AndroidManifest.xml`.

---

### Camera button does nothing / amber warning banner

Camera permission was denied. Tap **Settings** in the amber banner → enable Camera for AVcall → return to app → tap camera button again.

---

### `flutter analyze` reports issues after pulling

```bash
flutter pub get
flutter analyze
```

---
