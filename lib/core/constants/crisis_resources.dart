/// Crisis / emergency resources shown from "Safety Help".
///
/// IMPORTANT — verify before launch. These entries were checked against
/// public sources during prototyping (Tele-MANAS: findahelpline.com listing
/// shows 14416, toll-free, 24/7, English + ~20 regional languages), but
/// helpline numbers and operating details change. Before public launch:
///   1. Re-verify every number with the operating body.
///   2. Have a clinical/safety advisor review the wording.
///   3. Add resources per country (the app is India-first; see §13 of the
///      project instructions: "based on the user's country when available").
class CrisisResource {
  const CrisisResource({
    required this.name,
    required this.number,
    required this.description,
  });

  final String name;
  final String number;
  final String description;
}

class CrisisResources {
  CrisisResources._();

  static const String regionLabel = 'India';

  static const List<CrisisResource> india = [
    CrisisResource(
      name: 'Emergency services',
      number: '112',
      description: "India's national emergency number, for immediate danger.",
    ),
    CrisisResource(
      name: 'Tele-MANAS',
      number: '14416',
      description: 'A government-run mental health helpline, free and open 24/7, in many languages.',
    ),
  ];
}
