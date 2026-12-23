enum SubscriptionStatus {
  free('FREE'),
  pending('PENDING'),
  active('ACTIVE'),
  pastDue('PAST_DUE'),
  cancelled('CANCELLED'),
  expired('EXPIRED'),
  refunded('REFUNDED');

  const SubscriptionStatus(this.wireValue);
  final String wireValue;

  static SubscriptionStatus fromWire(String? raw) {
    for (final s in SubscriptionStatus.values) {
      if (s.wireValue == (raw ?? '').toUpperCase()) return s;
    }
    return SubscriptionStatus.free;
  }

  String get defaultLabel {
    switch (this) {
      case SubscriptionStatus.free:
        return 'MELO Basic';
      case SubscriptionStatus.pending:
        return 'Payment Pending';
      case SubscriptionStatus.active:
        return 'MELO Plus Active';
      case SubscriptionStatus.pastDue:
        return 'Payment Past Due';
      case SubscriptionStatus.cancelled:
        return 'Subscription Cancelled';
      case SubscriptionStatus.expired:
        return 'Subscription Expired';
      case SubscriptionStatus.refunded:
        return 'Subscription Refunded';
    }
  }
}

class AuthUser {
  const AuthUser({
    required this.id,
    required this.email,
    required this.createdAt,
  });

  factory AuthUser.fromJson(Map<String, dynamic> json) => AuthUser(
        id: json['id'] as String,
        email: json['email'] as String,
        createdAt: json['created_at'] as String? ?? '',
      );

  final String id;
  final String email;
  final String createdAt;
}

class SubscriptionPlan {
  const SubscriptionPlan({
    required this.id,
    required this.name,
    required this.tier,
    required this.billingInterval,
    required this.amountMinor,
    required this.displayPrice,
    required this.currency,
    required this.billingPeriodLabel,
    required this.renewalTerms,
    required this.description,
    required this.features,
    required this.provider,
    required this.availableForCheckout,
  });

  factory SubscriptionPlan.fromJson(Map<String, dynamic> json) => SubscriptionPlan(
        id: json['id'] as String,
        name: json['name'] as String,
        tier: json['tier'] as String? ?? 'MELO Plus',
        billingInterval: json['billing_interval'] as String,
        amountMinor: (json['amount_minor'] as num).toInt(),
        displayPrice: json['display_price'] as String,
        currency: json['currency'] as String? ?? 'INR',
        billingPeriodLabel: json['billing_period_label'] as String? ?? '',
        renewalTerms: json['renewal_terms'] as String? ?? '',
        description: json['description'] as String? ?? '',
        features: (json['features'] as List<dynamic>? ?? const [])
            .map((e) => e.toString())
            .toList(),
        provider: json['provider'] as String? ?? 'razorpay',
        availableForCheckout: json['available_for_checkout'] as bool? ?? false,
      );

  final String id;
  final String name;
  final String tier;
  final String billingInterval; // monthly | annual
  final int amountMinor;
  final String displayPrice;
  final String currency;
  final String billingPeriodLabel;
  final String renewalTerms;
  final String description;
  final List<String> features;
  final String provider;
  final bool availableForCheckout;

  bool get isAnnual => billingInterval == 'annual';
}

class PlansCatalog {
  const PlansCatalog({
    required this.basicFeatures,
    required this.plusFeatures,
    required this.safetyAlwaysFreeNote,
    required this.paymentsMode,
    required this.razorpayConfigured,
    required this.termsUrl,
    required this.privacyUrl,
    required this.plans,
  });

  factory PlansCatalog.fromJson(Map<String, dynamic> json) => PlansCatalog(
        basicFeatures: (json['basic_features'] as List<dynamic>? ?? const [])
            .map((e) => e.toString())
            .toList(),
        plusFeatures: (json['plus_features'] as List<dynamic>? ?? const [])
            .map((e) => e.toString())
            .toList(),
        safetyAlwaysFreeNote: json['safety_always_free_note'] as String? ?? '',
        paymentsMode: json['payments_mode'] as String? ?? 'test',
        razorpayConfigured: json['razorpay_configured'] as bool? ?? false,
        termsUrl: json['terms_url'] as String? ?? '',
        privacyUrl: json['privacy_url'] as String? ?? '',
        plans: (json['plans'] as List<dynamic>? ?? const [])
            .map((e) => SubscriptionPlan.fromJson(e as Map<String, dynamic>))
            .toList(),
      );

  final List<String> basicFeatures;
  final List<String> plusFeatures;
  final String safetyAlwaysFreeNote;
  final String paymentsMode;
  final bool razorpayConfigured;
  final String termsUrl;
  final String privacyUrl;
  final List<SubscriptionPlan> plans;

  bool get isTestMode => paymentsMode != 'live';
}

class CreatedSubscription {
  const CreatedSubscription({
    required this.subscriptionId,
    required this.provider,
    required this.providerSubscriptionId,
    required this.status,
    required this.planId,
    required this.planName,
    required this.amountMinor,
    required this.displayPrice,
    required this.currency,
    required this.billingInterval,
    required this.paymentsMode,
    required this.checkoutPayload,
  });

  factory CreatedSubscription.fromJson(Map<String, dynamic> json) => CreatedSubscription(
        subscriptionId: json['subscription_id'] as String,
        provider: json['provider'] as String,
        providerSubscriptionId: json['provider_subscription_id'] as String,
        status: SubscriptionStatus.fromWire(json['status'] as String?),
        planId: json['plan_id'] as String,
        planName: json['plan_name'] as String,
        amountMinor: (json['amount_minor'] as num).toInt(),
        displayPrice: json['display_price'] as String,
        currency: json['currency'] as String? ?? 'INR',
        billingInterval: json['billing_interval'] as String,
        paymentsMode: json['payments_mode'] as String? ?? 'test',
        checkoutPayload: Map<String, dynamic>.from(
          json['checkout_payload'] as Map? ?? const {},
        ),
      );

  final String subscriptionId;
  final String provider;
  final String providerSubscriptionId;
  final SubscriptionStatus status;
  final String planId;
  final String planName;
  final int amountMinor;
  final String displayPrice;
  final String currency;
  final String billingInterval;
  final String paymentsMode;
  final Map<String, dynamic> checkoutPayload;
}

class SubscriptionEntitlement {
  const SubscriptionEntitlement({
    required this.tier,
    required this.isPremium,
    required this.status,
    required this.displayStatus,
    this.planId,
    this.planName,
    this.billingInterval,
    this.provider,
    this.providerSubscriptionId,
    this.startDate,
    this.expiryDate,
    this.nextBillingDate,
    this.gracePeriodUntil,
    this.autoRenew = false,
    this.cancelAtPeriodEnd = false,
    this.cancelledAt,
    this.managementUrl,
    this.unlockedFeatures = const [],
    this.canCancel = false,
    this.lastCheckedAt,
  });

  factory SubscriptionEntitlement.free() => const SubscriptionEntitlement(
        tier: 'MELO Basic',
        isPremium: false,
        status: SubscriptionStatus.free,
        displayStatus: 'MELO Basic',
      );

  factory SubscriptionEntitlement.fromJson(Map<String, dynamic> json) {
    final status = SubscriptionStatus.fromWire(json['status'] as String?);
    return SubscriptionEntitlement(
      tier: json['tier'] as String? ?? 'MELO Basic',
      isPremium: json['is_premium'] as bool? ?? false,
      status: status,
      displayStatus: json['display_status'] as String? ?? status.defaultLabel,
      planId: json['plan_id'] as String?,
      planName: json['plan_name'] as String?,
      billingInterval: json['billing_interval'] as String?,
      provider: json['provider'] as String?,
      providerSubscriptionId: json['provider_subscription_id'] as String?,
      startDate: _parseDate(json['start_date'] as String?),
      expiryDate: _parseDate(json['expiry_date'] as String?),
      nextBillingDate: _parseDate(json['next_billing_date'] as String?),
      gracePeriodUntil: _parseDate(json['grace_period_until'] as String?),
      autoRenew: json['auto_renew'] as bool? ?? false,
      cancelAtPeriodEnd: json['cancel_at_period_end'] as bool? ?? false,
      cancelledAt: _parseDate(json['cancelled_at'] as String?),
      managementUrl: json['management_url'] as String?,
      unlockedFeatures: (json['unlocked_features'] as List<dynamic>? ?? const [])
          .map((e) => e.toString())
          .toList(),
      canCancel: json['can_cancel'] as bool? ?? false,
      lastCheckedAt: _parseDate(json['last_checked_at'] as String?),
    );
  }

  static DateTime? _parseDate(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    return DateTime.tryParse(raw)?.toLocal();
  }

  final String tier;
  final bool isPremium;
  final SubscriptionStatus status;
  final String displayStatus;
  final String? planId;
  final String? planName;
  final String? billingInterval;
  final String? provider;
  final String? providerSubscriptionId;
  final DateTime? startDate;
  final DateTime? expiryDate;
  final DateTime? nextBillingDate;
  final DateTime? gracePeriodUntil;
  final bool autoRenew;
  final bool cancelAtPeriodEnd;
  final DateTime? cancelledAt;
  final String? managementUrl;
  final List<String> unlockedFeatures;
  final bool canCancel;
  final DateTime? lastCheckedAt;
}

class PaymentTransaction {
  const PaymentTransaction({
    required this.id,
    this.subscriptionId,
    required this.provider,
    required this.providerPaymentId,
    required this.amountMinor,
    required this.displayAmount,
    required this.currency,
    required this.status,
    this.eventType,
    required this.paymentDate,
  });

  factory PaymentTransaction.fromJson(Map<String, dynamic> json) => PaymentTransaction(
        id: json['id'] as String,
        subscriptionId: json['subscription_id'] as String?,
        provider: json['provider'] as String? ?? 'razorpay',
        providerPaymentId: json['provider_payment_id'] as String? ?? '',
        amountMinor: (json['amount_minor'] as num?)?.toInt() ?? 0,
        displayAmount: json['display_amount'] as String? ?? '',
        currency: json['currency'] as String? ?? 'INR',
        status: json['status'] as String? ?? '',
        eventType: json['event_type'] as String?,
        paymentDate: DateTime.tryParse(json['payment_date'] as String? ?? '')?.toLocal() ??
            DateTime.now(),
      );

  final String id;
  final String? subscriptionId;
  final String provider;
  final String providerPaymentId;
  final int amountMinor;
  final String displayAmount;
  final String currency;
  final String status;
  final String? eventType;
  final DateTime paymentDate;
}

class ApiException implements Exception {
  const ApiException(this.message, {this.statusCode});
  final String message;
  final int? statusCode;

  @override
  String toString() => message;
}
