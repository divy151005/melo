import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'core/state/session_state.dart';
import 'core/state/subscription_state.dart';
import 'core/theme/app_theme.dart';
import 'features/onboarding/splash_screen.dart';

void main() {
  runApp(const MeloApp());
}

class MeloApp extends StatefulWidget {
  const MeloApp({super.key});

  @override
  State<MeloApp> createState() => _MeloAppState();
}

class _MeloAppState extends State<MeloApp> with WidgetsBindingObserver {
  late final SubscriptionState _subscriptionState;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _subscriptionState = SubscriptionState()..initialize();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && _subscriptionState.isSignedIn) {
      _subscriptionState.refreshEntitlement();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _subscriptionState.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => SessionState()),
        ChangeNotifierProvider.value(value: _subscriptionState),
      ],
      child: MaterialApp(
        title: 'MELO',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light,
        home: const SplashScreen(),
      ),
    );
  }
}
