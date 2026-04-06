# Native Platform Issues

Documents the non-obvious native bugs discovered during development and how they were resolved.

---

## 1. "STARTED is invalid" — Android audio client state error

### Symptom
After the second or third meeting join, `audioVideo.start()` silently fails or throws:
```
Current audio client state STARTED is invalid for starting
```
The Chime SDK audio client is a singleton internally; calling `start()` while already in `STARTED` state is a no-op that leaves the session permanently broken.

### Root cause
The previous `DefaultMeetingSession` was not stopped before creating a new one. Both the old and new sessions shared the same underlying audio client singleton.

### Fix (`teardownCurrentSession()`)
Before every `joinMeeting` call, the plugin now:
1. Removes `AudioVideoObserver` and `RealtimeObserver` from the old session.
2. Calls `audioVideo.stop()` to drain the audio client back to `IDLE`.
3. Nulls `meetingSession` so the old reference is released.

```kotlin
// Android — AwsChimePlugin.kt
private fun teardownCurrentSession() {
    val session = meetingSession ?: return
    try {
        session.audioVideo.removeAudioVideoObserver(audioVideoObserver)
        session.audioVideo.removeRealtimeObserver(realtimeObserver)
        session.audioVideo.stop()
    } catch (e: Exception) {
        if (BuildConfig.DEBUG) Log.w(TAG, "Error during session teardown (ignored)", e)
    } finally {
        meetingSession = null
        isMuted = false
    }
}
```

```swift
// iOS — AwsChimePlugin.swift
private func teardownCurrentSession() {
    guard let session = meetingSession else { return }
    session.audioVideo.removeAudioVideoObserver(observer: self)
    session.audioVideo.removeRealtimeObserver(observer: self)
    session.audioVideo.stop()
    meetingSession = nil
}
```

---

## 2. iOS speaker routing via AVAudioSession

### Symptom
Calling `AudioManager.isSpeakerphoneOn` (an Android API) has no iOS equivalent. On iOS, speaker routing must go through `AVAudioSession`.

### Fix
The iOS plugin uses `AVAudioSession.overrideOutputAudioPort`:

```swift
try AVAudioSession.sharedInstance()
    .overrideOutputAudioPort(enabled ? .speaker : .none)
```

- `.speaker` routes audio to the loud external speaker.
- `.none` reverts to the default route (earpiece during a call).

This must be called **after** the Chime SDK has configured the audio session; calling it earlier may be overridden by the SDK.

---

## 3. Background audio modes

### Android
The Chime SDK for Android internally starts a foreground service when `audioVideo.start()` is called. The app manifest must declare:
```xml
<uses-permission android:name="android.permission.FOREGROUND_SERVICE" />
<uses-permission android:name="android.permission.FOREGROUND_SERVICE_MICROPHONE" />
```
Without `FOREGROUND_SERVICE_MICROPHONE` (required from Android 14 / API 34), the foreground service declaration is rejected and audio stops when the app is backgrounded.

### iOS
Add `audio` to `UIBackgroundModes` in `Info.plist`:
```xml
<key>UIBackgroundModes</key>
<array>
    <string>audio</string>
</array>
```
The `AVAudioSession` category used by the Chime SDK (`.playAndRecord`) enables background audio continuation when this mode is declared.

---

## 4. Plugin auto-registration

Both the Android and iOS plugin classes implement the `FlutterPlugin` interface / protocol, so `GeneratedPluginRegistrant` registers them automatically at engine startup. `MainActivity` (Android) and `AppDelegate` (iOS) require no manual channel setup.

---

## 5. Android video — SurfaceProducer lifecycle

### Symptom
On Android, `ChimeVideoView` may render a black frame on first appearance if the `SurfaceProducer` (or `SurfaceHolder`) is not yet ready when `audioVideo.bindVideoView(tileId, surface)` is called.

### Root cause
`AndroidView` creates the native surface asynchronously. If the Dart side calls `bindVideoView` before the surface is actually ready, the Chime SDK receives a null or uninitialized surface handle.

### Fix
The Android plugin delays `audioVideo.bindVideoView()` until the `SurfaceHolder.Callback.surfaceCreated` callback fires, guaranteeing the native surface is initialised before it is handed to the Chime SDK.

---

## 6. iOS video — AVAudioSession activation order

### Symptom
On iOS, enabling the camera after joining a call (`startLocalVideo`) occasionally causes `AVAudioSession` to lose its configured category, resulting in audio routing reverting to the default (earpiece instead of speaker).

### Root cause
`startLocalVideo()` internally triggers a capture session configuration change that may temporarily de-activate the shared `AVAudioSession`.

### Fix
After `startLocalVideo()` completes, the iOS plugin re-applies the `AVAudioSession` category and options:
```swift
try AVAudioSession.sharedInstance().setCategory(
    .playAndRecord,
    mode: .videoChat,
    options: [.allowBluetooth, .allowBluetoothA2DP, .defaultToSpeaker]
)
try AVAudioSession.sharedInstance().setActive(true)
```
This is a no-op when the session is already correctly configured, so it is safe to call unconditionally.
