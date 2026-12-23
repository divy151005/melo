import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:web_socket_channel/web_socket_channel.dart';

/// Server endpoint configuration. Override at build/run time with:
/// `--dart-define=MELO_SERVER_URL=http://192.168.1.10:8000`
class MeloServerConfig {
  MeloServerConfig._();

  static const String _envUrl = String.fromEnvironment('MELO_SERVER_URL');

  static String get baseUrl {
    if (_envUrl.isNotEmpty) {
      return _envUrl.endsWith('/') ? _envUrl.substring(0, _envUrl.length - 1) : _envUrl;
    }
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      return 'http://10.0.2.2:8000';
    }
    return 'http://127.0.0.1:8000';
  }

  static Uri wsRoomUri(String roomId, String participantId) {
    final httpUri = Uri.parse(baseUrl);
    final wsScheme = httpUri.scheme == 'https' ? 'wss' : 'ws';
    return httpUri.replace(
      scheme: wsScheme,
      path: '${httpUri.path}/ws/rooms/$roomId',
      queryParameters: {'participant_id': participantId},
    );
  }
}

class MatchJoinResponse {
  const MatchJoinResponse({
    required this.status,
    required this.ticketId,
    required this.participantId,
    this.roomId,
    this.partnerIdentity,
    this.secondsRemaining = 900,
  });

  factory MatchJoinResponse.fromJson(Map<String, dynamic> json) {
    return MatchJoinResponse(
      status: json['status'] as String,
      ticketId: json['ticket_id'] as String,
      participantId: json['participant_id'] as String,
      roomId: json['room_id'] as String?,
      partnerIdentity: json['partner_identity'] as String?,
      secondsRemaining: (json['seconds_remaining'] as num?)?.toInt() ?? 900,
    );
  }

  final String status;
  final String ticketId;
  final String participantId;
  final String? roomId;
  final String? partnerIdentity;
  final int secondsRemaining;

  bool get isMatched => status == 'matched' && roomId != null;
}

class MeloApiClient {
  MeloApiClient({http.Client? client}) : _http = client ?? http.Client();

  final http.Client _http;
  // Allow enough time for cloud free-tier cold starts (e.g. Render wake-up)
  // before falling back to local mock matching.
  static const Duration _timeout = Duration(seconds: 45);

  Future<MatchJoinResponse> joinMatch({
    required String identity,
    String? intentionId,
    required List<String> topicIds,
    String? depthId,
    String? communicationStyleId,
  }) async {
    final uri = Uri.parse('${MeloServerConfig.baseUrl}/api/match/join');
    final resp = await _http
        .post(
          uri,
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({
            'identity': identity,
            'intention_id': intentionId,
            'topic_ids': topicIds,
            'depth_id': depthId,
            'communication_style_id': communicationStyleId,
          }),
        )
        .timeout(_timeout);

    if (resp.statusCode != 200) {
      throw Exception('Match join failed (${resp.statusCode})');
    }
    return MatchJoinResponse.fromJson(jsonDecode(resp.body) as Map<String, dynamic>);
  }

  Future<MatchJoinResponse> pollMatchStatus(String ticketId) async {
    final uri = Uri.parse('${MeloServerConfig.baseUrl}/api/match/status/$ticketId');
    final resp = await _http.get(uri).timeout(_timeout);
    if (resp.statusCode != 200) {
      throw Exception('Match status failed (${resp.statusCode})');
    }
    return MatchJoinResponse.fromJson(jsonDecode(resp.body) as Map<String, dynamic>);
  }

  Future<void> cancelMatch(String ticketId) async {
    try {
      final uri = Uri.parse('${MeloServerConfig.baseUrl}/api/match/$ticketId');
      await _http.delete(uri).timeout(_timeout);
    } catch (_) {
      // Best-effort cleanup when user cancels matchmaking.
    }
  }

  Future<void> reportUser({
    required String roomId,
    required String reporterId,
    required String reportedIdentity,
    required String category,
  }) async {
    try {
      final uri = Uri.parse('${MeloServerConfig.baseUrl}/api/safety/report');
      await _http
          .post(
            uri,
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'room_id': roomId,
              'reporter_id': reporterId,
              'reported_identity': reportedIdentity,
              'category': category,
            }),
          )
          .timeout(_timeout);
    } catch (_) {
      // UI still acknowledges the report locally if network fails.
    }
  }

  WebSocketChannel connectRoom(String roomId, String participantId) {
    return WebSocketChannel.connect(MeloServerConfig.wsRoomUri(roomId, participantId));
  }

  void dispose() {
    _http.close();
  }
}
