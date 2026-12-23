import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:melo/main.dart';

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  testWidgets('MeloApp renders splash screen and transitions to privacy intro', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const MeloApp());

    expect(find.text('melo'), findsOneWidget);
    expect(find.text('Leave a little lighter.'), findsOneWidget);

    // Advance past the splash timer so no pending timers remain.
    await tester.pump(const Duration(seconds: 3));
    await tester.pump(const Duration(milliseconds: 700));

    expect(find.text('Your identity stays private'), findsOneWidget);
  });
}
