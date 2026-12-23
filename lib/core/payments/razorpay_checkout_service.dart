import 'package:flutter/foundation.dart';
import 'package:razorpay_flutter/razorpay_flutter.dart';

class RazorpayPaymentResult {
  const RazorpayPaymentResult({
    required this.paymentId,
    required this.subscriptionId,
    required this.signature,
  });

  final String paymentId;
  final String subscriptionId;
  final String signature;
}

/// Thin wrapper over the official `razorpay_flutter` SDK.
/// Never unlocks premium directly — only forwards signed proof to MELO's backend.
class RazorpayCheckoutService {
  Razorpay? _razorpay;

  bool get isSupported =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  void open({
    required Map<String, dynamic> options,
    required String fallbackSubscriptionId,
    required void Function(RazorpayPaymentResult result) onSuccess,
    required void Function(int code, String message, bool cancelled) onFailure,
    void Function(String walletName)? onExternalWallet,
  }) {
    if (!isSupported) {
      onFailure(
        -1,
        'Razorpay checkout is only available in the Android and iOS app.',
        false,
      );
      return;
    }

    dispose();
    final rzp = Razorpay();
    _razorpay = rzp;

    rzp.on(Razorpay.EVENT_PAYMENT_SUCCESS, (PaymentSuccessResponse resp) {
      final paymentId = resp.paymentId ?? '';
      final signature = resp.signature ?? '';
      final subId = resp.orderId?.startsWith('sub_') == true
          ? resp.orderId!
          : fallbackSubscriptionId;
      // Razorpay Flutter returns paymentId & signature for subscriptions; subscription_id
      // comes from the backend-created checkout payload.
      onSuccess(
        RazorpayPaymentResult(
          paymentId: paymentId,
          subscriptionId: subId,
          signature: signature,
        ),
      );
    });

    rzp.on(Razorpay.EVENT_PAYMENT_ERROR, (PaymentFailureResponse resp) {
      final code = resp.code ?? 0;
      final isCancelled = code == Razorpay.PAYMENT_CANCELLED ||
          (resp.message ?? '').toLowerCase().contains('cancel');
      onFailure(code, resp.message ?? 'Payment was not completed.', isCancelled);
    });

    rzp.on(Razorpay.EVENT_EXTERNAL_WALLET, (ExternalWalletResponse resp) {
      onExternalWallet?.call(resp.walletName ?? '');
    });

    rzp.open(options);
  }

  void dispose() {
    _razorpay?.clear();
    _razorpay = null;
  }
}
