import 'dart:developer' as dev;

import 'package:avcall/core/constants/app_strings.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../core/services/call_history_service.dart';
import '../../../core/theme/app_theme.dart';
import '../models/call_record.dart';
import '../models/meeting_models.dart';
import '../services/api_service.dart';
import '../widgets/error_banner.dart';
import '../widgets/info_card.dart';
import '../widgets/invite_link_card.dart';
import '../widgets/recent_call_card.dart';
import '../widgets/role_badge.dart';
import 'call_screen.dart';

class AgentScreen extends StatefulWidget {
  const AgentScreen({super.key});

  @override
  State<AgentScreen> createState() => _AgentScreenState();
}

class _AgentScreenState extends State<AgentScreen> {
  bool _loading = false;
  String? _error;
  String? _deepLink;
  MeetingInfo? _meetingInfo;
  AttendeeInfo? _attendeeInfo;

  List<CallRecord> _history = [];
  final _historyService = CallHistoryService();

  @override
  void initState() {
    super.initState();
    _loadHistory();
  }

  Future<void> _loadHistory() async {
    final records = await _historyService.load();
    if (mounted) setState(() => _history = records);
  }

  // ── Actions ────────────────────────────────────────────────────────────────

  Future<void> _createMeeting() async {
    dev.log('[AgentScreen] _createMeeting tapped', name: 'AgentScreen');
    setState(() {
      _loading = true;
      _error = null;
      _deepLink = null;
    });

    try {
      final result = await ApiService.createMeeting();
      final deepLink = DeepLinkPayload(
        meeting: result.meeting,
      ).toDeepLink(); // https:// share link

      dev.log(
        '[AgentScreen] meeting=${result.meeting.meetingId}',
        name: 'AgentScreen',
      );

      setState(() {
        _meetingInfo = result.meeting;
        _attendeeInfo = result.attendee;
        _deepLink = deepLink;
      });
    } catch (e, st) {
      dev.log(
        '[AgentScreen] ERROR: $e',
        name: 'AgentScreen',
        error: e,
        stackTrace: st,
      );
      setState(() => _error = _friendlyError(e));
    } finally {
      setState(() => _loading = false);
    }
  }

  void _copyLink() {
    final shareLink = DeepLinkPayload(meeting: _meetingInfo!).toDeepLink();
    dev.log('[AgentScreen] shareLink=$shareLink', name: 'AgentScreen');
    Clipboard.setData(ClipboardData(text: shareLink));
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text(AppStrings.linkCopiedSnack)));
  }

  Future<void> _joinAsAgent() async {
    if (_meetingInfo == null || _attendeeInfo == null) return;
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => CallScreen(
          meeting: _meetingInfo!,
          attendee: _attendeeInfo!,
          role: AppStrings.roleAgent,
        ),
      ),
    );
    _loadHistory();
  }

  Future<void> _rejoinFromHistory(CallRecord record) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => CallScreen(
          meeting: record.meeting,
          attendee: record.attendee,
          role: AppStrings.roleAgent,
        ),
      ),
    );
    _loadHistory();
  }

  void _copyHistoryLink(CallRecord record) {
    final link = DeepLinkPayload(meeting: record.meeting).toDeepLink();
    Clipboard.setData(ClipboardData(text: link));
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text(AppStrings.linkCopiedSnack)));
  }

  String _friendlyError(Object e) {
    // DioException.message is already a clean string mapped by _ErrorInterceptor.
    if (e is DioException && (e.message?.isNotEmpty ?? false)) {
      return e.message!;
    }
    // Fallback for non-Dio errors.
    final msg = e.toString().toLowerCase();
    if (msg.contains('socketexception') ||
        msg.contains('network') ||
        msg.contains('connection')) {
      return 'No internet connection. Please check your network and try again.';
    }
    if (msg.contains('timeout')) return 'Request timed out. Please try again.';
    if (msg.contains('500') || msg.contains('server')) {
      return 'Something went wrong on our end. Please try again in a moment.';
    }
    if (msg.contains('401') ||
        msg.contains('403') ||
        msg.contains('unauthorized')) {
      return 'Access denied. Please check your credentials and try again.';
    }
    return 'Failed to create the meeting. Please try again.';
  }

  // ── Build ──────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: HipsterColors.bgMint,
      appBar: AppBar(
        title: const Text(AppStrings.agentPageTitle),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_rounded, size: 18),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 8),
              const Center(
                child: RoleBadge(
                  icon: Icons.support_agent_rounded,
                  label: AppStrings.roleAgent,
                ),
              ),
              const SizedBox(height: 28),
              _buildHeadline(),

              if (_deepLink == null) ...[
                const SizedBox(height: 36),
                _buildCreateButton(),
              ],
              if (_error != null) ...[
                const SizedBox(height: 16),
                ErrorBanner(message: _error!, margin: EdgeInsets.zero),
              ],
              if (_deepLink != null && _meetingInfo != null) ...[
                const SizedBox(height: 32),
                _buildMeetingResult(),
              ],
              if (_history.isNotEmpty) ...[
                const SizedBox(height: 48),
                _buildRecentCalls(),
              ],
            ],
          ),
        ),
      ),
    );
  }

  // ── Sub-sections ──────────────────────────────────────────────────────────

  Widget _buildHeadline() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          AppStrings.agentHeadline,
          style: GoogleFonts.poppins(
            fontSize: 28,
            fontWeight: FontWeight.w700,
            color: HipsterColors.textPrimary,
            height: 1.2,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          AppStrings.agentSubheadline,
          style: GoogleFonts.poppins(
            fontSize: 13,
            color: HipsterColors.textSecondary,
          ),
        ),
      ],
    );
  }

  Widget _buildCreateButton() {
    return SizedBox(
      height: 52,
      child: ElevatedButton(
        onPressed: _loading ? null : _createMeeting,
        child: _loading
            ? const SizedBox(
                height: 20,
                width: 20,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: HipsterColors.textOnDark,
                ),
              )
            : const Text(AppStrings.createMeetingBtn),
      ),
    );
  }

  Widget _buildRecentCalls() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Icon(
              Icons.history_rounded,
              size: 16,
              color: HipsterColors.teal,
            ),
            const SizedBox(width: 6),
            Text(
              'Recent Calls',
              style: GoogleFonts.poppins(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: HipsterColors.textPrimary,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          'Tap Rejoin to re-enter an active session, or copy the invite link.',
          style: GoogleFonts.poppins(
            fontSize: 11,
            color: HipsterColors.textSecondary,
          ),
        ),
        const SizedBox(height: 12),
        ..._history.map(
          (r) => Padding(
            padding: const EdgeInsets.only(bottom: 16),
            child: RecentCallCard(
              record: r,
              onCopy: () => _copyHistoryLink(r),
              onRejoin: () => _rejoinFromHistory(r),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildMeetingResult() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        InfoCard(
          label: AppStrings.meetingIdLabel,
          value: _meetingInfo!.meetingId,
          icon: Icons.tag_rounded,
        ),
        const SizedBox(height: 12),
        InviteLinkCard(deepLink: _deepLink!),
        const SizedBox(height: 20),
        SizedBox(
          height: 48,
          child: OutlinedButton.icon(
            onPressed: _copyLink,
            icon: const Icon(Icons.copy_rounded, size: 16),
            label: const Text(AppStrings.copyLinkBtn),
          ),
        ),
        const SizedBox(height: 16),
        SizedBox(
          height: 52,
          child: ElevatedButton.icon(
            onPressed: _joinAsAgent,
            icon: const Icon(Icons.call_rounded, size: 18),
            label: const Text(AppStrings.joinCallBtn),
            style: ElevatedButton.styleFrom(
              backgroundColor: HipsterColors.deepTeal,
            ),
          ),
        ),
      ],
    );
  }
}
