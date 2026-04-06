import 'dart:async';

import 'package:avcall/core/constants/app_strings.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../core/theme/app_theme.dart';
import '../bloc/call_bloc.dart';
import '../bloc/call_state.dart';
import 'diagnostics_row.dart';

/// Bottom-sheet panel that displays live call diagnostics.
///
/// Uses [context.watch] so every row updates in real time while the sheet is
/// open — network quality and remote volume are live, not stale snapshots.
///
/// The caller must wrap this widget with [BlocProvider.value] so the sheet's
/// context can reach the same [CallBloc] instance that is running the call:
///
/// ```dart
/// final bloc = context.read<CallBloc>();
/// showModalBottomSheet(
///   builder: (sheetCtx) => BlocProvider.value(
///     value: bloc,
///     child: DiagnosticsSheet(meetingId: ..., role: ..., localAttendeeId: ...),
///   ),
/// );
/// ```
class DiagnosticsSheet extends StatefulWidget {
  final String meetingId;
  final String role;
  final String localAttendeeId;

  const DiagnosticsSheet({
    super.key,
    required this.meetingId,
    required this.role,
    required this.localAttendeeId,
  });

  @override
  State<DiagnosticsSheet> createState() => _DiagnosticsSheetState();
}

class _DiagnosticsSheetState extends State<DiagnosticsSheet> {
  bool _copied = false;
  Timer? _resetTimer;

  String get _myIdLabel => widget.role == AppStrings.roleAgent
      ? AppStrings.diagAgentId
      : AppStrings.diagClientId;

  /// Snapshot of all diagnostic values for clipboard copy.
  /// Takes the current state as a parameter so the copy always reflects
  /// what was on screen at the moment the user tapped Copy.
  String _allDiagText(CallState s) =>
      'Status: ${s.status.label}\n'
      'Muted: ${s.muted ? AppStrings.yes : AppStrings.no}\n'
      'Speaker: ${s.speakerOn ? AppStrings.on : AppStrings.earpiece}\n'
      'Camera: ${s.cameraOn ? AppStrings.on : AppStrings.off}\n'
      'Network Quality: ${s.networkQuality}\n'
      'Remote Volume: ${s.remoteVolumeLevel}\n'
      'Remote tile: ${s.remoteTileId ?? AppStrings.none}\n'
      'Reconnects: ${s.reconnectCount}\n'
      '$_myIdLabel: ${widget.localAttendeeId}\n'
      'Meeting ID: ${widget.meetingId}';

  void _onCopyTap() {
    if (_copied) return;
    // Read current state at copy time (not a stale snapshot).
    final s = context.read<CallBloc>().state;
    Clipboard.setData(ClipboardData(text: _allDiagText(s)));
    setState(() => _copied = true);
    _resetTimer = Timer(const Duration(seconds: 2), () {
      if (mounted) setState(() => _copied = false);
    });
  }

  @override
  void dispose() {
    _resetTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // context.watch — sheet rebuilds live whenever CallBloc emits a new state.
    // This ensures Network Quality and Remote Volume update in real time while
    // the sheet is open, without needing to close and reopen it.
    final s = context.watch<CallBloc>().state;

    return Container(
      decoration: const BoxDecoration(
        color: Color(0xFF111111),
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Drag handle
          Center(
            child: Container(
              width: 36,
              height: 4,
              margin: const EdgeInsets.only(bottom: 16),
              decoration: BoxDecoration(
                color: Colors.white24,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          // Header row: title + copy button
          Row(
            children: [
              const Icon(
                Icons.monitor_heart_rounded,
                size: 16,
                color: HipsterColors.teal,
              ),
              const SizedBox(width: 8),
              Text(
                AppStrings.diagnosticsTitle,
                style: GoogleFonts.poppins(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                ),
              ),
              const Spacer(),
              // In-place copy button: icon + label flip to ✓ Copied for 2 s
              AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: _copied
                      ? HipsterColors.teal.withValues(alpha: 0.30)
                      : HipsterColors.teal.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: HipsterColors.teal.withValues(
                      alpha: _copied ? 0.8 : 0.35,
                    ),
                  ),
                ),
                child: GestureDetector(
                  onTap: _onCopyTap,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      AnimatedSwitcher(
                        duration: const Duration(milliseconds: 200),
                        child: Icon(
                          _copied ? Icons.check_rounded : Icons.copy_rounded,
                          key: ValueKey(_copied),
                          size: 12,
                          color: HipsterColors.teal,
                        ),
                      ),
                      const SizedBox(width: 5),
                      AnimatedSwitcher(
                        duration: const Duration(milliseconds: 200),
                        child: Text(
                          _copied ? 'Copied' : 'Copy',
                          key: ValueKey(_copied),
                          style: GoogleFonts.poppins(
                            fontSize: 10,
                            fontWeight: FontWeight.w600,
                            color: HipsterColors.teal,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          // Diagnostic rows
          DiagnosticsRow(AppStrings.diagStatus, s.status.label),
          DiagnosticsRow(
            AppStrings.diagMuted,
            s.muted ? AppStrings.yes : AppStrings.no,
          ),
          DiagnosticsRow(
            AppStrings.diagSpeaker,
            s.speakerOn ? AppStrings.on : AppStrings.earpiece,
          ),
          DiagnosticsRow(
            AppStrings.diagCamera,
            s.cameraOn ? AppStrings.on : AppStrings.off,
          ),
          DiagnosticsRow(AppStrings.diagNetworkQuality, s.networkQuality),
          DiagnosticsRow(AppStrings.diagRemoteVolume, s.remoteVolumeLevel),
          DiagnosticsRow(
            AppStrings.diagRemoteTile,
            s.remoteTileId?.toString() ?? AppStrings.none,
          ),
          DiagnosticsRow(AppStrings.diagReconnects, s.reconnectCount.toString()),
          // Only the local user's own ID is reliably available.
          DiagnosticsRow(_myIdLabel, widget.localAttendeeId, mono: true),
          DiagnosticsRow(AppStrings.diagMeetingId, widget.meetingId, mono: true),
        ],
      ),
    );
  }
}
