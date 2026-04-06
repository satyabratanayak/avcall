import Foundation
import AVFoundation
import Flutter
import AmazonChimeSDK
import AmazonChimeSDKMedia

private let kVideoViewType = "com.hipster.chime/videoView"

/**
 * Flutter plugin wrapping the Amazon Chime SDK (iOS) for audio/video meetings.
 *
 * The plugin calls the Chime SDK's public API (imported via CocoaPods) and
 * forwards lifecycle events to Dart via FlutterEventChannel.
 *
 * Video rendering uses DefaultVideoRenderView — a public SDK class — embedded
 * via Flutter's PlatformView mechanism. ChimeVideoViewFactory is registered
 * in register(with:) so Flutter widgets can bind tiles to native views.
 *
 * Auto-registered by GeneratedPluginRegistrant; no AppDelegate changes needed.
 */
public class AwsChimePlugin: NSObject, FlutterPlugin, FlutterStreamHandler {

    // fileprivate so ChimeVideoView (same file) can access for bindVideoView
    fileprivate var meetingSession: DefaultMeetingSession?
    private var eventSink: FlutterEventSink?
    // SDK 0.27 removed realtimeLocalAudioMuted() — track state locally instead.
    private var _isMuted = false

    // Tracks last-seen values so we only emit signal/volume events on CHANGE.
    private var lastSignalStrength = [String: String]()
    private var lastVolumeLevel    = [String: String]()

    // MARK: - Registration

    public static func register(with registrar: FlutterPluginRegistrar) {
        let methodChannel = FlutterMethodChannel(
            name: "com.hipster.chime/method",
            binaryMessenger: registrar.messenger()
        )
        let eventChannel = FlutterEventChannel(
            name: "com.hipster.chime/events",
            binaryMessenger: registrar.messenger()
        )
        let instance = AwsChimePlugin()
        registrar.addMethodCallDelegate(instance, channel: methodChannel)
        eventChannel.setStreamHandler(instance)

        // Register the PlatformView factory so Flutter widgets can render video tiles.
        registrar.register(ChimeVideoViewFactory(plugin: instance), withId: kVideoViewType)
    }

    // MARK: - FlutterStreamHandler

    public func onListen(withArguments arguments: Any?,
                         eventSink events: @escaping FlutterEventSink) -> FlutterError? {
        self.eventSink = events; return nil
    }
    public func onCancel(withArguments arguments: Any?) -> FlutterError? {
        self.eventSink = nil; return nil
    }

    // MARK: - Method handling

    public func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
        switch call.method {

        case "joinMeeting":
            guard let args        = call.arguments as? [String: Any],
                  let meetingJson  = args["meeting"]  as? String,
                  let attendeeJson = args["attendee"] as? String else {
                result(FlutterError(code: "INVALID_ARG",
                                    message: "meeting and attendee are required", details: nil))
                return
            }
            joinMeeting(meetingJson: meetingJson, attendeeJson: attendeeJson, result: result)

        case "leaveMeeting":
            leaveMeeting(result: result)

        case "muteMic":
            _ = meetingSession?.audioVideo.realtimeLocalMute()
            _isMuted = true; result(nil)

        case "unmuteMic":
            _ = meetingSession?.audioVideo.realtimeLocalUnmute()
            _isMuted = false; result(nil)

        case "isMuted":
            result(_isMuted)

        case "toggleSpeaker":
            let enabled = (call.arguments as? [String: Any])?["enabled"] as? Bool ?? false
            do {
                try AVAudioSession.sharedInstance()
                    .overrideOutputAudioPort(enabled ? .speaker : .none)
                result(nil)
            } catch {
                result(FlutterError(code: "SPEAKER_ERROR",
                                    message: error.localizedDescription, details: nil))
            }

        case "startLocalVideo":
            do {
                try meetingSession?.audioVideo.startLocalVideo(); result(nil)
            } catch {
                result(FlutterError(code: "VIDEO_ERROR",
                                    message: error.localizedDescription, details: nil))
            }

        case "stopLocalVideo":
            meetingSession?.audioVideo.stopLocalVideo(); result(nil)

        case "switchCamera":
            meetingSession?.audioVideo.switchCamera(); result(nil)

        default:
            result(FlutterMethodNotImplemented)
        }
    }

    // MARK: - Session lifecycle

    private func teardownCurrentSession() {
        guard let session = meetingSession else { return }
        session.audioVideo.stopLocalVideo()
        session.audioVideo.stopRemoteVideo()
        session.audioVideo.removeAudioVideoObserver(observer: self)
        session.audioVideo.removeRealtimeObserver(observer: self)
        session.audioVideo.removeVideoTileObserver(observer: self)
        session.audioVideo.removeActiveSpeakerObserver(observer: self)
        session.audioVideo.stop()
        meetingSession = nil
        _isMuted = false
        lastSignalStrength.removeAll()
        lastVolumeLevel.removeAll()
        #if DEBUG
        NSLog("[AwsChimePlugin] Session torn down")
        #endif
    }

    private func joinMeeting(meetingJson: String,
                             attendeeJson: String,
                             result: @escaping FlutterResult) {
        teardownCurrentSession()
        do {
            guard
                let mData = meetingJson.data(using: .utf8),
                let aData = attendeeJson.data(using: .utf8),
                let m  = try JSONSerialization.jsonObject(with: mData)  as? [String: Any],
                let a  = try JSONSerialization.jsonObject(with: aData)  as? [String: Any],
                let mp = m["MediaPlacement"] as? [String: Any]
            else {
                result(FlutterError(code: "PARSE_ERROR",
                                    message: "Failed to parse meeting/attendee JSON", details: nil))
                return
            }

            let mediaPlacement = MediaPlacement(
                audioFallbackUrl:  mp["AudioFallbackUrl"]  as? String ?? "",
                audioHostUrl:      mp["AudioHostUrl"]      as? String ?? "",
                signalingUrl:      mp["SignalingUrl"]       as? String ?? "",
                turnControlUrl:    mp["TurnControlUrl"]     as? String ?? "",
                eventIngestionUrl: mp["EventIngestionUrl"]  as? String
            )
            let meetingResponse = CreateMeetingResponse(meeting: Meeting(
                externalMeetingId: m["ExternalMeetingId"] as? String,
                mediaPlacement:    mediaPlacement,
                mediaRegion:       m["MediaRegion"]       as? String ?? "ap-southeast-1",
                meetingId:         m["MeetingId"]         as? String ?? ""
            ))
            let attendeeResponse = CreateAttendeeResponse(attendee: Attendee(
                attendeeId:     a["AttendeeId"]     as? String ?? "",
                externalUserId: a["ExternalUserId"] as? String ?? "",
                joinToken:      a["JoinToken"]      as? String ?? ""
            ))

            let configuration = MeetingSessionConfiguration(
                createMeetingResponse:  meetingResponse,
                createAttendeeResponse: attendeeResponse
            )

            #if DEBUG
            let logger = ConsoleLogger(name: "AwsChimePlugin", level: .DEBUG)
            #else
            let logger = ConsoleLogger(name: "AwsChimePlugin", level: .ERROR)
            #endif
            meetingSession = DefaultMeetingSession(configuration: configuration, logger: logger)

            meetingSession?.audioVideo.addAudioVideoObserver(observer: self)
            meetingSession?.audioVideo.addRealtimeObserver(observer: self)
            meetingSession?.audioVideo.addVideoTileObserver(observer: self)
            meetingSession?.audioVideo.addActiveSpeakerObserver(
                policy: DefaultActiveSpeakerPolicy(), observer: self)
            try meetingSession?.audioVideo.start()
            // Start receiving remote video tiles immediately after joining.
            meetingSession?.audioVideo.startRemoteVideo()

            result(nil)
        } catch {
            result(FlutterError(code: "JOIN_ERROR",
                                message: error.localizedDescription, details: nil))
        }
    }

    private func leaveMeeting(result: @escaping FlutterResult) {
        teardownCurrentSession(); result(nil)
    }

    // MARK: - Event emission

    private func emit(type: String, data: [String: Any] = [:]) {
        DispatchQueue.main.async {
            self.eventSink?(["type": type, "data": data])
        }
    }
}

// MARK: - AudioVideoObserver

extension AwsChimePlugin: AudioVideoObserver {
    public func audioSessionDidStartConnecting(reconnecting: Bool) {
        emit(type: "onAudioSessionStartConnecting", data: ["reconnecting": reconnecting])
    }
    public func audioSessionDidStart(reconnecting: Bool) {
        emit(type: "onAudioSessionStarted", data: ["reconnecting": reconnecting])
    }
    public func audioSessionDidDrop()    { emit(type: "onAudioSessionDropped") }
    public func audioSessionDidStopWithStatus(sessionStatus: MeetingSessionStatus) {
        emit(type: "onAudioSessionStopped",
             data: ["statusCode": sessionStatus.statusCode.description])
    }
    public func audioSessionDidCancelReconnect() { emit(type: "onAudioSessionCancelledReconnect") }
    public func connectionDidRecover()    { emit(type: "onConnectionRecover") }
    public func connectionDidBecomePoor() { emit(type: "onConnectionBecamePoor") }
    public func videoSessionDidStartConnecting() { emit(type: "onVideoSessionStartConnecting") }
    public func videoSessionDidStartWithStatus(sessionStatus: MeetingSessionStatus) {
        emit(type: "onVideoSessionStarted",
             data: ["statusCode": sessionStatus.statusCode.description])
    }
    public func videoSessionDidStopWithStatus(sessionStatus: MeetingSessionStatus) {
        emit(type: "onVideoSessionStopped",
             data: ["statusCode": sessionStatus.statusCode.description])
    }
    public func remoteVideoSourcesDidBecomeAvailable(sources: [RemoteVideoSource])   {}
    public func remoteVideoSourcesDidBecomeUnavailable(sources: [RemoteVideoSource]) {}
    public func cameraSendAvailabilityDidChange(available: Bool)                     {}
}

// MARK: - RealtimeObserver

extension AwsChimePlugin: RealtimeObserver {
    public func attendeesDidJoin(attendeeInfo: [AttendeeInfo]) {
        attendeeInfo.forEach {
            emit(type: "onAttendeesJoined",
                 data: ["attendeeId": $0.attendeeId, "externalUserId": $0.externalUserId])
        }
    }
    public func attendeesDidLeave(attendeeInfo: [AttendeeInfo]) {
        attendeeInfo.forEach { emit(type: "onAttendeesLeft",    data: ["attendeeId": $0.attendeeId]) }
    }
    public func attendeesDidMute(attendeeInfo: [AttendeeInfo]) {
        attendeeInfo.forEach { emit(type: "onMuted",            data: ["attendeeId": $0.attendeeId]) }
    }
    public func attendeesDidUnmute(attendeeInfo: [AttendeeInfo]) {
        attendeeInfo.forEach { emit(type: "onUnmuted",          data: ["attendeeId": $0.attendeeId]) }
    }
    public func attendeesDidDrop(attendeeInfo: [AttendeeInfo]) {
        attendeeInfo.forEach { emit(type: "onAttendeesDropped", data: ["attendeeId": $0.attendeeId]) }
    }
    public func volumeDidChange(volumeUpdates: [VolumeUpdate]) {
        for update in volumeUpdates {
            let level = "\(update.volumeLevel)"          // notSpeaking | low | medium | high | highest | muted
            let aid   = update.attendeeInfo.attendeeId
            guard lastVolumeLevel[aid] != level else { continue }
            lastVolumeLevel[aid] = level
            emit(type: "onVolumeChanged", data: ["attendeeId": aid, "volume": level])
        }
    }
    public func signalStrengthDidChange(signalUpdates: [SignalUpdate]) {
        for update in signalUpdates {
            let level = "\(update.signalStrength)"       // none | low | high
            let aid   = update.attendeeInfo.attendeeId
            guard lastSignalStrength[aid] != level else { continue }
            lastSignalStrength[aid] = level
            emit(type: "onSignalStrengthChanged", data: ["attendeeId": aid, "signalStrength": level])
        }
    }
}

// MARK: - VideoTileObserver

extension AwsChimePlugin: VideoTileObserver {
    public func videoTileDidAdd(tileState: VideoTileState) {
        #if DEBUG
        NSLog("[AwsChimePlugin] videoTileDidAdd tileId=%d local=%d",
              tileState.tileId, tileState.isLocalTile ? 1 : 0)
        #endif
        emit(type: "onVideoTileAdded", data: [
            "tileId":      tileState.tileId,
            "attendeeId":  tileState.attendeeId,
            "isLocalTile": tileState.isLocalTile,
        ])
    }
    public func videoTileDidRemove(tileState: VideoTileState) {
        emit(type: "onVideoTileRemoved", data: [
            "tileId":      tileState.tileId,
            "attendeeId":  tileState.attendeeId,
            "isLocalTile": tileState.isLocalTile,
        ])
    }
    public func videoTileDidPause(tileState: VideoTileState) {
        emit(type: "onVideoTilePaused",
             data: ["tileId": tileState.tileId, "isLocalTile": tileState.isLocalTile])
    }
    public func videoTileDidResume(tileState: VideoTileState) {
        emit(type: "onVideoTileResumed",
             data: ["tileId": tileState.tileId, "isLocalTile": tileState.isLocalTile])
    }
    public func videoTileSizeDidChange(tileState: VideoTileState) {
        emit(type: "onVideoTileSizeChanged", data: [
            "tileId": tileState.tileId,
            "width":  tileState.videoStreamContentWidth,
            "height": tileState.videoStreamContentHeight,
        ])
    }
}

// MARK: - ActiveSpeakerObserver

extension AwsChimePlugin: ActiveSpeakerObserver {
    public var observerId: String { return "AwsChimePluginActiveSpeaker" }

    public func activeSpeakerDidDetect(attendeeInfo: [AttendeeInfo]) {
        // Always emit — empty string means nobody is speaking so Dart clears both flags.
        let speakerId = attendeeInfo.first?.attendeeId ?? ""
        emit(type: "onActiveSpeaker", data: ["attendeeId": speakerId])
    }

    public func activeSpeakerDidChange(scores: [AttendeeInfo: Double]) {}
}

// MARK: - PlatformView: Video Tile Renderer

/**
 * Creates a DefaultVideoRenderView for the given Chime tile ID and binds it
 * so the SDK decodes and renders video frames directly into the Flutter layout.
 *
 * DefaultVideoRenderView is part of the Chime SDK's public API. bindVideoView
 * is the only supported way to display video frames inside a Flutter layout.
 */
class ChimeVideoViewFactory: NSObject, FlutterPlatformViewFactory {
    private weak var plugin: AwsChimePlugin?

    init(plugin: AwsChimePlugin) {
        self.plugin = plugin; super.init()
    }

    func create(withFrame frame: CGRect,
                viewIdentifier viewId: Int64,
                arguments args: Any?) -> FlutterPlatformView {
        let tileId = (args as? [String: Any])?["tileId"] as? Int ?? -1
        return ChimeVideoView(frame: frame, tileId: tileId, plugin: plugin)
    }

    func createArgsCodec() -> FlutterMessageCodec & NSObjectProtocol {
        return FlutterStandardMessageCodec.sharedInstance()
    }
}

class ChimeVideoView: NSObject, FlutterPlatformView {
    private let renderView: DefaultVideoRenderView
    private let tileId: Int
    private weak var plugin: AwsChimePlugin?

    init(frame: CGRect, tileId: Int, plugin: AwsChimePlugin?) {
        self.tileId     = tileId
        self.plugin     = plugin
        self.renderView = DefaultVideoRenderView(frame: frame)
        self.renderView.contentMode  = .scaleAspectFill  // fill tile, no letterbox
        self.renderView.clipsToBounds = true             // clip overflow from fill
        super.init()
        if tileId >= 0, let session = plugin?.meetingSession {
            session.audioVideo.bindVideoView(videoView: renderView, tileId: tileId)
            #if DEBUG
            NSLog("[ChimeVideoView] bindVideoView tileId=%d", tileId)
            #endif
        }
    }

    func view() -> UIView { return renderView }
}
