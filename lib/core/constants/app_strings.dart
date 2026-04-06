/// All human-readable strings rendered in the UI.
/// Update here to change copy without touching widget files.
class AppStrings {
  AppStrings._();

  // Brand
  static const String appName = 'hipster';
  static const String appNameSuffix = ' inc.';
  static const String appFooter = 'hipster-inc.ai';
  static const String sdkBadge = 'Powered by Amazon Chime SDK';

  // Home screen
  static const String homeTitle = 'Real-Time\nMeeting';
  static const String roleAgent = 'Agent';
  static const String roleClient = 'Client';
  static const String agentSubtitle =
      'Create a meeting & share\nthe invite link';
  static const String clientSubtitle = 'Join a meeting using\nthe invite link';

  // Agent screen
  static const String agentPageTitle = 'Create Meeting';
  static const String agentHeadline = 'Start a new\nmeeting';
  static const String agentSubheadline =
      'Create a meeting and share the invite link with your client.';
  static const String createMeetingBtn = 'Create Meeting';
  static const String copyLinkBtn = 'Copy Invite Link';
  static const String joinCallBtn = 'Join Call';
  static const String inviteLinkLabel = 'Invite Link';
  static const String meetingIdLabel = 'Meeting ID';
  static const String linkCopiedSnack = 'Invite link copied!';

  // Client screen
  static const String clientPageTitle = 'Join Meeting';
  static const String clientHeadline = 'Join a\nmeeting';
  static const String clientSubheadline =
      'Paste the invite link shared by your agent.';
  static const String joinCallLabel = 'Invite Link';
  static const String joinHintText = 'Paste invite link or https://';
  static const String joinCallBtnLabel = 'Join Call';
  static const String pasteBtn = 'Paste';
  static const String emptyLinkError =
      'Paste the invite link shared by the agent.';

  // Call screen
  static const String callEndedSnack = 'Call ended.';
  static const String reconnectingSnack = 'Connection dropped — reconnecting…';
  static const String reconnectedSnack = 'Reconnected!';
  static const String waitingForVideo = 'Waiting for remote video…';
  static const String noEventsYet = 'No events yet';
  static const String eventLogTitle = 'Event Log';
  static const String diagnosticsTitle = 'Diagnostics';

  // Diagnostics labels
  static const String diagStatus = 'Status';
  static const String diagMuted = 'Muted';
  static const String diagSpeaker = 'Speaker';
  static const String diagCamera = 'Camera';
  static const String diagRemoteTile = 'Remote tile';
  static const String diagReconnects = 'Reconnects';
  static const String diagMeetingId = 'Meeting ID';
  static const String diagAgentId = 'Agent ID';
  static const String diagClientId = 'Client ID';
  static const String diagCopied = 'Diagnostics copied!';
  static const String diagNetworkQuality = 'Network Quality';
  static const String diagRemoteVolume = 'Remote Volume';

  // Control button labels
  static const String btnMute = 'Mute';
  static const String btnUnmute = 'Unmute';
  static const String btnSpeaker = 'Speaker';
  static const String btnEarpiece = 'Earpiece';
  static const String btnLeave = 'Leave';
  static const String btnCamOn = 'Cam On';
  static const String btnCamOff = 'Cam Off';
  static const String btnFlip = 'Flip';
  static const String btnRetry = 'Retry';

  // Misc
  static const String yes = 'Yes';
  static const String no = 'No';
  static const String on = 'On';
  static const String off = 'Off';
  static const String earpiece = 'Off (Earpiece)';
  static const String none = 'none';
}
