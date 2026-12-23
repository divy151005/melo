import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:melo/main.dart';

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  testWidgets('MeloApp renders splash, lands on HomeShell, then starts onboarding', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const MeloApp());

    expect(find.text('melo'), findsOneWidget);
    expect(find.text('Leave a little lighter.'), findsOneWidget);

    // Advance past the splash timer so no pending timers remain.
    await tester.pump(const Duration(seconds: 3));
    await tester.pump(const Duration(milliseconds: 700));

    // Always lands on Home (with bottom NavigationBar: Home / Conversations / Safety / Settings).
    expect(find.text("You don't have to\ncarry it alone."), findsOneWidget);
    expect(find.text('Start a conversation'), findsOneWidget);
    expect(find.byType(NavigationBar), findsOneWidget);

    // Tapping "Start a conversation" before onboarding runs privacy intro first.
    await tester.tap(find.text('Start a conversation'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.text('Your identity stays private'), findsOneWidget);
  });
}
