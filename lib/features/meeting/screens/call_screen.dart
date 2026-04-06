import 'dart:async';

import 'package:avcall/core/constants/app_strings.dart';
import 'package:avcall/core/constants/app_values.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:permission_handler/permission_handler.dart';

import '../../../core/services/call_history_service.dart';
import '../../../core/theme/app_theme.dart';
import '../bloc/call_bloc.dart';
import '../bloc/call_event.dart';
import '../bloc/call_state.dart';
import '../models/call_record.dart';
import '../models/meeting_models.dart';
import '../services/chime_service.dart';
import '../widgets/call_controls.dart';
import '../widgets/diagnostics_sheet.dart';
import '../widgets/event_log_panel.dart';
import '../widgets/local_pip.dart';
import '../widgets/speaker_waveform.dart';
import '../widgets/status_chip.dart';
import '../widgets/top_banner_zone.dart';
import '../widgets/video_area.dart';

class CallScreen extends StatelessWidget {
  final MeetingInfo meeting;
  final AttendeeInfo attendee;
  final String role;

  const CallScreen({
    super.key,
    required this.meeting,
    required this.attendee,
    required this.role,
  });

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => CallBloc(chimeService: ChimeService())
        ..add(
          CallJoinRequested(meeting: meeting, attendee: attendee, role: role),
        ),
      child: _CallView(
        role: role,
        meetingId: meeting.meetingId,
        meeting: meeting,
        attendee: attendee,
      ),
    );
  }
}

// ─── PiP anchor corners ───────────────────────────────────────────────────────

enum _PipAnchor { topLeft, topRight, bottomLeft, bottomRight }

class _CallView extends StatefulWidget {
  final String role;
  final String meetingId;
  final MeetingInfo meeting;
  final AttendeeInfo attendee;

  const _CallView({
    required this.role,
    required this.meetingId,
    required this.meeting,
    required this.attendee,
  });

  @override
  State<_CallView> createState() => _CallViewState();
}

class _CallViewState extends State<_CallView> {
  Timer? _timer;
  Duration _elapsed = Duration.zero;

  // ── Transient top toast (replaces SnackBar) ───────────────────────────────
  String? _toastMsg;
  Color _toastColor = Colors.black87;
  Timer? _toastTimer;

  // ── Persistent camera-permission warning ────────────────────────────────
  // Survives until the user taps X or successfully starts camera.
  String? _cameraWarning;

  void _dismissCameraWarning() => setState(() => _cameraWarning = null);

  void _showToast(String msg, {Color? color}) {
    _toastTimer?.cancel();
    final wasShowing = _toastMsg != null;

    // If a toast is already visible, clear it first so there is never an
    // overlap, then wait a brief gap before showing the new one.
    if (wasShowing) setState(() => _toastMsg = null);

    _toastTimer = Timer(
      wasShowing ? const Duration(milliseconds: 150) : Duration.zero,
      () {
        if (!mounted) return;
        setState(() {
          _toastMsg = msg;
          _toastColor = color ?? HipsterColors.teal;
        });
        _toastTimer = Timer(const Duration(milliseconds: 2500), () {
          if (mounted) setState(() => _toastMsg = null);
        });
      },
    );
  }

  // ── PiP snap-to-corner ────────────────────────────────────────────────────
  _PipAnchor _pipAnchor = _PipAnchor.topRight;
  bool _pipDragging = false;
  double _pipTempLeft = 0;
  double _pipTempTop = 0;

  static const double _pipMargin = 14.0;

  String get _remoteRole => widget.role == AppStrings.roleAgent
      ? AppStrings.roleClient
      : AppStrings.roleAgent;

  @override
  void dispose() {
    _timer?.cancel();
    _toastTimer?.cancel();
    super.dispose();
  }

  // ── Corner base position (left, top) ─────────────────────────────────────

  /// Bottom clearance = event-log handle (52) + controls row (88) + breathing
  /// room (20) + device safe-area bottom padding (dynamic, e.g. 34 on iPhone X).
  double _botClear(double bottomPad) => 52.0 + 88.0 + 20.0 + bottomPad;

  Offset _cornerBase(
    _PipAnchor anchor,
    double bodyW,
    double bodyH,
    double bottomPad,
  ) {
    const m = _pipMargin;
    const pw = AppValues.pipWidth;
    const ph = AppValues.pipHeight;
    final r = bodyW - pw - m;
    final b = bodyH - ph - _botClear(bottomPad);
    switch (anchor) {
      case _PipAnchor.topLeft:
        return Offset(m, m);
      case _PipAnchor.topRight:
        return Offset(r, m);
      case _PipAnchor.bottomLeft:
        return Offset(m, b);
      case _PipAnchor.bottomRight:
        return Offset(r, b);
    }
  }

  _PipAnchor _nearestCorner(
    Offset pos,
    double bodyW,
    double bodyH,
    double bottomPad,
  ) {
    _PipAnchor nearest = _pipAnchor;
    double minDist = double.infinity;
    for (final anchor in _PipAnchor.values) {
      final d = (_cornerBase(anchor, bodyW, bodyH, bottomPad) - pos).distance;
      if (d < minDist) {
        minDist = d;
        nearest = anchor;
      }
    }
    return nearest;
  }

  // ── Call status listener ──────────────────────────────────────────────────

  void _onStatusChange(BuildContext ctx, CallState state) {
    // Persist camera-permission warning in widget state so it never auto-dismisses.
    if (state.cameraWarning != null) {
      setState(() => _cameraWarning = state.cameraWarning);
    }

    if (state.status == CallStatus.connected && _timer == null) {
      _timer = Timer.periodic(
        const Duration(seconds: 1),
        (_) => setState(() => _elapsed += const Duration(seconds: 1)),
      );
    }
    if (state.status == CallStatus.disconnected ||
        state.status == CallStatus.failed) {
      _timer?.cancel();
      _timer = null;
      // Capture before reset — save check below needs the real value.
      final callDuration = _elapsed;
      setState(() => _elapsed = Duration.zero);

      if (state.status == CallStatus.disconnected) {
        _showToast(AppStrings.callEndedSnack, color: HipsterColors.stateFailed);
        // Persist call record so Agent can review / rejoin from the history list.
        // Only save if the call was actually connected (duration > 0) and the
        // current user is the Agent (Clients don't own the meeting credentials).
        if (callDuration > Duration.zero &&
            widget.role == AppStrings.roleAgent) {
          CallHistoryService().save(
            CallRecord(
              meeting: widget.meeting,
              attendee: widget.attendee,
              startTime: DateTime.now().subtract(callDuration),
              duration: callDuration,
              role: widget.role,
            ),
          );
        }
      }
    }
    if (state.status == CallStatus.disconnected) {
      Future.delayed(AppValues.disconnectedPopDelay, () {
        if (ctx.mounted) Navigator.of(ctx).pop();
      });
    }
    if (state.status == CallStatus.connected &&
        ctx.read<CallBloc>().state.reconnectCount > 0) {
      _showToast(
        AppStrings.reconnectedSnack,
        color: HipsterColors.stateConnected,
      );
    }
  }

  void _copyShareLink() {
    final link = DeepLinkPayload(meeting: widget.meeting).toDeepLink();
    Clipboard.setData(ClipboardData(text: link));
    _showToast(AppStrings.linkCopiedSnack);
  }

  void _showDiagnostics(BuildContext ctx) {
    final bloc = ctx.read<CallBloc>();
    showModalBottomSheet<void>(
      context: ctx,
      backgroundColor: Colors.transparent,
      // Pass the existing bloc into the sheet context so _DiagnosticsSheet
      // can watch live state updates while the sheet is open.
      builder: (sheetCtx) => BlocProvider.value(
        value: bloc,
        child: DiagnosticsSheet(
          meetingId: widget.meetingId,
          role: widget.role,
          localAttendeeId: widget.attendee.attendeeId,
        ),
      ),
    );
  }

  String _fmt(Duration d) =>
      '${d.inMinutes.toString().padLeft(2, '0')}:'
      '${(d.inSeconds % 60).toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    final bottomPad = mq.padding.bottom;
    final bodyW = mq.size.width;
    final bodyH = mq.size.height - mq.padding.top - kToolbarHeight;

    return BlocListener<CallBloc, CallState>(
      listenWhen: (p, c) =>
          p.status != c.status || p.cameraWarning != c.cameraWarning,
      listener: _onStatusChange,
      child: Scaffold(
        backgroundColor: Colors.black,
        // ── AppBar ─────────────────────────────────────────────────────────
        appBar: AppBar(
          backgroundColor: Colors.black,
          elevation: 0,
          automaticallyImplyLeading: false,
          centerTitle: false,
          titleSpacing: 0,
          title: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                Text(
                  widget.role,
                  style: GoogleFonts.poppins(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: Colors.white,
                  ),
                ),
                if (_elapsed > Duration.zero) ...[
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: HipsterColors.stateConnected.withValues(
                        alpha: 0.8,
                      ),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      _fmt(_elapsed),
                      style: GoogleFonts.poppins(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: Colors.white,
                        letterSpacing: 1.2,
                      ),
                    ),
                  ),
                ],
                const Spacer(),
                Builder(
                  builder: (ctx) => IconButton(
                    icon: const Icon(
                      Icons.monitor_heart_rounded,
                      size: 18,
                      color: Colors.white70,
                    ),
                    tooltip: AppStrings.diagnosticsTitle,
                    onPressed: () => _showDiagnostics(ctx),
                    visualDensity: VisualDensity.compact,
                  ),
                ),
                IconButton(
                  icon: const Icon(
                    Icons.content_copy_rounded,
                    size: 18,
                    color: Colors.white70,
                  ),
                  tooltip: AppStrings.copyLinkBtn,
                  onPressed: _copyShareLink,
                  visualDensity: VisualDensity.compact,
                ),
                BlocBuilder<CallBloc, CallState>(
                  buildWhen: (p, c) => p.status != c.status,
                  builder: (_, s) => StatusChip(status: s.status),
                ),
                const SizedBox(width: 4),
              ],
            ),
          ),
        ),

        // ── Body Stack ──────────────────────────────────────────────────────
        body: Stack(
          fit: StackFit.expand,
          children: [
            // ── Remote video ────────────────────────────────────────────────
            BlocBuilder<CallBloc, CallState>(
              buildWhen: (p, c) =>
                  p.remoteTileId != c.remoteTileId ||
                  p.remoteStatus != c.remoteStatus,
              builder: (_, s) => VideoArea(
                remoteTileId: s.remoteTileId,
                remoteRole: _remoteRole,
                remoteHasJoined: s.remoteStatus != RemoteParticipantStatus.none,
              ),
            ),

            // ── Single top-banner slot — strict priority, zero overlap ──────
            // Toast > local session status (reconnecting/failed) > remote status.
            // Lives in one Positioned so at most ONE banner is ever visible.
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: TopBannerZone(
                toastMsg: _toastMsg,
                toastColor: _toastColor,
                cameraWarning: _cameraWarning,
                onDismissCameraWarning: _dismissCameraWarning,
                remoteRole: _remoteRole,
              ),
            ),

            // ── Remote speaking waveform — above controls ───────────────────
            Positioned(
              bottom: 52 + bottomPad + 94,
              left: 0,
              right: 0,
              child: BlocBuilder<CallBloc, CallState>(
                buildWhen: (p, c) =>
                    p.isRemoteSpeaking != c.isRemoteSpeaking ||
                    p.isRemoteMuted != c.isRemoteMuted,
                builder: (_, s) => s.isRemoteSpeaking && !s.isRemoteMuted
                    ? const Center(child: SpeakerWaveform(large: true))
                    : const SizedBox.shrink(),
              ),
            ),

            // ── Remote mute indicator ───────────────────────────────────────
            Positioned(
              bottom: 52 + bottomPad + 104,
              left: 16,
              child: BlocBuilder<CallBloc, CallState>(
                buildWhen: (p, c) => p.isRemoteMuted != c.isRemoteMuted,
                builder: (_, s) {
                  if (!s.isRemoteMuted) return const SizedBox.shrink();
                  return Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.65),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.mic_off_rounded,
                          size: 14,
                          color: Colors.white70,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          '$_remoteRole muted',
                          style: GoogleFonts.poppins(
                            fontSize: 11,
                            color: Colors.white70,
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),

            // ── Draggable local PiP — snaps to 4 corners ───────────────────
            BlocBuilder<CallBloc, CallState>(
              buildWhen: (p, c) =>
                  p.localTileId != c.localTileId ||
                  p.cameraOn != c.cameraOn ||
                  p.isLocalSpeaking != c.isLocalSpeaking,
              builder: (_, s) {
                final base = _cornerBase(_pipAnchor, bodyW, bodyH, bottomPad);
                final left = _pipDragging ? _pipTempLeft : base.dx;
                final top = _pipDragging ? _pipTempTop : base.dy;

                return AnimatedPositioned(
                  duration: _pipDragging
                      ? Duration.zero
                      : const Duration(milliseconds: 260),
                  curve: Curves.easeOutCubic,
                  left: left,
                  top: top,
                  child: GestureDetector(
                    onPanStart: (_) {
                      final b = _cornerBase(
                        _pipAnchor,
                        bodyW,
                        bodyH,
                        bottomPad,
                      );
                      setState(() {
                        _pipDragging = true;
                        _pipTempLeft = b.dx;
                        _pipTempTop = b.dy;
                      });
                    },
                    onPanUpdate: (d) {
                      setState(() {
                        _pipTempLeft = (_pipTempLeft + d.delta.dx).clamp(
                          0.0,
                          bodyW - AppValues.pipWidth,
                        );
                        _pipTempTop = (_pipTempTop + d.delta.dy).clamp(
                          0.0,
                          bodyH - AppValues.pipHeight - _botClear(bottomPad),
                        );
                      });
                    },
                    onPanEnd: (_) {
                      final nearest = _nearestCorner(
                        Offset(_pipTempLeft, _pipTempTop),
                        bodyW,
                        bodyH,
                        bottomPad,
                      );
                      setState(() {
                        _pipAnchor = nearest;
                        _pipDragging = false;
                      });
                    },
                    child: LocalPip(
                      localTileId: s.localTileId,
                      cameraOn: s.cameraOn,
                      localRole: widget.role,
                      isLocalSpeaking: s.isLocalSpeaking,
                    ),
                  ),
                );
              },
            ),

            // ── Controls gradient (above glass log) ─────────────────────────
            Positioned(
              bottom: 52 + bottomPad,
              left: 0,
              right: 0,
              child: Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.bottomCenter,
                    end: Alignment.topCenter,
                    colors: [
                      Colors.black.withValues(alpha: 0.85),
                      Colors.transparent,
                    ],
                  ),
                ),
                child: BlocBuilder<CallBloc, CallState>(
                  buildWhen: (p, c) =>
                      p.status != c.status ||
                      p.muted != c.muted ||
                      p.speakerOn != c.speakerOn ||
                      p.cameraOn != c.cameraOn,
                  builder: (ctx, s) => CallControls(
                    status: s.status,
                    muted: s.muted,
                    speakerOn: s.speakerOn,
                    cameraOn: s.cameraOn,
                    onToggleMute: () => ctx.read<CallBloc>().add(
                      const CallToggleMuteRequested(),
                    ),
                    onToggleSpeaker: () => ctx.read<CallBloc>().add(
                      const CallToggleSpeakerRequested(),
                    ),
                    onToggleCamera: () {
                      if (s.cameraOn) {
                        ctx.read<CallBloc>().add(
                          const CallStopVideoRequested(),
                        );
                      } else {
                        // Capture bloc reference synchronously before the async
                        // permission check to satisfy use_build_context_synchronously.
                        final bloc = ctx.read<CallBloc>();
                        // Check permission before dispatching — if denied, show
                        // the persistent warning banner instead of silently failing.
                        Permission.camera.status.then((status) {
                          if (!mounted) return;
                          if (!status.isGranted) {
                            setState(
                              () => _cameraWarning = status.isPermanentlyDenied
                                  ? 'Camera permanently denied — open Settings to enable.'
                                  : 'Camera access denied — allow it in Settings to use video.',
                            );
                          } else {
                            // Permission is granted — clear any stale warning and start.
                            setState(() => _cameraWarning = null);
                            bloc.add(const CallStartVideoRequested());
                          }
                        });
                      }
                    },
                    onSwitchCamera: () => ctx.read<CallBloc>().add(
                      const CallSwitchCameraRequested(),
                    ),
                    onLeave: () =>
                        ctx.read<CallBloc>().add(const CallLeaveRequested()),
                  ),
                ),
              ),
            ),

            // ── Glass event log — sticky at very bottom ─────────────────────
            Positioned(
              bottom: 0,
              left: 0,
              right: 0,
              child: BlocBuilder<CallBloc, CallState>(
                buildWhen: (p, c) => p.log != c.log,
                builder: (_, s) => GlassEventLog(entries: s.log),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// Widget classes extracted to separate files under lib/features/meeting/widgets/:
//   StatusChip         → widgets/status_chip.dart
//   LocalPip           → widgets/local_pip.dart
//   LocalStatusBanner  → widgets/local_status_banner.dart
//   RemoteStatusBanner → widgets/remote_status_banner.dart
//   TopBannerZone      → widgets/top_banner_zone.dart
//   DiagnosticsSheet   → widgets/diagnostics_sheet.dart
