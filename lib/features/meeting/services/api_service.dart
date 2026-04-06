import 'dart:developer' as dev;

import 'package:dio/dio.dart';

import '../../../core/network/dio_client.dart';
import '../models/meeting_models.dart';

/// Handles all Chime meeting API calls.
///
/// Uses [DioClient.instance] which already has auth headers, logging,
/// and error mapping wired up via interceptors.
class ApiService {
  ApiService._();

  static final Dio _dio = DioClient.instance;

  // ── Agent: create a brand-new meeting ────────────────────────────────────

  static Future<({MeetingInfo meeting, AttendeeInfo attendee})>
      createMeeting() async {
    dev.log('[API] createMeeting → POST /meetings?type=agent',
        name: 'ApiService');

    final response = await _dio.post<Map<String, dynamic>>(
      '/meetings',
      queryParameters: {'type': 'agent'},
    );

    final data = _unwrap(response.data!);
    return (
      meeting:  MeetingInfo.fromJson(data['meeting']  as Map<String, dynamic>),
      attendee: AttendeeInfo.fromJson(data['attendee'] as Map<String, dynamic>),
    );
  }

  // ── Client: get an attendee token for an existing meeting ────────────────

  static Future<AttendeeInfo> getClientToken(String meetingId) async {
    dev.log('[API] getClientToken → POST /meetings?type=client&meeting_id=$meetingId',
        name: 'ApiService');

    final response = await _dio.post<Map<String, dynamic>>(
      '/meetings',
      queryParameters: {'type': 'client', 'meeting_id': meetingId},
    );

    final data = _unwrap(response.data!);
    return AttendeeInfo.fromJson(data['attendee'] as Map<String, dynamic>);
  }

  // ── Agent: rejoin an existing meeting (fresh attendee token) ─────────────

  static Future<AttendeeInfo> getAgentToken(String meetingId) async {
    dev.log('[API] getAgentToken → POST /meetings?type=agent&meeting_id=$meetingId',
        name: 'ApiService');

    final response = await _dio.post<Map<String, dynamic>>(
      '/meetings',
      queryParameters: {'type': 'agent', 'meeting_id': meetingId},
    );

    final data = _unwrap(response.data!);
    return AttendeeInfo.fromJson(data['attendee'] as Map<String, dynamic>);
  }

  // ── Internal ─────────────────────────────────────────────────────────────

  /// Validates the `status: "success"` envelope and returns the inner `data`.
  static Map<String, dynamic> _unwrap(Map<String, dynamic> body) {
    if (body['status'] != 'success') {
      throw Exception(body['message'] ?? 'API returned non-success status');
    }
    return body['data'] as Map<String, dynamic>;
  }
}
