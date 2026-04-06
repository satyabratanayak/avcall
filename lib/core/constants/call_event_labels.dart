/// Maps raw Chime/internal event type strings to user-friendly display labels
/// shown in the Event Log panel.
class CallEventLabels {
  CallEventLabels._();

  static const Map<String, String> _map = {
    // Internal app events
    'permission.request': 'Requesting microphone permission…',
    'permission.result': 'Permission result received',
    'permission.denied': 'Microphone permission denied',
    'permission.camera': 'Camera permission checked',
    'meeting.joining': 'Connecting to meeting…',
    'meeting.joinDispatched': 'Join request sent',
    'meeting.timeout': 'Connection timed out',
    'meeting.joinError': 'Failed to connect',
    'meeting.leaving': 'Leaving meeting…',
    'meeting.left': 'Left the meeting',
    'meeting.leaveError': 'Error while leaving',
    'meeting.autoRetry': 'Attempting to reconnect…',
    'meeting.retryTimeout': 'Reconnection timed out',
    'meeting.retryFailed': 'Reconnection failed',
    'audio.unmuted': 'Microphone on',
    'audio.unmuted.agent': 'Microphone on by Agent',
    'audio.unmuted.client': 'Microphone on by Client',
    'audio.muted': 'Microphone muted',
    'audio.muted.agent': 'Microphone muted by Agent',
    'audio.muted.client': 'Microphone muted by Client',
    'audio.muteError': 'Could not toggle microphone',
    'audio.speakerOn': 'Speaker turned on',
    'audio.speakerOff': 'Switched to earpiece',
    'audio.speakerError': 'Could not switch audio output',
    'video.localStarted': 'Camera turned on',
    'video.localStopped': 'Camera turned off',
    'video.startError': 'Could not start camera',
    'video.stopError': 'Could not stop camera',
    'video.cameraSwitched': 'Camera flipped to front',
    'video.switchError': 'Could not flip camera',
    // Chime SDK events
    'onAudioSessionStarted': 'Call connected',
    'onAudioSessionDropped': 'Connection dropped — reconnecting…',
    'onAudioSessionStopped': 'Audio session ended',
    'onAudioSessionCancelledReconnect': 'Auto-reconnect cancelled',
    'onConnectionRecover': 'Connection restored',
    'onVideoTileAdded': 'Video stream started',
    'onVideoTileRemoved': 'Video stream ended',
    'onVideoTilePaused': 'Video paused',
    'onVideoTileResumed': 'Video resumed',
    'onVideoTileSizeChanged': 'Video quality adjusted',
    'onVideoSessionStartConnecting': 'Video connecting…',
    'onVideoSessionStarted': 'Video started',
    'onVideoSessionStopped': 'Video stopped',
    'onActiveSpeaker': 'Active speaker changed',
    'onAttendeesJoined': 'Participant joined the call',
    'onAttendeesLeft': 'Participant left the call',
    'onAttendeesDropped': 'Participant got disconnected',
    'onMuted': 'Participant muted',
    'onUnmuted': 'Participant unmuted',
    'onSignalStrengthChanged': 'Network signal quality changed',
    'onVolumeChanged': 'Volume level changed',
    'onConnectionBecamePoor': 'Connection quality is poor',
    'error': 'An error occurred',
  };

  /// Returns the friendly label for [type], or [type] itself if not mapped.
  static String of(String type) => _map[type] ?? type;
}
