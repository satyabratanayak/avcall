# Architecture Note — AVcall

### Hipster Inc. Senior Flutter Engineer Assessment

> **Author:** Satyabrata Nayak
> **App ID:** `com.hipster.avcall` <br>
> **Scope:** 1:1 real-time audio/video calling — two participants, role-based (Agent / Client)

---

## Table of Contents

1. [Project Overview](#1-project-overview)
2. [Folder & Responsibility Structure](#2-folder--responsibility-structure)
3. [State Management — Why Bloc](#3-state-management--why-bloc)
4. [Call State Machine](#4-call-state-machine)
5. [Chime SDK Integration Design](#5-chime-sdk-integration-design)
6. [Callback / Event Model](#6-callback--event-model)
7. [Reconnect Strategy](#7-reconnect-strategy)
8. [Token & Session Lifecycle](#8-token--session-lifecycle)
9. [Deep Link Architecture](#9-deep-link-architecture)
10. [Security & Secrets Management](#10-security--secrets-management)
11. [Video Architecture](#11-video-architecture)
12. [Observability — Event Log & Diagnostics](#12-observability--event-log--diagnostics)
13. [Network Resilience Scoring](#13-network-resilience-scoring)
14. [Permission Handling](#14-permission-handling)
15. [Performance Discipline](#15-performance-discipline)
16. [Native Platform Issues & Fixes](#16-native-platform-issues--fixes)
17. [Store-Readiness](#17-store-readiness)
18. [Testing Strategy](#18-testing-strategy)
19. [Failure Matrix Summary](#19-failure-matrix-summary)
20. [Known Limitations & Honest Trade-offs](#20-known-limitations--honest-trade-offs)

---

## 1. Project Overview

AVcall is a production-grade 1:1 real-time audio/video calling application built on the Amazon Chime SDK, delivered as a cross-platform Flutter application targeting Android and iOS.

The app supports two named roles:

- **Agent** — creates a meeting via the backend REST API, receives a host `AttendeeInfo` token, generates a shareable invite deep link, and joins the session.
- **Client** — receives the deep link, parses the embedded `MeetingInfo`, fetches their own `AttendeeInfo` token from the backend, and joins the same session.

Both participants interact through a shared, role-aware call screen that handles the full meeting lifecycle: joining, connected audio/video, mute/speaker/camera controls, reconnection recovery, leave, and all SDK callback events surfaced in real time.

The design goal was not to just make a working demo — it was to build a real state machine that is testable, auditable, and resilient.

---

## 2. Folder & Responsibility Structure

The project follows a **feature-first architecture** under a single `meeting` feature module, with a strict separation of concerns across five sub-layers.

```
lib/
├── main.dart                               # Bootstrap: SecureKeyStorage.init + global error handlers
├── core/
│   ├── constants/
│   │   ├── app_constants.dart              # Single source of truth — build-time dart-define values
│   │   ├── app_strings.dart                # All user-facing strings (no inline literals)
│   │   ├── app_values.dart                 # All numeric/duration constants (timeouts, limits, sizes)
│   │   └── call_event_labels.dart          # Maps raw Chime event type strings → readable labels
│   ├── network/
│   │   ├── dio_client.dart                 # Singleton Dio instance + interceptor wiring
│   │   └── dio_interceptors.dart           # ApiKey · LogInterceptor · KeyExpiry · Error interceptors
│   ├── services/
│   │   ├── secure_key_storage.dart         # API key — Android Keystore / iOS Keychain
│   │   └── call_history_service.dart       # SharedPreferences-backed call history (Agent rejoin)
│   └── theme/
│       ├── app_colors.dart                 # HipsterColors — single source of truth for every colour
│       └── app_theme.dart                  # Material 3 ThemeData (re-exports app_colors.dart)
│
└── features/
    └── meeting/
        ├── bloc/
        │   ├── call_bloc.dart              # Class definition + fields + constructor + shared helpers
        │   ├── call_event.dart             # Public event API surface (9 events)
        │   ├── call_state.dart             # CallState — immutable value object + re-exports
        │   ├── handlers/
        │   │   ├── join_handler.dart       # _onJoinRequested + _onRetryRequested + auto-reconnect
        │   │   ├── leave_handler.dart      # _onLeaveRequested
        │   │   ├── media_handler.dart      # Mute · speaker · camera start/stop/switch
        │   │   └── chime_event_handler.dart # _onChimeEvent + all 13 _handle* methods
        │
        ├── models/
        │   ├── meeting_models.dart         # MeetingInfo · AttendeeInfo · DeepLinkPayload
        │   ├── call_record.dart            # Persisted call history record (isExpired · formattedDuration)
        │   ├── call_status.dart            # CallStatus enum + CallStatusX extension + RemoteParticipantStatus
        │   └── call_log_entry.dart         # LogSeverity enum + CallLogEntry model
        │
        ├── screens/
        │   ├── home_screen.dart            # Role picker + deep link cold-start handler
        │   ├── agent_screen.dart           # Create meeting · invite link · call history
        │   ├── client_screen.dart          # Paste / decode / join via deep link
        │   └── call_screen.dart            # Active call UI — BlocProvider owner
        │
        ├── services/
        │   ├── api_service.dart            # REST: createMeeting · getClientToken
        │   └── chime_service.dart          # Thin Dart wrapper over aws_chime plugin
        │
        └── widgets/                        # 18 composable UI components
            ├── call_controls.dart          # Mic · speaker · camera · flip · leave
            ├── video_area.dart             # Remote video or role avatar fallback
            ├── chime_video_view.dart       # AndroidView / UiKitView PlatformView
            ├── local_pip.dart              # Draggable local camera PiP
            ├── speaker_waveform.dart       # 9-bar animated audio waveform
            ├── event_log_panel.dart        # Glassmorphic sliding event log
            ├── diagnostics_sheet.dart      # Live diagnostics bottom sheet
            ├── top_banner_zone.dart        # Reconnect / remote-status banners
            ├── status_chip.dart            # Colour-coded call status pill
            ├── recent_call_card.dart       # Agent call history card
            ├── invite_link_card.dart       # Shareable deep link display
            ├── log_row.dart                # Single event log row
            ├── diagnostics_row.dart        # Single diagnostics key/value row
            └── …

plugins/
└── aws_chime/                              # First-party Flutter plugin (path: dependency)
    ├── lib/src/
    │   ├── aws_chime_api.dart              # Dart API — MethodChannel + EventChannel client
    │   └── chime_event.dart               # ChimeEvent model (type + data map)
    ├── android/…/AwsChimePlugin.kt        # Android Chime SDK implementation
    ├── android/…/MeetingForegroundService.kt  # Background audio foreground service
    └── ios/Classes/AwsChimePlugin.swift   # iOS Chime SDK implementation
```

### Layer responsibilities

```
┌──────────────────────────────────────────────────────────────────────┐
│  Screens + Widgets (UI layer)                                        │
│  BlocBuilder / BlocListener — pure display, zero business logic      │
├──────────────────────────────────────────────────────────────────────┤
│  CallBloc + Handlers (state/orchestration layer)                     │
│  Permission flow · join lifecycle · SDK event mapping · reconnect    │
├──────────────────────────────────────────────────────────────────────┤
│  ChimeService + ApiService (service layer)                           │
│  Model serialisation · REST calls · plugin delegation                │
├──────────────────────────────────────────────────────────────────────┤
│  aws_chime plugin (bridge layer)                                     │
│  MethodChannel (Dart → Native) · EventChannel (Native → Dart)        │
├──────────────────────────────────────────────────────────────────────┤
│  Android native / iOS native (Chime SDK)                             │
│  DefaultMeetingSession · AVAudioSession · DefaultVideoRenderView     │
└──────────────────────────────────────────────────────────────────────┘
                  │
    DioClient + interceptors (horizontal, cross-cutting)
                  │
             Backend REST API
```

Each layer communicates only with its immediate neighbour. The UI layer never touches the Chime SDK directly; the native layer never knows about UI state.

---

## 3. State Management — Why BLoC

**Choice:** `flutter_bloc ^8.1.6`

### The decision

A real-time call has a strict sequential lifecycle with branching on failure. I evaluated three options:

| Criterion                        | `flutter_bloc`                                          | Riverpod                                     | Provider                                 |
| -------------------------------- | ------------------------------------------------------- | -------------------------------------------- | ---------------------------------------- |
| Explicit state machine           | ✅ Event-driven, every transition is a named `emit()`   | ⚠️ Reactive refs not designed for FSM        | ⚠️ Requires discipline                   |
| Testability without widget tree  | ✅ `bloc_test` — pure input/output                      | ⚠️ Requires `ProviderContainer` setup        | ❌ Deeply coupled to widget tree         |
| SDK event stream mapping         | ✅ Natural 1:1 (`EventChannel` → `add(event)`)          | ⚠️ Requires StreamProvider with side-effects | ⚠️ Manual stream subscription management |
| Separation of async work from UI | ✅ Handlers are pure `(event, emitter)` functions       | ⚠️ `AsyncNotifier` still mixes concerns      | ❌ Often bleeds into widget `initState`  |
| Auditability for code review     | ✅ `switch`/`case` on event types is instantly readable | ⚠️ Reactive chains require tracing           | ⚠️ Hard to audit at scale                |

**Riverpod** was a genuine contender. Its compile-time safety and DI model are excellent. However, Riverpod's reactive ref/provider model is optimised for derived state and dependency injection — not for a finite state machine where each transition must be explicit and auditable. The `ref.watch` / `ref.read` pattern also makes it harder to enforce strict ordering of side-effects (permission check → join → subscribe to events).

**Provider** was ruled out quickly. For a lifecycle this complex, Provider's `ChangeNotifier` approach scatters side effects across `notifyListeners()` calls and makes state transitions hard to trace.

**Bloc** was the right choice because:

1. Every state transition is a named, auditable `emit()` call in a named handler.
2. Handler functions are pure and independently testable.
3. The `EventChannel` stream maps cleanly to `add(_ChimeEventReceived(e))` — one SDK event, one Bloc event, one state transition. No glue code.
4. Internal events (`_ChimeEventReceived`, `_AutoRetryJoin`) are private — they cannot be dispatched from outside the bloc, preventing misuse.

### Handler decomposition

The bloc was originally 849 lines. Rather than leave it as a god class, handler logic was decomposed into four `part` files that share the bloc's class scope via Dart's `part`/`part of` directive:

```
call_bloc.dart               — fields, constructor, close(), shared helpers
handlers/join_handler.dart   — join, retry, scheduled auto-reconnect
handlers/leave_handler.dart  — graceful leave
handlers/media_handler.dart  — mute, speaker, camera start/stop/switch
handlers/chime_event_handler.dart — full Chime SDK event dispatch
```

`part`/`part of` (not extensions alone) was chosen because handler methods need direct access to private fields (`_lastMeeting`, `_reconnectAttempts`, `_isAutoReconnecting`) and private helpers (`_appendLog`, `_severityFor`). Dart extensions cannot access private members of the extended type, which is why the handlers use extension methods while the static constant qualifier (`CallBloc._maxReconnectAttempts`) is explicit.

---

## 4. Call State Machine

The assessment required six distinct call states. These are implemented as an enum with a colour and label extension:

```
CallStatus { idle, joining, connected, reconnecting, disconnected, failed }
```

### Transition diagram

```
                  CallJoinRequested
                         │
                         ▼
                      Joining ──────────── timeout / mic denied / SDK error ──────► Failed
                         │                                                             │
              (onAudioSessionStarted)                                            CallRetryRequested
                         │                                                             │
                         ▼                                                             │
                     Connected ◄───────────── onConnectionRecover ─────────────────────┘
                         │
                         │
              (onAudioSessionDropped)
                         │
                         ▼
                   Reconnecting ──── onAudioSessionCancelledReconnect × N ──────► Failed
                         │
                         │
              (onAudioSessionStarted)
                         │
                         ▼
                     Connected

          CallLeaveRequested / onAudioSessionStopped
                         │
                         ▼
                   Disconnected (screen auto-pops after 2 s)
```

### Key design decisions

- **`onAudioSessionStopped` is suppressed during auto-reconnect.** When `_isAutoReconnecting == true` and the SDK fires `onAudioSessionStopped` (which it does between retry attempts), the bloc emits only a log update — not a status change. Without this guard, the UI would flash `disconnected` → `joining` → `connected` during every retry, causing visible jank.

- **Dart-level retries only begin after `onAudioSessionCancelledReconnect`.** The SDK has its own internal reconnect logic. Starting Dart retries before the SDK gives up would cause duplicate join calls on the same session — a race condition that can permanently corrupt the audio client state on Android (see Section 16).

- **`CallLeaveRequested` nulls `_lastMeeting` / `_lastAttendee` before doing anything else.** Any `_AutoRetryJoin` that fires from a `Future.delayed` after a leave will find `_lastMeeting == null` and silently abort. This prevents a ghost reconnect after a voluntary leave.

---

## 5. Chime SDK Integration Design

### Plugin as a first-party path dependency

The Amazon Chime SDK does not ship a Flutter plugin. The app includes a hand-crafted `aws_chime` plugin at `plugins/aws_chime/`, consumed as a `path:` dependency in `pubspec.yaml`.

**Why a separate plugin rather than embedding native code in the app?**

- **Isolation** — The native Chime code can be updated, tested, and versioned without touching any Flutter/Dart code. The plugin has its own `build.gradle`, `Package.swift`, and test suite.
- **Clean boundary** — The plugin exposes only two channels. All Chime SDK complexity (session lifecycle, observer registration, audio routing) stays on the native side of that boundary.
- **Reusability** — Any future Hipster Flutter app can add `aws_chime` as a dependency by path or as a private pub package.

### Communication channels

| Direction       | Mechanism       | Channel name                  | Payload                                    |
| --------------- | --------------- | ----------------------------- | ------------------------------------------ |
| Dart → Native   | `MethodChannel` | `com.hipster.chime/method`    | Method name + JSON args                    |
| Native → Dart   | `EventChannel`  | `com.hipster.chime/events`    | `Map<String, dynamic>` — `{type, ...data}` |
| Video rendering | `PlatformView`  | `com.hipster.chime/videoView` | `tileId` creation arg                      |

### Method surface

```dart
joinMeeting(meeting, attendee)  // Sends serialised JSON to native
leaveMeeting()
muteMic() / unmuteMic()
setSpeaker(enabled)
startLocalVideo() / stopLocalVideo()
switchCamera()
bindVideoView(tileId)           // Called by ChimeVideoView on creation
unbindVideoView(tileId)
startListening()                // Activates EventChannel stream
```

### EventChannel design

Every native observer callback (audio session, realtime, active speaker, video tile) sends a map through the single `EventChannel` as:

```json
{ "type": "onAudioSessionStarted", "message": "...", ... }
```

The `ChimeService.events` stream delivers `ChimeEvent` objects to the bloc. The bloc's `_onChimeEvent` handler dispatches on `e.type` via a `switch` statement. Unknown event types fall to `default: emit(state.copyWith(log: log))` — they are logged but cause no state change, making the app forward-compatible with future SDK event types.

### Signal/volume de-duplication

`onVolumeChanged` and `onSignalStrengthChanged` fire at very high frequency (dozens of times per second). Both the Android and iOS plugins track the last-emitted value per attendeeId and only send to the EventChannel on actual change. This prevents the Dart isolate from processing hundreds of no-op events per second.

```kotlin
// Android — only emit if changed
if (lastSignalStrength[attendeeId] == newSignal) return
lastSignalStrength[attendeeId] = newSignal
emit("onSignalStrengthChanged", ...)
```

---

## 6. Callback / Event Model

The assessment required explicit surfacing of the full Chime SDK observer event model. All required callbacks are implemented:

| SDK callback                       | Bloc handling                                       | User-visible outcome                    |
| ---------------------------------- | --------------------------------------------------- | --------------------------------------- |
| `onAudioSessionStarted`            | → `CallStatus.connected`                            | Teal status chip · waveform active      |
| `onAudioSessionStopped`            | → `CallStatus.disconnected` (unless auto-reconnect) | Grey status chip · screen pops in 2 s   |
| `onAudioSessionDropped`            | → `CallStatus.reconnecting`                         | Amber spinner banner                    |
| `onAudioSessionCancelledReconnect` | → triggers Dart retry logic                         | Counter banner (1/3 → 2/3 → 3/3)        |
| `onConnectionRecover`              | → `CallStatus.connected`                            | Teal status, reconnect count reset      |
| `onAttendeesJoined`                | → `remoteStatus: joined`, `remoteAttendeeId` set    | Remote status banner clears             |
| `onAttendeesLeft`                  | → `remoteStatus: left`, stats reset to '—'          | "[Role] left the call" red banner       |
| `onAttendeesDropped`               | → `remoteStatus: reconnecting`                      | "[Role] is reconnecting…" amber banner  |
| `onMuted` (remote)                 | → `isRemoteMuted: true`                             | Remote mute icon appears                |
| `onUnmuted` (remote)               | → `isRemoteMuted: false`                            | Remote mute icon hidden                 |
| `onActiveSpeaker`                  | → `isRemoteSpeaking` / `isLocalSpeaking`            | Waveform animation · PiP glow           |
| `onVolumeChanged`                  | → `remoteVolumeLevel` (live, no log entry)          | Diagnostics sheet live update           |
| `onSignalStrengthChanged`          | → `networkQuality`                                  | Diagnostics sheet: "Good" / "Low" / "—" |
| `onVideoTileAdded`                 | → `localTileId` or `remoteTileId`                   | Video tile renders in PlatformView      |
| `onVideoTileRemoved`               | → clears tile ID                                    | Video area falls back to avatar         |
| `onVideoTilePaused/Resumed`        | → logged                                            | Event log entry                         |
| `onVideoSessionStarted/Stopped`    | → logged                                            | Event log entry                         |
| `error` (native bridge)            | → `CallStatus.failed`                               | Red error banner                        |

### Self-join suppression

`onAttendeesJoined` fires for every attendee, including the local user when they join. Without a guard, the local user's own join event would set `remoteStatus: joined` before the remote participant arrives. The fix:

```dart
final isRemote = joinedId != null && joinedId != _lastAttendee?.attendeeId;
emit(state.copyWith(
  remoteStatus: isRemote ? RemoteParticipantStatus.joined : null,
  remoteAttendeeId: isRemote ? joinedId : null,
  log: log,
));
```

`null` passed to `copyWith` leaves the existing value unchanged — no state mutation happens for the self-join event.

---

## 7. Reconnect Strategy

### Two-tier approach

The reconnect strategy deliberately uses two tiers to avoid conflicting with the Chime SDK's own recovery:

**Tier 1 — SDK-internal reconnect:**
When the network drops, the Chime SDK fires `onAudioSessionDropped` and begins its own internal reconnect. The app transitions to `reconnecting` state and shows an amber banner, but does NOT start any Dart-level retry logic. The SDK is given the opportunity to heal the session itself.

**Tier 2 — Dart-level exponential backoff:**
Only when the SDK fires `onAudioSessionCancelledReconnect` (indicating the SDK has given up) does the app begin its own retry sequence.

```
Attempt 1: delay 1 s (2^0)
Attempt 2: delay 2 s (2^1)
Attempt 3: delay 4 s (2^2)
Max:       3 attempts (AppValues.maxReconnectAttempts)
Join timeout per attempt: 30 s (AppValues.joinTimeout)
```

Each retry calls `_onJoinRequested` internally with the cached `_lastMeeting` and `_lastAttendee`. The retry is a full re-join — the SDK creates a new session, which is the correct behaviour after `onAudioSessionCancelledReconnect` (the old session is dead).

### Reconnect guards

- **User leaves during reconnect:** `_onLeaveRequested` nulls `_lastMeeting` before returning. Any `Future.delayed` callback that fires after the leave will find `_lastMeeting == null` and abort immediately. No orphaned sessions.
- **App killed during reconnect:** State is not persisted. On cold start, the user sees the home screen. History is preserved because `CallRecord` was written at `CallStatus.connected`.
- **Duplicate reconnect suppression:** `_isAutoReconnecting` flag prevents `onAudioSessionStopped` (which the SDK fires between retries) from triggering an additional `disconnected` state or another retry cycle.

---

## 8. Token & Session Lifecycle

### Backend contract

The app integrates with a provided backend API. Two endpoints are used:

```
POST /meetings
  → MeetingInfo (meetingId, externalMeetingId, MediaPlacement)
  + AttendeeInfo (attendeeId, externalUserId, joinToken) — for the Agent

POST /meetings?type=client&meeting_id={id}
  → AttendeeInfo (attendeeId, externalUserId, joinToken) — for the Client
```

No token is stored on-device beyond the current session. `AttendeeInfo.joinToken` is passed directly to `joinMeeting()` on the native side and held only in memory by the SDK.

### Deep link carries MeetingInfo, not the token

The Agent's `joinToken` is never embedded in the deep link. The link carries only the `MeetingInfo` (server URLs, external meeting ID). The Client fetches their own token from the backend at join time using the `meetingId` extracted from the link. This means:

- A token cannot be stolen from an intercepted link.
- Each participant always has a fresh, individually-issued token.
- The backend can revoke access per-attendee by refusing to issue a token.

### Session teardown before re-join

The Amazon Chime SDK uses an internal audio client singleton that must be in `IDLE` state before `start()` is called. Before every `joinMeeting`, the plugin calls `teardownCurrentSession()` which removes all observers, calls `audioVideo.stop()`, and nulls the session reference. See Section 16 for the full bug description.

### API key management

API keys are managed via a three-priority chain at app startup:

```
Priority 1: --dart-define-from-file (build-time)
  → persisted to Android EncryptedSharedPreferences / iOS Keychain

Priority 2: Secure storage read
  → used on subsequent launches without dart-define

Priority 3: MissingApiKeyException thrown
  → app crashes at startup with clear fix instructions logged to dart:developer
```

Key rotation is handled by `SecureKeyStorage.updateKey(newKey)`. Key expiry (401 response) triggers `KeyExpiryInterceptor` which clears the cached key and rejects the request with a clear "session expired" message, prompting the user to rejoin (which will use the dart-define key if present).

---

## 9. Deep Link Architecture

### Two-step redirect

```
Agent generates:
  https://satyabratanayak.github.io/c/?data=<compressed-base64>
                │
                │  (shared via WhatsApp / SMS / clipboard)
                │
Client taps link → browser opens GitHub Pages
                │
                │  JavaScript: window.location = 'hipstercall://join?data=...'
                │
                │  OS fires URI scheme intent/universal link
                │
                ▼
           AVcall app opens via app_links package
```

### Why GitHub Pages redirect?

WhatsApp and most messaging apps do not open custom URI schemes (`hipstercall://`) when tapped — they require HTTPS URLs. The GitHub Pages page acts as a relay: an HTTPS URL that is tappable in any messenger, which immediately redirects to the custom scheme handled by the app.

### Payload encoding

`MeetingInfo` → compact JSON → zlib compress → base64url encode → URL query parameter

Compression reduces the payload from ~785 characters to ~348 characters, keeping the link within WhatsApp's single-line threshold and preventing unwanted line breaks in SMS.

### Client link acceptance

`ClientScreen` accepts three formats for maximum usability:

1. Full `https://satyabratanayak.github.io/c/?data=<base64>` — shared link
2. Full `hipstercall://join?data=<base64>` — direct scheme URI
3. Raw `<base64>` string — useful for testing / manual entry

All three are decoded by `DeepLinkPayload.fromBase64()`, which zlib-decompresses and parses the `MeetingInfo`. Malformed input is caught and surfaces a user-friendly error.

---

## 10. Security & Secrets Management

The assessment required no hardcoded secrets, environment config separation, and no sensitive data logged in production.

### What was done

| Requirement                    | Implementation                                                                                                                      |
| ------------------------------ | ----------------------------------------------------------------------------------------------------------------------------------- |
| No hardcoded API key           | `String.fromEnvironment('API_KEY')` — empty string if not injected                                                                  |
| Environment separation         | Two env files: `.env.dev` (LAN server) and `.env.prod` (production) — both git-ignored                                              |
| Secure storage at rest         | `flutter_secure_storage` — Android `EncryptedSharedPreferences` (Keystore-backed), iOS Keychain (Secure Enclave on capable devices) |
| No token logging in production | `LogInterceptor` wrapped in `if (kDebugMode)` — tokens only appear in debug DevTools logs                                           |
| Key expiry handling            | `KeyExpiryInterceptor` detects 401, clears stored key, surfaces clean error                                                         |
| Production vs debug            | `BuildConfig.DEBUG` (Android) and `#if DEBUG` (iOS) guard all native `Log.d` / `NSLog` calls                                        |

### What the app does NOT do

- Never log `joinToken` or `apiKey` to `print()` or any persistent log.
- Never embed tokens in deep links — only `MeetingInfo` (server URLs and meeting ID) travels in links.
- Never store `joinToken` on-device — it lives only in memory during the session.

---

## 11. Video Architecture

### PlatformView rendering

Video is rendered natively using Flutter's `PlatformView` mechanism, which embeds a native `View` (Android) or `UIView` (iOS) inside the Flutter widget tree.

```dart
// ChimeVideoView widget
Widget build(BuildContext context) {
  if (Platform.isAndroid) {
    return AndroidView(
      viewType: 'com.hipster.chime/videoView',
      creationParams: {'tileId': tileId},
      creationParamsCodec: const StandardMessageCodec(),
    );
  } else {
    return UiKitView(
      viewType: 'com.hipster.chime/videoView',
      creationParams: {'tileId': tileId},
      creationParamsCodec: const StandardMessageCodec(),
    );
  }
}
```

On the native side, `ChimeVideoViewFactory.create()` instantiates a `DefaultVideoRenderView` (Android) or `ChimeVideoView : UIView` (iOS) and calls `audioVideo.bindVideoView(tileId, view)` immediately. The Chime SDK then renders the video stream directly into that native view — no pixel copying through Dart.

### Video layout

```
┌─────────────────────────────────────────────┐
│  Remote video (16:9 full-screen)            │  ← ChimeVideoView(tileId: state.remoteTileId)
│  Falls back to role avatar when no tile     │    or VideoArea widget with avatar
│                                             │
│  ┌──────────┐                               │
│  │Local PiP │ ← Draggable · 90×120 · snap   │  ← LocalPip widget (4-corner snap)
│  │ (front   │   to corner on drag-end       │
│  │  camera) │                               │
│  └──────────┘                               │
│                                             │
│  ─ ─ ─ ─ Glass event log (collapsed) ─ ─ ─  │  ← GlassEventLog (tap to expand)
└─────────────────────────────────────────────┘
     ↑ CallControls: mic · speaker · cam · flip · leave
```

### PiP snap behaviour

The local camera preview is a `GestureDetector` + `Positioned` widget that tracks drag position in `_pipTempLeft` / `_pipTempTop`. On `onPanEnd`, it calculates the nearest of four anchor positions (`topLeft`, `topRight`, `bottomLeft`, `bottomRight`) and animates to the closest corner via `setState`. No third-party packages used.

### Camera permission guard

Before `CallStartVideoRequested` is dispatched, `_CallViewState` checks the current camera permission status. If denied, `_cameraWarning` is set via `setState` — no bloc event is dispatched, no SDK call is made. The amber banner is dismissible (✕ button) and contains a direct Settings link.

---

## 12. Observability — Event Log & Diagnostics

The assessment required structured logs, error classification, event timestamps, and a screen showing the last 50 Chime-related events.

### Event log

- **Capacity:** last 50 events (`AppValues.maxLogEntries`). New entries are prepended to the list; when the cap is hit, the tail is sliced off. This prevents unbounded memory growth in long calls.
- **`onVolumeChanged` excluded from log.** Volume events fire dozens of times per second. They update `remoteVolumeLevel` in state but are never appended to the log. Every other event type is logged.
- **Severity classification:**

  | Severity | Colour          | Trigger                                                                  |
  | -------- | --------------- | ------------------------------------------------------------------------ |
  | `error`  | Red `#E05C5C`   | `onAudioSessionCancelledReconnect`, any `*Error*`, `*Fail*`, `*denied*`  |
  | `warn`   | Amber `#FFB347` | `onAudioSessionDropped`, `onConnectionBecamePoor`, `*Dropped*`, `*Warn*` |
  | `info`   | Teal `#00B1AC`  | All other events                                                         |

- **Human-readable labels:** `CallEventLabels.of(type)` maps raw Chime SDK event strings (e.g., `onAudioSessionCancelledReconnect`) to concise labels (e.g., `"SDK reconnect cancelled"`). Raw type strings are never shown to users.
- **Timestamps:** `HH:mm:ss` format from `CallLogEntry.time` (set at the moment the event arrives in the Dart isolate).

### Diagnostics sheet

A bottom sheet opened by a diagnostics icon button, using `BlocProvider.value` so the sheet's `context.watch<CallBloc>()` can observe live state changes while the sheet is open — without needing to close and reopen it.

Fields:

- Call status · Muted · Speaker · Camera On/Off
- Network Quality ("Good" / "Low" / "—")
- Remote Volume Level ("High" / "Medium" / "Low" / "Silent" / "—")
- Remote tile ID (present = video active)
- Reconnect attempt count
- Local attendee ID · Meeting ID

A **Copy** button snapshots all fields to the clipboard with a 2-second "Copied ✓" flip animation.

### Global error handling

```dart
// main.dart
FlutterError.onError = (details) {
  dev.log('FlutterError: ...', name: 'GlobalErrorHandler', error: ...);
  FlutterError.presentError(details); // still shows red screen in debug
};
PlatformDispatcher.instance.onError = (error, stack) {
  dev.log('PlatformDispatcher error: ...', ...);
  return true; // prevents crash dialog in release
};
```

Both handlers route to `dart:developer` — visible in DevTools log tab with source name, never to `print()`.

---

## 13. Network Resilience Scoring

The assessment required: reconnect banner, timeout handling, exponential retry, stale session detection, and duplicate reconnect suppression. All five are implemented.

| Requirement                     | Implementation                                                                                                 |
| ------------------------------- | -------------------------------------------------------------------------------------------------------------- |
| Reconnect banner                | `TopBannerZone` shows amber spinner + attempt counter (`N/3`) during `reconnecting` state                      |
| Timeout handling                | `Future.timeout(AppValues.joinTimeout)` = 30 s on both initial join and each retry attempt                     |
| Exponential backoff             | Delays: 1 s / 2 s / 4 s. Formula: `Duration(seconds: 1 << (attempt - 1))`                                      |
| Stale session detection         | `_isAutoReconnecting` flag + null-check on `_lastMeeting` before any retry proceeds                            |
| Duplicate reconnect suppression | `onAudioSessionStopped` is suppressed during auto-reconnect; `_AutoRetryJoin` aborts if `_lastMeeting == null` |

---

## 14. Permission Handling

Permissions are handled at two points in the call lifecycle:

### At join time (in `_onJoinRequested`)

```
1. Permission.microphone.request()
   ├── granted            → continue
   ├── denied             → CallStatus.failed + error message
   └── permanentlyDenied  → openAppSettings() + CallStatus.failed

2. Permission.camera.request()     (runs even if mic was denied — camera is optional)
   ├── granted            → join continues normally, camera button enabled
   ├── denied             → cameraWarning set in CallState, join continues (audio-only)
   └── permanentlyDenied  → cameraWarning: "permanently denied" + Settings link
```

Camera permission failure does NOT block the call. Audio is the primary function; video is additive. This matches the real-world expectation that a user might deny camera access but still want to make an audio call.

### At camera-on tap (in `_CallViewState`)

The UI layer re-checks camera permission before dispatching `CallStartVideoRequested`. This handles the case where permission was denied at join but the user subsequently grants it in Settings and returns to the app. The check is a `Permission.camera.status` (non-blocking read, not a new request) to avoid re-triggering the system permission dialog unexpectedly.

---

## 15. Performance Discipline

### No jank during tile updates

`ChimeVideoView` is a `PlatformView` — the video frame rendering happens entirely on the native GPU pipeline, not in Flutter's raster thread. Tile add/remove operations (`onVideoTileAdded` → `emit`) cause a single `setState` equivalent (via BlocBuilder) that swaps a tile ID — no frame decoding or pixel manipulation in Dart.

### No duplicate event handling

The `EventChannel` subscription is created once in `_onJoinRequested` when `_eventSub == null`:

```dart
if (_eventSub == null) {
  _chimeService.startListening();
  _eventSub = _chimeService.events.listen(...);
}
```

Subsequent join calls (retries, rejoins) skip subscription creation. The subscription is cancelled only in `CallBloc.close()`. This prevents duplicate `_ChimeEventReceived` events during retry cycles.

### No memory leaks from listeners

- `StreamSubscription<ChimeEvent>` is cancelled in `CallBloc.close()`.
- `CallBloc` is disposed when `CallScreen` is unmounted (via `BlocProvider`).
- Native observers (Android `addAudioVideoObserver` etc.) are removed in `teardownCurrentSession()` before every join.
- `Timer` instances in `_CallViewState` are cancelled in `dispose()`.

### No frozen UI during join/leave/reconnect

All async operations (permission requests, `joinMeeting`, timer delays) execute in Bloc handlers — they are never blocking the UI thread. Bloc events are processed on the event loop, and each `emit()` causes a single, synchronous state update to all `BlocBuilder` listeners.

---

## 16. Native Platform Issues & Fixes

### Issue 1 — "STARTED is invalid" (Android)

**Symptom:** After the second or third join to a meeting, `audioVideo.start()` silently fails or throws:

```
Current audio client state STARTED is invalid for starting
```

**Root cause:** The Chime SDK uses an internal audio client singleton. If a previous `DefaultMeetingSession` was not explicitly stopped before creating a new one, the singleton remains in `STARTED` state and rejects the new `start()` call.

**Diagnosis:** Enabled the Chime SDK's `ConsoleLogger(LogLevel.DEBUG)` and found the state string in logcat. Cross-referenced with the [Amazon Chime SDK Android GitHub issues](https://github.com/aws/amazon-chime-sdk-android/issues).

**Fix:** Added `teardownCurrentSession()` called before every `joinMeeting`:

```kotlin
private fun teardownCurrentSession() {
    val session = meetingSession ?: return
    try {
        session.audioVideo.removeAudioVideoObserver(audioVideoObserver)
        session.audioVideo.removeRealtimeObserver(realtimeObserver)
        session.audioVideo.stop()  // ← returns audio client to IDLE
    } catch (e: Exception) {
        if (BuildConfig.DEBUG) Log.w(TAG, "teardown error (ignored)", e)
    } finally {
        meetingSession = null
        isMuted = false
    }
}
```

The equivalent teardown is implemented on iOS:

```swift
private func teardownCurrentSession() {
    guard let session = meetingSession else { return }
    session.audioVideo.removeAudioVideoObserver(observer: self)
    session.audioVideo.removeRealtimeObserver(observer: self)
    session.audioVideo.stop()
    meetingSession = nil
}
```

**Impact:** Without this fix, any call after the first in a session (retry, rejoin) would silently have no audio. With it, every join starts from a clean `IDLE` state.

### Issue 2 — iOS speaker routing

**Symptom:** No iOS equivalent of Android's `AudioManager.setSpeakerphoneOn(true)`.

**Fix:** `AVAudioSession.overrideOutputAudioPort`:

```swift
try AVAudioSession.sharedInstance()
    .overrideOutputAudioPort(enabled ? .speaker : .none)
```

This must be called **after** the Chime SDK configures the audio session. Calling it before `audioVideo.start()` has no effect because the SDK reconfigures `AVAudioSession` on start.

### Issue 3 — Background audio

**Android:** Chime SDK internally starts a `FOREGROUND_SERVICE` when `audioVideo.start()` is called. The manifest must declare `FOREGROUND_SERVICE` and (API 34+) `FOREGROUND_SERVICE_MICROPHONE` permissions. `MeetingForegroundService.kt` is the companion service class.

**iOS:** `UIBackgroundModes` = `audio` in `Info.plist` allows `AVAudioSession` to keep the session alive when the app goes to background. No Flutter-side code needed.

### Issue 4 — iOS physical device debug crash

Running in `flutter run --debug` on a physical iOS device causes the app to crash or fail to start audio. This is because the pre-compiled `AmazonChimeSDK.xcframework` binary is not compatible with Flutter's debug VM runtime on physical devices.

**Workaround:** Always use `--release` or `--profile` on physical iOS devices. The iOS simulator is unaffected.

**Reference:** [Flutter GitHub issues — iOS physical device debug builds](https://github.com/flutter/flutter/issues/184254)

---

## 17. Store-Readiness

| Checklist item                                                                                    | Status |
| ------------------------------------------------------------------------------------------------- | ------ |
| Bundle ID set (`com.hipster.avcall`)                                                              | ✅     |
| App name set (`AVcall`)                                                                           | ✅     |
| Custom app icon generated via `flutter_launcher_icons`                                            | ✅     |
| Adaptive icon (Android) with brand teal background                                                | ✅     |
| Release build instructions in README                                                              | ✅     |
| `.env.dev` / `.env.prod` separation                                                               | ✅     |
| `kDebugMode` guard on `LogInterceptor` (no token logs in production)                              | ✅     |
| `BuildConfig.DEBUG` / `#if DEBUG` guards on native log calls                                      | ✅     |
| iOS privacy strings in `Info.plist` (microphone, camera)                                          | ✅     |
| Android permissions in `AndroidManifest.xml` (RECORD_AUDIO, CAMERA, FOREGROUND_SERVICE, INTERNET) | ✅     |
| Android release keystore via env vars (never committed)                                           | ✅     |
| `signingConfigs.release` falls back to debug keystore for local `flutter run --release`           | ✅     |

---

## 18. Testing Strategy

Tests are written at three levels, following the principle that each layer should be independently testable without its neighbours.

### Bloc tests (`test/bloc/call_bloc_test.dart`)

Uses `bloc_test` to assert state sequences from event input. No widget tree, no platform channels.

Covered scenarios:

- `CallJoinRequested` → mic granted → `joining` → dispatches join → log entries correct
- Mic denied → `failed` with correct error message
- Mic permanently denied → `openAppSettings()` called + `failed`
- `CallLeaveRequested` → `leaveMeeting()` called → `disconnected`
- Reconnect backoff: `onAudioSessionCancelledReconnect` → 3 retry attempts → `failed`
- `onAudioSessionStarted` after retry → `connected`, reconnect count reset

### Model tests

- `DeepLinkPayload.toDeepLink()` → `fromBase64()` roundtrip
- Invalid Base64 input → `FormatException` caught correctly
- `MeetingInfo` / `AttendeeInfo` JSON serialisation
- `CallRecord.isExpired`, `formattedDuration`, `shortMeetingId`

### Screen smoke tests

- `AgentScreen` renders without error when wrapped in mock bloc
- Create Meeting button visible when `_deepLink == null`
- Loading indicator visible during `_loading == true`
- Error banner visible when `_error` is non-null

### Plugin unit tests (`plugins/aws_chime/test/`)

- `MethodChannel` mock for `muteMic`, `leaveMeeting`, `isMuted`
- Method calls reach the handler with correct arguments

---

## 19. Failure Matrix Summary

The full 28-scenario failure matrix is documented in [FailureMatrix.md](FailureMatrix.md). Key scenarios:

| Scenario                    | Handling                                              |
| --------------------------- | ----------------------------------------------------- |
| Mic permission denied       | `CallStatus.failed`, clear error, retry button        |
| Mic permanently denied      | `openAppSettings()` + `failed`                        |
| Camera permission denied    | Audio continues, persistent amber banner              |
| Network drop mid-call       | SDK tier 1 → Dart tier 2 backoff (1s/2s/4s)           |
| All retries exhausted       | `failed` state, "tap Retry to rejoin"                 |
| Leave during reconnect      | Guard on `_lastMeeting == null` prevents ghost rejoin |
| API 401 / 403               | `KeyExpiryInterceptor` clears key + friendly message  |
| API 404 (meeting not found) | "Meeting not found, link may have expired"            |
| Invalid deep link           | `FormatException` caught, "link appears invalid"      |
| App killed mid-call         | History preserved, clean cold start                   |
| Unrecognised Chime event    | Logged, no state change (forward-compatible)          |

---

## 20. Known Limitations & Honest Trade-offs

I want to be transparent about the boundaries and decisions that were made under time constraints.

### 1. Group calls are explicitly out of scope

The architecture was designed with 1:1 semantics. `remoteAttendeeId` is a single `String?`, not a list. Supporting group calls would require refactoring `CallState` to hold a `Map<String, AttendeeParticipantState>` and the video layer to support dynamic tile grids. The assessment brief confirms this is not required.

### 2. No end-to-end encryption of the deep link payload

The deep link payload contains `MeetingInfo` including media placement URLs. These are compressed and base64-encoded but not encrypted. Anyone with the link can extract the server endpoints. In a production system, the meeting info would be exchanged server-to-server rather than embedded in a client-side link. The current approach matches the constraints of the provided backend API (no server-to-server endpoint).

### 3. `joinToken` is not rotated on rejoin

When an Agent uses the call history to "Rejoin", the same `AttendeeInfo` (including the original `joinToken`) is reused. The backend may have expired this token. In that case, the join will fail with a 401, which is caught and shown as "Session expired." A production implementation would refetch a fresh token before each rejoin.

### 4. Session persistence across app restart

If the app is force-killed during a call, the meeting session is lost. On cold start, the user must create a new meeting or use the Agent's call history to rejoin. The Chime SDK does not support session restoration from a prior process. This is a platform constraint, not an architectural oversight.

### 5. Video orientation not handled

The `ChimeVideoView` PlatformView renders at the aspect ratio of the container (16:9). If a participant holds their phone in landscape while the other is in portrait, the remote video will appear letterboxed or pillarboxed. Handling orientation negotiation between participants is a non-trivial SDK-level concern that was deferred.

### 6. Network quality is display-only

`networkQuality` is derived from `onSignalStrengthChanged` which gives "High" or "Low". The Chime SDK does not expose bitrate values directly on mobile. True bitrate display would require native audio client stats APIs that are not yet exposed in the public SDK surface.

### 7. iOS debug mode on physical devices

As documented in Section 16, `flutter run --debug` does not work on physical iOS devices with this build. The workaround (`--release` or `--profile`) is documented in both the README and this note. This is a Chime SDK binary distribution constraint, not a Flutter limitation.

### 8. Single backend integration point

The app is wired to `https://assess.hipster-dev.com/api` as the production endpoint. There is no multi-tenant, multi-environment backend routing. Changing the backend requires rebuilding with a new `BASE_URL` dart-define value.

---

## Final Remarks

Building AVcall was a genuinely challenging and rewarding exercise. The Amazon Chime SDK is powerful but comes with real integration complexity — especially around the audio client singleton lifecycle, native observer patterns, and the iOS binary distribution constraint. Solving these problems required reading native SDK source code, cross-referencing GitHub issues, and iterating on the bridge layer carefully.

The architectural decisions — Bloc for state management, `part`/`part of` for handler decomposition, first-party plugin for the native bridge, compressed deep links via GitHub Pages redirect — were all made deliberately, with clear trade-offs considered. Where I made compromises (token rotation, orientation handling, group call support), I have tried to be honest about why and what the right production solution would look like.

The codebase as submitted passes `flutter analyze` with zero issues, has unit test coverage at the bloc, model, screen, and plugin levels, and runs in release mode on both Android and iOS physical devices.

---

_This document is part of the assessment submission. For setup instructions see [README.md](README.md). For the full failure matrix see [FailureMatrix.md](FailureMatrix.md). For native platform bug documentation see [NATIVE_ISSUES.md](NATIVE_ISSUES.md)._
