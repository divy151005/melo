import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../models/subscription_models.dart';
import '../network/auth_api_client.dart';
import '../network/subscription_api_client.dart';

/// Holds authenticated billing account state (private — never shared in chat)
/// and the central MELO Plus entitlement fetched from the backend.
class SubscriptionState extends ChangeNotifier {
  SubscriptionState({
    AuthApiClient? authApi,
    SubscriptionApiClient? subscriptionApi,
    FlutterSecureStorage? secureStorage,
  })  : _authApi = authApi ?? AuthApiClient(),
        _subApi = subscriptionApi ?? SubscriptionApiClient(),
        _storage = secureStorage ?? const FlutterSecureStorage();

  static const _tokenKey = 'melo_auth_token';

  final AuthApiClient _authApi;
  final SubscriptionApiClient _subApi;
  final FlutterSecureStorage _storage;

  String? _accessToken;
  AuthUser? _user;
  PlansCatalog? _catalog;
  SubscriptionEntitlement _entitlement = SubscriptionEntitlement.free();
  List<PaymentTransaction> _transactions = const [];

  bool _initialized = false;
  bool _loadingPlans = false;
  bool _loadingEntitlement = false;
  bool _authBusy = false;
  bool _checkoutBusy = false;
  bool _disposed = false;
  String? _errorMessage;

  @override
  void notifyListeners() {
    if (!_disposed) super.notifyListeners();
  }

  String? get accessToken => _accessToken;
  AuthUser? get user => _user;
  bool get isSignedIn => _accessToken != null && _user != null;
  PlansCatalog? get catalog => _catalog;
  SubscriptionEntitlement get entitlement => _entitlement;
  List<PaymentTransaction> get transactions => _transactions;

  bool get isInitialized => _initialized;
  bool get loadingPlans => _loadingPlans;
  bool get loadingEntitlement => _loadingEntitlement;
  bool get authBusy => _authBusy;
  bool get checkoutBusy => _checkoutBusy;
  String? get errorMessage => _errorMessage;

  bool get isPremium => _entitlement.isPremium;

  String get settingsStatusLabel {
    if (!isSignedIn) return 'MELO Basic';
    return _entitlement.displayStatus;
  }

  Future<void> initialize() async {
    if (_initialized) return;
    _initialized = true;
    try {
      final savedToken = await _storage.read(key: _tokenKey);
      if (savedToken != null && savedToken.isNotEmpty) {
        _accessToken = savedToken;
        _user = await _authApi.me(savedToken);
        await refreshEntitlement();
      }
    } catch (_) {
      // Clear stale token safely so user can sign in again.
      await _clearSession(notify: false);
    }
    notifyListeners();
  }

  Future<void> loadPlans() async {
    _loadingPlans = true;
    _errorMessage = null;
    notifyListeners();
    try {
      _catalog = await _subApi.fetchPlans();
    } on ApiException catch (e) {
      _errorMessage = e.message;
    } catch (_) {
      _errorMessage = 'Could not reach MELO right now. Please check your connection.';
    } finally {
      _loadingPlans = false;
      notifyListeners();
    }
  }

  Future<bool> register({required String email, required String password}) async {
    _authBusy = true;
    _errorMessage = null;
    notifyListeners();
    try {
      final session = await _authApi.register(email: email, password: password);
      await _saveSession(session);
      await refreshEntitlement();
      return true;
    } on ApiException catch (e) {
      _errorMessage = e.message;
      return false;
    } catch (_) {
      _errorMessage = 'Could not create your account right now. Please try again.';
      return false;
    } finally {
      _authBusy = false;
      notifyListeners();
    }
  }

  Future<bool> login({required String email, required String password}) async {
    _authBusy = true;
    _errorMessage = null;
    notifyListeners();
    try {
      final session = await _authApi.login(email: email, password: password);
      await _saveSession(session);
      await refreshEntitlement();
      return true;
    } on ApiException catch (e) {
      _errorMessage = e.message;
      return false;
    } catch (_) {
      _errorMessage = 'Could not sign you in right now. Please try again.';
      return false;
    } finally {
      _authBusy = false;
      notifyListeners();
    }
  }

  Future<void> signOut() async {
    await _clearSession(notify: true);
  }

  Future<void> refreshEntitlement({bool syncWithProvider = false}) async {
    final token = _accessToken;
    if (token == null || token.isEmpty) {
      _entitlement = SubscriptionEntitlement.free();
      notifyListeners();
      return;
    }
    _loadingEntitlement = true;
    notifyListeners();
    try {
      _entitlement = syncWithProvider
          ? await _subApi.refresh(token)
          : await _subApi.fetchMe(token);
      _errorMessage = null;
    } on ApiException catch (e) {
      if (e.statusCode == 401) {
        await _clearSession(notify: false);
      } else {
        _errorMessage = e.message;
      }
    } catch (_) {
      // Keep the last verified state on transient network failure.
    } finally {
      _loadingEntitlement = false;
      notifyListeners();
    }
  }

  Future<SubscriptionEntitlement?> restorePurchases() async {
    final token = _accessToken;
    if (token == null || token.isEmpty) return null;
    _loadingEntitlement = true;
    _errorMessage = null;
    notifyListeners();
    try {
      _entitlement = await _subApi.restore(token);
      return _entitlement;
    } on ApiException catch (e) {
      _errorMessage = e.message;
      return null;
    } catch (_) {
      _errorMessage = 'Could not restore your subscription right now.';
      return null;
    } finally {
      _loadingEntitlement = false;
      notifyListeners();
    }
  }

  Future<CreatedSubscription?> startSubscriptionCheckout(String planId) async {
    if (_checkoutBusy) return null;
    final token = _accessToken;
    if (token == null || token.isEmpty) {
      _errorMessage = 'Please sign in first to start your MELO Plus subscription.';
      notifyListeners();
      return null;
    }
    _checkoutBusy = true;
    _errorMessage = null;
    notifyListeners();
    try {
      final created = await _subApi.createSubscription(token: token, planId: planId);
      // Reflect PENDING state from backend without unlocking premium.
      await refreshEntitlement();
      return created;
    } on ApiException catch (e) {
      _errorMessage = e.message;
      return null;
    } catch (_) {
      _errorMessage = 'Unable to start checkout right now. Please try again.';
      return null;
    } finally {
      _checkoutBusy = false;
      notifyListeners();
    }
  }

  Future<SubscriptionEntitlement?> verifyRazorpayPayment({
    required String providerSubscriptionId,
    required String providerPaymentId,
    required String signature,
  }) async {
    final token = _accessToken;
    if (token == null || token.isEmpty) return null;
    _checkoutBusy = true;
    _errorMessage = null;
    notifyListeners();
    try {
      _entitlement = await _subApi.verifyPayment(
        token: token,
        providerSubscriptionId: providerSubscriptionId,
        providerPaymentId: providerPaymentId,
        signature: signature,
      );
      return _entitlement;
    } on ApiException catch (e) {
      _errorMessage = e.message;
      await refreshEntitlement();
      return null;
    } catch (_) {
      _errorMessage = 'Payment verification was interrupted. Refresh status in a moment.';
      return null;
    } finally {
      _checkoutBusy = false;
      notifyListeners();
    }
  }

  Future<bool> cancelSubscription({bool cancelAtCycleEnd = true}) async {
    final token = _accessToken;
    if (token == null || token.isEmpty) return false;
    _loadingEntitlement = true;
    _errorMessage = null;
    notifyListeners();
    try {
      _entitlement = await _subApi.cancelSubscription(
        token: token,
        cancelAtCycleEnd: cancelAtCycleEnd,
      );
      return true;
    } on ApiException catch (e) {
      _errorMessage = e.message;
      return false;
    } catch (_) {
      _errorMessage = 'Could not cancel automatic renewal right now.';
      return false;
    } finally {
      _loadingEntitlement = false;
      notifyListeners();
    }
  }

  Future<void> loadTransactions() async {
    final token = _accessToken;
    if (token == null || token.isEmpty) {
      _transactions = const [];
      notifyListeners();
      return;
    }
    try {
      _transactions = await _subApi.fetchTransactions(token);
      notifyListeners();
    } catch (_) {
      // Non-fatal: management screen keeps existing list.
    }
  }

  Future<void> _saveSession(AuthSession session) async {
    _accessToken = session.accessToken;
    _user = session.user;
    try {
      await _storage.write(key: _tokenKey, value: session.accessToken);
    } catch (_) {
      // Fallback safely to in-memory session in unsupported/test environments.
    }
  }

  Future<void> _clearSession({required bool notify}) async {
    _accessToken = null;
    _user = null;
    _entitlement = SubscriptionEntitlement.free();
    _transactions = const [];
    try {
      await _storage.delete(key: _tokenKey);
    } catch (_) {}
    if (notify) notifyListeners();
  }

  void clearError() {
    _errorMessage = null;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _authApi.dispose();
    _subApi.dispose();
    super.dispose();
  }
}
