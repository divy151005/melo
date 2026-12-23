import 'dart:convert';
import 'package:http/http.dart' as http;
import '../models/subscription_models.dart';
import 'melo_api_client.dart';

class SubscriptionApiClient {
  SubscriptionApiClient({http.Client? client}) : _http = client ?? http.Client();

  final http.Client _http;
  static const Duration _timeout = Duration(seconds: 45);

  Map<String, String> _headers(String? token) => {
        'Content-Type': 'application/json',
        if (token != null && token.isNotEmpty) 'Authorization': 'Bearer $token',
      };

  String _extractError(http.Response resp, String fallback) {
    try {
      final decoded = jsonDecode(resp.body);
      if (decoded is Map && decoded['detail'] is String) {
        return decoded['detail'] as String;
      }
    } catch (_) {}
    return fallback;
  }

  Future<PlansCatalog> fetchPlans() async {
    final uri = Uri.parse('${MeloServerConfig.baseUrl}/api/subscriptions/plans');
    final resp = await _http.get(uri).timeout(_timeout);
    if (resp.statusCode != 200) {
      throw ApiException(
        _extractError(resp, 'Could not load subscription plans right now.'),
        statusCode: resp.statusCode,
      );
    }
    return PlansCatalog.fromJson(jsonDecode(resp.body) as Map<String, dynamic>);
  }

  Future<SubscriptionEntitlement> fetchMe(String token) async {
    final uri = Uri.parse('${MeloServerConfig.baseUrl}/api/subscriptions/me');
    final resp = await _http.get(uri, headers: _headers(token)).timeout(_timeout);
    if (resp.statusCode != 200) {
      throw ApiException(
        _extractError(resp, 'Could not check your subscription status.'),
        statusCode: resp.statusCode,
      );
    }
    return SubscriptionEntitlement.fromJson(jsonDecode(resp.body) as Map<String, dynamic>);
  }

  Future<CreatedSubscription> createSubscription({
    required String token,
    required String planId,
    String provider = 'razorpay',
  }) async {
    final uri = Uri.parse('${MeloServerConfig.baseUrl}/api/subscriptions/create');
    final resp = await _http
        .post(
          uri,
          headers: _headers(token),
          body: jsonEncode({'plan_id': planId, 'provider': provider}),
        )
        .timeout(_timeout);
    if (resp.statusCode != 200) {
      throw ApiException(
        _extractError(resp, 'Unable to start checkout right now. Please try again.'),
        statusCode: resp.statusCode,
      );
    }
    return CreatedSubscription.fromJson(jsonDecode(resp.body) as Map<String, dynamic>);
  }

  Future<SubscriptionEntitlement> verifyPayment({
    required String token,
    required String providerSubscriptionId,
    required String providerPaymentId,
    required String signature,
    String provider = 'razorpay',
  }) async {
    final uri = Uri.parse('${MeloServerConfig.baseUrl}/api/subscriptions/verify');
    final resp = await _http
        .post(
          uri,
          headers: _headers(token),
          body: jsonEncode({
            'provider': provider,
            'provider_subscription_id': providerSubscriptionId,
            'provider_payment_id': providerPaymentId,
            'signature': signature,
          }),
        )
        .timeout(_timeout);
    if (resp.statusCode != 200) {
      throw ApiException(
        _extractError(resp, 'We could not confirm your payment yet. Please refresh shortly.'),
        statusCode: resp.statusCode,
      );
    }
    return SubscriptionEntitlement.fromJson(jsonDecode(resp.body) as Map<String, dynamic>);
  }

  Future<SubscriptionEntitlement> cancelSubscription({
    required String token,
    bool cancelAtCycleEnd = true,
  }) async {
    final uri = Uri.parse('${MeloServerConfig.baseUrl}/api/subscriptions/cancel');
    final resp = await _http
        .post(
          uri,
          headers: _headers(token),
          body: jsonEncode({'cancel_at_cycle_end': cancelAtCycleEnd}),
        )
        .timeout(_timeout);
    if (resp.statusCode != 200) {
      throw ApiException(
        _extractError(resp, 'Unable to cancel auto-renewal right now. Please try again.'),
        statusCode: resp.statusCode,
      );
    }
    return SubscriptionEntitlement.fromJson(jsonDecode(resp.body) as Map<String, dynamic>);
  }

  Future<SubscriptionEntitlement> refresh(String token) async {
    final uri = Uri.parse('${MeloServerConfig.baseUrl}/api/subscriptions/refresh');
    final resp = await _http.post(uri, headers: _headers(token)).timeout(_timeout);
    if (resp.statusCode != 200) {
      throw ApiException(
        _extractError(resp, 'Could not refresh your subscription status.'),
        statusCode: resp.statusCode,
      );
    }
    return SubscriptionEntitlement.fromJson(jsonDecode(resp.body) as Map<String, dynamic>);
  }

  Future<SubscriptionEntitlement> restore(String token) async {
    final uri = Uri.parse('${MeloServerConfig.baseUrl}/api/subscriptions/restore');
    final resp = await _http.post(uri, headers: _headers(token)).timeout(_timeout);
    if (resp.statusCode != 200) {
      throw ApiException(
        _extractError(resp, 'Could not restore your subscription right now.'),
        statusCode: resp.statusCode,
      );
    }
    return SubscriptionEntitlement.fromJson(jsonDecode(resp.body) as Map<String, dynamic>);
  }

  Future<List<PaymentTransaction>> fetchTransactions(String token) async {
    final uri = Uri.parse('${MeloServerConfig.baseUrl}/api/subscriptions/transactions');
    final resp = await _http.get(uri, headers: _headers(token)).timeout(_timeout);
    if (resp.statusCode != 200) {
      throw ApiException(
        _extractError(resp, 'Could not load payment history.'),
        statusCode: resp.statusCode,
      );
    }
    final decoded = jsonDecode(resp.body) as Map<String, dynamic>;
    final list = decoded['transactions'] as List<dynamic>? ?? const [];
    return list.map((e) => PaymentTransaction.fromJson(e as Map<String, dynamic>)).toList();
  }

  void dispose() {
    _http.close();
  }
}
