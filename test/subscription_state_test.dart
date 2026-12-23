import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:melo/core/models/subscription_models.dart';
import 'package:melo/core/state/session_state.dart';
import 'package:melo/core/state/subscription_state.dart';
import 'package:melo/core/theme/app_theme.dart';
import 'package:melo/features/subscriptions/subscription_failure_screen.dart';
import 'package:melo/features/subscriptions/subscription_success_screen.dart';
import 'package:provider/provider.dart';

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  group('SubscriptionStatus & models', () {
    test('maps every backend status wire value to the expected label', () {
      expect(SubscriptionStatus.fromWire('FREE').defaultLabel, 'MELO Basic');
      expect(SubscriptionStatus.fromWire('PENDING').defaultLabel, 'Payment Pending');
      expect(SubscriptionStatus.fromWire('ACTIVE').defaultLabel, 'MELO Plus Active');
      expect(SubscriptionStatus.fromWire('PAST_DUE').defaultLabel, 'Payment Past Due');
      expect(SubscriptionStatus.fromWire('CANCELLED').defaultLabel, 'Subscription Cancelled');
      expect(SubscriptionStatus.fromWire('EXPIRED').defaultLabel, 'Subscription Expired');
      expect(SubscriptionStatus.fromWire('REFUNDED').defaultLabel, 'Subscription Refunded');
      expect(SubscriptionStatus.fromWire('UNKNOWN'), SubscriptionStatus.free);
    });

    test('parses PlansCatalog dynamically without hardcoded pricing', () {
      final catalog = PlansCatalog.fromJson({
        'basic_features': ['Anonymous conversations'],
        'plus_features': ['Premium visual themes'],
        'safety_always_free_note': 'Safety is always free.',
        'payments_mode': 'test',
        'razorpay_configured': true,
        'terms_url': 'https://example.com/terms',
        'privacy_url': 'https://example.com/privacy',
        'plans': [
          {
            'id': 'melo_plus_monthly',
            'name': 'MELO Plus Monthly',
            'tier': 'MELO Plus',
            'billing_interval': 'monthly',
            'amount_minor': 14900,
            'display_price': '₹149',
            'currency': 'INR',
            'billing_period_label': 'per month',
            'renewal_terms': 'Renews monthly.',
            'description': 'Flexible monthly plan.',
            'features': ['Premium visual themes'],
            'provider': 'razorpay',
            'available_for_checkout': true,
          },
          {
            'id': 'melo_plus_annual',
            'name': 'MELO Plus Annual',
            'tier': 'MELO Plus',
            'billing_interval': 'annual',
            'amount_minor': 99900,
            'display_price': '₹999',
            'currency': 'INR',
            'billing_period_label': 'per year',
            'renewal_terms': 'Renews annually.',
            'description': 'Annual savings.',
            'features': ['Premium visual themes'],
            'provider': 'razorpay',
            'available_for_checkout': true,
          },
        ],
      });

      expect(catalog.isTestMode, isTrue);
      expect(catalog.plans.length, 2);
      expect(catalog.plans.first.displayPrice, '₹149');
      expect(catalog.plans.last.isAnnual, isTrue);
      expect(catalog.plans.last.displayPrice, '₹999');
    });

    test('SubscriptionState defaults to MELO Basic and never assumes premium', () {
      final state = SubscriptionState();
      expect(state.isSignedIn, isFalse);
      expect(state.isPremium, isFalse);
      expect(state.entitlement.status, SubscriptionStatus.free);
      expect(state.settingsStatusLabel, 'MELO Basic');
      state.dispose();
    });
  });

  group('Subscription UI screens', () {
    testWidgets('SubscriptionSuccessScreen renders Welcome to MELO Plus.', (tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final ent = SubscriptionEntitlement.fromJson({
        'tier': 'MELO Plus',
        'is_premium': true,
        'status': 'ACTIVE',
        'display_status': 'MELO Plus Active',
        'plan_name': 'MELO Plus Monthly',
        'next_billing_date': '2027-01-23T00:00:00Z',
        'unlocked_features': ['Premium visual themes'],
      });

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider(create: (_) => SessionState()),
            ChangeNotifierProvider(create: (_) => SubscriptionState()),
          ],
          child: MaterialApp(
            theme: AppTheme.light,
            home: SubscriptionSuccessScreen(entitlement: ent),
          ),
        ),
      );
      await tester.pump();

      expect(find.text('Welcome to MELO Plus.'), findsOneWidget);
      expect(find.text('MELO Plus Monthly'), findsOneWidget);
      expect(find.text('MELO Plus Active'), findsOneWidget);
      expect(find.text('Premium visual themes'), findsOneWidget);
    });

    testWidgets('SubscriptionFailureScreen renders friendly cancelled message', (tester) async {
      await tester.pumpWidget(
        ChangeNotifierProvider(
          create: (_) => SessionState(),
          child: MaterialApp(
            theme: AppTheme.light,
            home: const SubscriptionFailureScreen(
              cancelled: true,
              message: 'You closed checkout before completing payment.',
            ),
          ),
        ),
      );
      await tester.pump();

      expect(find.text('Checkout closed'), findsOneWidget);
      expect(find.text('You closed checkout before completing payment.'), findsOneWidget);
    });
  });
}
