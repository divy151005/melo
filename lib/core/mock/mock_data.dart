import 'dart:math';

class ChoiceOption {
  const ChoiceOption(this.id, this.label, {this.emoji, this.subtitle});
  final String id;
  final String label;
  final String? emoji;
  final String? subtitle;
}

/// Static content standing in for real backend / AI-service responses. In
/// Phase 2+ this file is replaced by calls to the Spring Boot API and the
/// FastAPI question engine.
class MockData {
  MockData._();

  static const intentions = [
    ChoiceOption('vent', 'I want to vent', emoji: '🗣️'),
    ChoiceOption(
      'listen',
      'I want someone to listen',
      emoji: '👂',
      subtitle: "I don't want advice. I just want someone to listen.",
    ),
    ChoiceOption('meaningful', 'Meaningful conversation', emoji: '💭'),
    ChoiceOption('stressed', "I'm stressed", emoji: '😰'),
    ChoiceOption('college', 'College & studies', emoji: '🎓'),
    ChoiceOption('career', 'Career', emoji: '💼'),
    ChoiceOption('relationships', 'Relationships', emoji: '❤️'),
    ChoiceOption('lonely', 'Feeling lonely', emoji: '😶'),
    ChoiceOption('positive', 'Something positive', emoji: '🌱'),
    ChoiceOption('surprise', 'Surprise me', emoji: '✨'),
  ];

  static const topics = [
    ChoiceOption('emotions', 'Emotions'),
    ChoiceOption('self_reflection', 'Self-reflection'),
    ChoiceOption('friendship', 'Friendship'),
    ChoiceOption('family', 'Family'),
    ChoiceOption('confidence', 'Confidence'),
    ChoiceOption('future', 'Future & goals'),
    ChoiceOption('growth', 'Personal growth'),
    ChoiceOption('light_fun', 'Something light & fun'),
  ];

  static const depths = [
    ChoiceOption('light', 'Light', emoji: '🌱', subtitle: 'Casual, easy, positive conversation.'),
    ChoiceOption('personal', 'Personal', emoji: '💭', subtitle: 'Meaningful, a bit more open.'),
    ChoiceOption('deep', 'Deep', emoji: '🧠', subtitle: 'Reflective, honest, unhurried.'),
  ];

  static const communicationStyles = [
    ChoiceOption('talk', 'I mainly want to talk', emoji: '💬'),
    ChoiceOption('listen', 'I mainly want to listen', emoji: '👂'),
    ChoiceOption('balanced', 'A bit of both', emoji: '🤝'),
  ];

  static const helpMeStartPrompts = [
    "Something I'm worried about…",
    "Something I haven't told anyone…",
    'Something I wish people understood…',
    "Something I'm proud of…",
    'Something I want to change…',
    "Something I'm afraid of…",
  ];

  /// A small slice of the curated question bank, per depth. The real
  /// service selects from 500–1,000+ questions using conversation context.
  static const Map<String, List<String>> questionBank = {
    'light': [
      "What's something small that made you smile this week?",
      'If today had a soundtrack, what would be playing right now?',
      "What's a tiny win you don't usually give yourself credit for?",
    ],
    'personal': [
      "What's something you've been worried about recently?",
      'What part of your future worries you the most?',
      "Who's someone who's shaped how you see yourself?",
      "What's something you needed to hear lately, that no one said?",
    ],
    'deep': [
      "What's something you've never said out loud before?",
      'What would you tell yourself a year ago, if you could?',
      "What does 'enough' look like for you right now?",
    ],
  };

  /// Canned stand-ins for the other person's replies (prototype only).
  static const partnerReplies = [
    "Yeah, I get that. It's been on my mind too, honestly.",
    "Thank you for saying that. It's not easy to put into words.",
    'That makes a lot of sense to me.',
    "I think I'd feel the same way in your place.",
  ];

  static const helpedOptions = [
    'Being heard',
    'Sharing my thoughts',
    'Another perspective',
    'The questions',
    'Knowing someone listened',
  ];

  static const _adjectives = [
    'Quiet', 'Blue', 'Silver', 'Gentle', 'Soft', 'Calm', 'Distant', 'Hidden', 'Warm', 'Still',
  ];
  static const _nouns = [
    'Moon', 'Cloud', 'River', 'Star', 'Leaf', 'Harbor', 'Ember', 'Tide', 'Willow', 'Horizon',
  ];

  /// Produces identities shaped like the spec's examples (Moon_4821,
  /// BlueCloud_731): an optional adjective, a noun, then `_` and digits.
  static String generateIdentity([Random? rand]) {
    final r = rand ?? Random();
    final noun = _nouns[r.nextInt(_nouns.length)];
    final number = 100 + r.nextInt(9000);
    if (r.nextBool()) return '${noun}_$number';
    final adjective = _adjectives[r.nextInt(_adjectives.length)];
    return '$adjective${noun}_$number';
  }
}
