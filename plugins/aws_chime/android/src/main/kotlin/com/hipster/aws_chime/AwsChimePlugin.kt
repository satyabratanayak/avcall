package com.hipster.aws_chime

import android.content.Context
import android.content.Intent
import android.media.AudioManager
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.util.Log
import android.view.View
import com.amazonaws.services.chime.sdk.meetings.audiovideo.AttendeeInfo
import com.amazonaws.services.chime.sdk.meetings.audiovideo.AudioVideoObserver
import com.amazonaws.services.chime.sdk.meetings.audiovideo.SignalUpdate
import com.amazonaws.services.chime.sdk.meetings.audiovideo.VolumeUpdate
import com.amazonaws.services.chime.sdk.meetings.audiovideo.audio.activespeakerdetector.ActiveSpeakerObserver
import com.amazonaws.services.chime.sdk.meetings.audiovideo.audio.activespeakerpolicy.DefaultActiveSpeakerPolicy
import com.amazonaws.services.chime.sdk.meetings.audiovideo.video.DefaultVideoRenderView
import com.amazonaws.services.chime.sdk.meetings.audiovideo.video.RemoteVideoSource
import com.amazonaws.services.chime.sdk.meetings.audiovideo.video.VideoTileObserver
import com.amazonaws.services.chime.sdk.meetings.audiovideo.video.VideoTileState
import com.amazonaws.services.chime.sdk.meetings.realtime.RealtimeObserver
import com.amazonaws.services.chime.sdk.meetings.session.*
import com.amazonaws.services.chime.sdk.meetings.utils.logger.ConsoleLogger
import com.amazonaws.services.chime.sdk.meetings.utils.logger.LogLevel
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.StandardMessageCodec
import io.flutter.plugin.platform.PlatformView
import io.flutter.plugin.platform.PlatformViewFactory
import org.json.JSONObject

private const val TAG              = "AwsChimePlugin"
private const val METHOD_CHANNEL   = "com.hipster.chime/method"
private const val EVENT_CHANNEL    = "com.hipster.chime/events"
private const val VIDEO_VIEW_TYPE  = "com.hipster.chime/videoView"

/**
 * Flutter plugin wrapping the Amazon Chime SDK for audio/video meetings.
 *
 * The plugin calls the Chime SDK's public API (imported via Gradle) and
 * forwards lifecycle events to Dart via [EventChannel].
 *
 * Video rendering uses [DefaultVideoRenderView] — a public SDK class — embedded
 * via Flutter's PlatformView mechanism. [ChimeVideoViewFactory] is registered
 * in [onAttachedToEngine] so Flutter widgets can bind a tile to a native view.
 *
 * Auto-registered by GeneratedPluginRegistrant; no MainActivity changes needed.
 */
class AwsChimePlugin : FlutterPlugin,
    MethodChannel.MethodCallHandler,
    EventChannel.StreamHandler,
    VideoTileObserver {

    private lateinit var context: Context
    private lateinit var methodChannel: MethodChannel
    private lateinit var eventChannel: EventChannel

    private var meetingSession: DefaultMeetingSession? = null
    private var eventSink: EventChannel.EventSink? = null
    private var isMuted = false

    // Tracks last-seen values so we only emit signal/volume events on CHANGE.
    private val lastSignalStrength = mutableMapOf<String, String>()
    private val lastVolumeLevel    = mutableMapOf<String, String>()

    // ─── FlutterPlugin ────────────────────────────────────────────────────────

    override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        context = binding.applicationContext

        methodChannel = MethodChannel(binding.binaryMessenger, METHOD_CHANNEL)
        methodChannel.setMethodCallHandler(this)

        eventChannel = EventChannel(binding.binaryMessenger, EVENT_CHANNEL)
        eventChannel.setStreamHandler(this)

        // Register the PlatformView factory so Flutter widgets can render video tiles.
        binding.platformViewRegistry.registerViewFactory(
            VIDEO_VIEW_TYPE,
            ChimeVideoViewFactory(this),
        )

        if (BuildConfig.DEBUG) Log.d(TAG, "AwsChimePlugin attached to engine")
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        methodChannel.setMethodCallHandler(null)
        eventChannel.setStreamHandler(null)
        teardownCurrentSession()
        if (BuildConfig.DEBUG) Log.d(TAG, "AwsChimePlugin detached from engine")
    }

    // ─── EventChannel.StreamHandler ──────────────────────────────────────────

    override fun onListen(arguments: Any?, events: EventChannel.EventSink) { eventSink = events }
    override fun onCancel(arguments: Any?) { eventSink = null }

    // ─── MethodChannel.MethodCallHandler ─────────────────────────────────────

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "joinMeeting" -> {
                val meetingJson  = call.argument<String>("meeting")
                    ?: return result.error("INVALID_ARG", "meeting is required", null)
                val attendeeJson = call.argument<String>("attendee")
                    ?: return result.error("INVALID_ARG", "attendee is required", null)
                joinMeeting(meetingJson, attendeeJson, result)
            }
            "leaveMeeting"     -> leaveMeeting(result)
            "muteMic"          -> { meetingSession?.audioVideo?.realtimeLocalMute();   isMuted = true;  result.success(null) }
            "unmuteMic"        -> { meetingSession?.audioVideo?.realtimeLocalUnmute(); isMuted = false; result.success(null) }
            "isMuted"          -> result.success(isMuted)
            "toggleSpeaker"    -> {
                val enabled = call.argument<Boolean>("enabled") ?: false
                val am = context.getSystemService(Context.AUDIO_SERVICE) as AudioManager
                am.isSpeakerphoneOn = enabled
                if (BuildConfig.DEBUG) Log.d(TAG, "Speaker ${if (enabled) "ON" else "OFF"}")
                result.success(null)
            }
            "startLocalVideo"  -> try { meetingSession?.audioVideo?.startLocalVideo(); result.success(null) }
                                   catch (e: Exception) { result.error("VIDEO_ERROR", e.message, null) }
            "stopLocalVideo"   -> try { meetingSession?.audioVideo?.stopLocalVideo();  result.success(null) }
                                   catch (e: Exception) { result.error("VIDEO_ERROR", e.message, null) }
            "switchCamera"     -> try { meetingSession?.audioVideo?.switchCamera();    result.success(null) }
                                   catch (e: Exception) { result.error("CAMERA_ERROR", e.message, null) }
            else               -> result.notImplemented()
        }
    }

    // ─── Video tile binding (called by ChimeVideoView PlatformView) ───────────

    /**
     * Binds a [DefaultVideoRenderView] to the given tile so the Chime SDK
     * can decode and render video frames into it.
     */
    internal fun bindVideoView(view: DefaultVideoRenderView, tileId: Int) {
        meetingSession?.audioVideo?.bindVideoView(view, tileId)
        if (BuildConfig.DEBUG) Log.d(TAG, "bindVideoView tileId=$tileId")
    }

    internal fun unbindVideoView(tileId: Int) {
        try { meetingSession?.audioVideo?.unbindVideoView(tileId) } catch (_: Exception) {}
        if (BuildConfig.DEBUG) Log.d(TAG, "unbindVideoView tileId=$tileId")
    }

    // ─── Session lifecycle ────────────────────────────────────────────────────

    /**
     * Cleanly stops the current session before a new one starts.
     * Without this, the Chime audio client stays in STARTED state and ignores
     * new start calls: "Current audio client state STARTED is invalid".
     */
    private fun teardownCurrentSession() {
        val session = meetingSession ?: return
        try {
            session.audioVideo.stopLocalVideo()
            session.audioVideo.removeAudioVideoObserver(audioVideoObserver)
            session.audioVideo.removeRealtimeObserver(realtimeObserver)
            session.audioVideo.removeVideoTileObserver(this)
            session.audioVideo.removeActiveSpeakerObserver(activeSpeakerObserver)
            session.audioVideo.stop()
        } catch (e: Exception) {
            if (BuildConfig.DEBUG) Log.w(TAG, "Session teardown error (ignored)", e)
        } finally {
            meetingSession = null
            isMuted = false
            lastSignalStrength.clear()
            lastVolumeLevel.clear()
            // Dismiss the foreground service notification now that the call is over.
            stopMeetingService()
            if (BuildConfig.DEBUG) Log.d(TAG, "Session torn down")
        }
    }

    private fun joinMeeting(
        meetingJson: String,
        attendeeJson: String,
        result: MethodChannel.Result,
    ) {
        teardownCurrentSession()
        try {
            val m  = JSONObject(meetingJson)
            val mp = m.getJSONObject("MediaPlacement")
            val a  = JSONObject(attendeeJson)

            val configuration = MeetingSessionConfiguration(
                CreateMeetingResponse(
                    Meeting(
                        ExternalMeetingId = m.optString("ExternalMeetingId").takeIf { it.isNotEmpty() },
                        MediaPlacement = MediaPlacement(
                            AudioFallbackUrl  = mp.getString("AudioFallbackUrl"),
                            AudioHostUrl      = mp.getString("AudioHostUrl"),
                            SignalingUrl      = mp.getString("SignalingUrl"),
                            TurnControlUrl    = mp.getString("TurnControlUrl"),
                            EventIngestionUrl = mp.optString("EventIngestionUrl").takeIf { it.isNotEmpty() },
                        ),
                        MediaRegion = m.getString("MediaRegion"),
                        MeetingId   = m.getString("MeetingId"),
                    )
                ),
                CreateAttendeeResponse(
                    Attendee(
                        AttendeeId     = a.getString("AttendeeId"),
                        ExternalUserId = a.getString("ExternalUserId"),
                        JoinToken      = a.getString("JoinToken"),
                    )
                ),
            )

            val logLevel = if (BuildConfig.DEBUG) LogLevel.DEBUG else LogLevel.ERROR
            meetingSession = DefaultMeetingSession(configuration, ConsoleLogger(logLevel), context)
            meetingSession!!.audioVideo.addAudioVideoObserver(audioVideoObserver)
            meetingSession!!.audioVideo.addRealtimeObserver(realtimeObserver)
            meetingSession!!.audioVideo.addVideoTileObserver(this)
            meetingSession!!.audioVideo.addActiveSpeakerObserver(
                DefaultActiveSpeakerPolicy(), activeSpeakerObserver)
            meetingSession!!.audioVideo.start()
            // Start the video session so the SDK is ready to send/receive video tiles.
            meetingSession!!.audioVideo.startRemoteVideo()

            // Keep the process alive in the background via a foreground service.
            startMeetingService()

            if (BuildConfig.DEBUG) Log.d(TAG, "Session started: ${m.getString("MeetingId")}")
            result.success(null)
        } catch (e: Exception) {
            Log.e(TAG, "joinMeeting failed", e)
            result.error("JOIN_ERROR", e.message, null)
        }
    }

    private fun leaveMeeting(result: MethodChannel.Result) {
        try { teardownCurrentSession(); result.success(null) }
        catch (e: Exception) { result.error("LEAVE_ERROR", e.message, null) }
    }

    // ─── Background foreground-service helpers ────────────────────────────────

    /**
     * Starts the app's [MeetingForegroundService] so Android keeps the process
     * alive (and thus the Chime audio client running) when backgrounded.
     *
     * The service class lives in the host app's package; we resolve it by
     * combining the application package name with the class simple name so
     * the plugin remains decoupled from the app's exact package.
     */
    private fun startMeetingService() {
        try {
            val intent = Intent(context, MeetingForegroundService::class.java).apply {
                action = MeetingForegroundService.ACTION_START
            }
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                context.startForegroundService(intent)
            } else {
                context.startService(intent)
            }
            if (BuildConfig.DEBUG) Log.d(TAG, "MeetingForegroundService started")
        } catch (e: Exception) {
            Log.w(TAG, "Could not start MeetingForegroundService (background audio may not work)", e)
        }
    }

    private fun stopMeetingService() {
        try {
            val intent = Intent(context, MeetingForegroundService::class.java).apply {
                action = MeetingForegroundService.ACTION_STOP
            }
            context.startService(intent)
            if (BuildConfig.DEBUG) Log.d(TAG, "MeetingForegroundService stopped")
        } catch (e: Exception) {
            Log.w(TAG, "Could not stop MeetingForegroundService", e)
        }
    }

    // ─── Event emission ───────────────────────────────────────────────────────

    private fun emit(type: String, data: Map<String, Any?> = emptyMap()) {
        Handler(Looper.getMainLooper()).post {
            try { eventSink?.success(mapOf("type" to type, "data" to data)) }
            catch (e: Exception) { Log.e(TAG, "emit error '$type'", e) }
        }
    }

    // ─── AudioVideoObserver ───────────────────────────────────────────────────

    private val audioVideoObserver = object : AudioVideoObserver {
        override fun onAudioSessionStartedConnecting(reconnecting: Boolean) {
            emit("onAudioSessionStartConnecting", mapOf("reconnecting" to reconnecting))
        }
        override fun onAudioSessionStarted(reconnecting: Boolean) {
            if (BuildConfig.DEBUG) Log.d(TAG, "onAudioSessionStarted reconnecting=$reconnecting")
            emit("onAudioSessionStarted", mapOf("reconnecting" to reconnecting))
        }
        override fun onAudioSessionDropped()  { emit("onAudioSessionDropped") }
        override fun onAudioSessionStopped(s: MeetingSessionStatus) {
            emit("onAudioSessionStopped", mapOf("statusCode" to s.statusCode.toString()))
        }
        override fun onAudioSessionCancelledReconnect() { emit("onAudioSessionCancelledReconnect") }
        override fun onConnectionRecovered()            { emit("onConnectionRecover") }
        override fun onConnectionBecamePoor()           { emit("onConnectionBecamePoor") }
        override fun onVideoSessionStartedConnecting()  { emit("onVideoSessionStartConnecting") }
        override fun onVideoSessionStarted(s: MeetingSessionStatus) {
            emit("onVideoSessionStarted", mapOf("statusCode" to s.statusCode.toString()))
        }
        override fun onVideoSessionStopped(s: MeetingSessionStatus) {
            emit("onVideoSessionStopped", mapOf("statusCode" to s.statusCode.toString()))
        }
        override fun onRemoteVideoSourceAvailable(sources: List<RemoteVideoSource>)   {}
        override fun onRemoteVideoSourceUnavailable(sources: List<RemoteVideoSource>) {}
        override fun onCameraSendAvailabilityUpdated(available: Boolean)              {}
    }

    // ─── RealtimeObserver ────────────────────────────────────────────────────

    private val realtimeObserver = object : RealtimeObserver {
        override fun onAttendeesJoined(attendeeInfo: Array<AttendeeInfo>) {
            attendeeInfo.forEach {
                emit("onAttendeesJoined", mapOf(
                    "attendeeId"     to it.attendeeId,
                    "externalUserId" to it.externalUserId,
                ))
            }
        }
        override fun onAttendeesLeft(a: Array<AttendeeInfo>)    { a.forEach { emit("onAttendeesLeft",    mapOf("attendeeId" to it.attendeeId)) } }
        override fun onAttendeesMuted(a: Array<AttendeeInfo>)   { a.forEach { emit("onMuted",            mapOf("attendeeId" to it.attendeeId)) } }
        override fun onAttendeesUnmuted(a: Array<AttendeeInfo>) { a.forEach { emit("onUnmuted",          mapOf("attendeeId" to it.attendeeId)) } }
        override fun onAttendeesDropped(a: Array<AttendeeInfo>) { a.forEach { emit("onAttendeesDropped", mapOf("attendeeId" to it.attendeeId)) } }
        override fun onSignalStrengthChanged(s: Array<SignalUpdate>) {
            s.forEach { update ->
                val aid   = update.attendeeInfo.attendeeId
                val level = update.signalStrength.name          // NotSent | Low | High
                val prev  = lastSignalStrength[aid]
                if (level != prev) {
                    lastSignalStrength[aid] = level
                    emit("onSignalStrengthChanged", mapOf(
                        "attendeeId"     to aid,
                        "signalStrength" to level,
                    ))
                }
            }
        }
        override fun onVolumeChanged(v: Array<VolumeUpdate>) {
            v.forEach { update ->
                val aid   = update.attendeeInfo.attendeeId
                val level = update.volumeLevel.name             // NotSpeaking | Low | Medium | High | Highest | Muted
                val prev  = lastVolumeLevel[aid]
                if (level != prev) {
                    lastVolumeLevel[aid] = level
                    emit("onVolumeChanged", mapOf(
                        "attendeeId" to aid,
                        "volume"     to level,
                    ))
                }
            }
        }
    }

    // ─── VideoTileObserver ───────────────────────────────────────────────────

    override fun onVideoTileAdded(tileState: VideoTileState) {
        if (BuildConfig.DEBUG) Log.d(TAG,
            "onVideoTileAdded tileId=${tileState.tileId} local=${tileState.isLocalTile}")
        emit("onVideoTileAdded", mapOf(
            "tileId"      to tileState.tileId,
            "attendeeId"  to tileState.attendeeId,
            "isLocalTile" to tileState.isLocalTile,
        ))
    }

    override fun onVideoTileRemoved(tileState: VideoTileState) {
        if (BuildConfig.DEBUG) Log.d(TAG, "onVideoTileRemoved tileId=${tileState.tileId}")
        emit("onVideoTileRemoved", mapOf(
            "tileId"      to tileState.tileId,
            "attendeeId"  to tileState.attendeeId,
            "isLocalTile" to tileState.isLocalTile,
        ))
    }

    override fun onVideoTilePaused(tileState: VideoTileState) {
        emit("onVideoTilePaused", mapOf("tileId" to tileState.tileId, "isLocalTile" to tileState.isLocalTile))
    }
    override fun onVideoTileResumed(tileState: VideoTileState) {
        emit("onVideoTileResumed", mapOf("tileId" to tileState.tileId, "isLocalTile" to tileState.isLocalTile))
    }
    override fun onVideoTileSizeChanged(tileState: VideoTileState) {
        emit("onVideoTileSizeChanged", mapOf(
            "tileId" to tileState.tileId,
            "width"  to tileState.videoStreamContentWidth,
            "height" to tileState.videoStreamContentHeight,
        ))
    }

    // ─── ActiveSpeakerObserver ────────────────────────────────────────────────

    private val activeSpeakerObserver = object : ActiveSpeakerObserver {
        override val scoreCallbackIntervalMs: Int? = null
        override fun onActiveSpeakerDetected(attendeeInfo: Array<AttendeeInfo>) {
            // Always emit — empty string means nobody is speaking so Dart clears both flags.
            val speakerId = if (attendeeInfo.isNotEmpty()) attendeeInfo[0].attendeeId else ""
            emit("onActiveSpeaker", mapOf("attendeeId" to speakerId))
        }
        override fun onActiveSpeakerScoreChanged(scores: Map<AttendeeInfo, Double>) {}
    }
}

// ─── PlatformView: Video Tile Renderer ───────────────────────────────────────

/**
 * Creates a [DefaultVideoRenderView] for the given Chime tile ID and binds it
 * so the SDK can decode and render video frames into the Flutter widget tree.
 *
 * [DefaultVideoRenderView] is part of the Chime SDK's public API. Binding it
 * to a tile via [AwsChimePlugin.bindVideoView] is the only supported way to
 * display video inside a Flutter layout without a separate native Activity.
 */
class ChimeVideoViewFactory(private val plugin: AwsChimePlugin) :
        PlatformViewFactory(StandardMessageCodec.INSTANCE) {

    override fun create(context: Context, viewId: Int, args: Any?): PlatformView {
        val tileId = (args as? Map<*, *>)?.get("tileId") as? Int ?: -1
        return ChimeVideoView(context, tileId, plugin)
    }
}

class ChimeVideoView(
    context: Context,
    private val tileId: Int,
    private val plugin: AwsChimePlugin,
) : PlatformView {

    private val renderView = DefaultVideoRenderView(context)

    init {
        if (tileId >= 0) plugin.bindVideoView(renderView, tileId)
    }

    override fun getView(): View = renderView

    override fun dispose() {
        if (tileId >= 0) plugin.unbindVideoView(tileId)
    }
}
