import 'package:flutter/foundation.dart';
import '../mock/mock_data.dart';

enum MessageSender { me, partner, system, aiQuestion }

class ConversationMessage {
  ConversationMessage({required this.sender, required this.text, DateTime? timestamp})
      : timestamp = timestamp ?? DateTime.now();

  final MessageSender sender;
  final String text;
  final DateTime timestamp;
}

/// Holds everything that flows between screens in this mock session:
/// onboarding choices, anonymous identities, the transcript, and
/// timer/extension state. A real build swaps the mutating methods for API
/// calls into Spring Boot and a WebSocket stream — and the timer becomes
/// server-authoritative so both people see the same clock.
class SessionState extends ChangeNotifier {
  // Accessibility / settings
  bool reduceMotion = false;
  bool notificationsEnabled = true;

  // Onboarding
  bool ageConfirmed = false;
  String? myIdentity;

  // Preferences
  String? intentionId;
  final Set<String> topicIds = {};
  String? depthId;
  String? communicationStyleId;

  // Conversation
  String? roomId;
  String? participantId;
  String? partnerIdentity;
  static const int sessionSecondsInitial = 15 * 60;
  static const int extensionSeconds = 15 * 60;
  static const int maxSeconds = 60 * 60;

  int secondsRemaining = sessionSecondsInitial;
  int extensionsGranted = 0;
  bool extensionRequestedByMe = false;
  bool partnerRequestedExtension = false;
  bool conversationEnded = false;
  bool partnerBlocked = false;
  String? reportedCategory;
  final List<ConversationMessage> messages = [];

  bool get isLiveRoom => roomId != null && participantId != null;

  // Ending
  String? feelingAfter; // worse / same / better / much_better
  final Set<String> helpedBy = {};
  String? privateReflection;

  void toggleReduceMotion() {
    reduceMotion = !reduceMotion;
    notifyListeners();
  }

  void toggleNotifications() {
    notificationsEnabled = !notificationsEnabled;
    notifyListeners();
  }

  void confirmAge() {
    ageConfirmed = true;
    notifyListeners();
  }

  void generateMyIdentity() {
    myIdentity = MockData.generateIdentity();
    notifyListeners();
  }

  void setIntention(String id) {
    intentionId = id;
    notifyListeners();
  }

  void toggleTopic(String id) {
    if (topicIds.contains(id)) {
      topicIds.remove(id);
    } else if (topicIds.length < 3) {
      topicIds.add(id);
    }
    notifyListeners();
  }

  void setDepth(String id) {
    depthId = id;
    notifyListeners();
  }

  void setCommunicationStyle(String id) {
    communicationStyleId = id;
    notifyListeners();
  }

  /// Clears everything belonging to a single conversation so "Start a
  /// conversation" from Home never carries stale state.
  void startNewSession() {
    roomId = null;
    participantId = null;
    partnerIdentity = null;
    intentionId = null;
    topicIds.clear();
    depthId = null;
    communicationStyleId = null;
    secondsRemaining = sessionSecondsInitial;
    extensionsGranted = 0;
    extensionRequestedByMe = false;
    partnerRequestedExtension = false;
    conversationEnded = false;
    partnerBlocked = false;
    reportedCategory = null;
    messages.clear();
    feelingAfter = null;
    helpedBy.clear();
    privateReflection = null;
    notifyListeners();
  }

  void matchWithPartner() {
    partnerIdentity = MockData.generateIdentity();
    notifyListeners();
  }

  void setMatchedRoom({
    required String roomId,
    required String participantId,
    required String partnerIdentity,
    required int secondsRemaining,
  }) {
    this.roomId = roomId;
    this.participantId = participantId;
    this.partnerIdentity = partnerIdentity;
    this.secondsRemaining = secondsRemaining;
    notifyListeners();
  }

  void syncTimer(int seconds, {int? extensionsGranted}) {
    secondsRemaining = seconds < 0 ? 0 : seconds;
    if (extensionsGranted != null) {
      this.extensionsGranted = extensionsGranted;
    }
    notifyListeners();
  }

  void setPartnerRequestedExtension(bool requested) {
    partnerRequestedExtension = requested;
    notifyListeners();
  }

  void applyServerExtension({
    required int secondsRemaining,
    required int extensionsGranted,
  }) {
    this.secondsRemaining = secondsRemaining;
    this.extensionsGranted = extensionsGranted;
    extensionRequestedByMe = false;
    partnerRequestedExtension = false;
    addSystemMessage('BOTH AGREED · +15:00');
  }

  void _add(MessageSender sender, String text) {
    messages.add(ConversationMessage(sender: sender, text: text));
    notifyListeners();
  }

  void sendMyMessage(String text) => _add(MessageSender.me, text);
  void receiveAiQuestion(String text) => _add(MessageSender.aiQuestion, text);
  void receivePartnerMessage(String text) => _add(MessageSender.partner, text);
  void addSystemMessage(String text) => _add(MessageSender.system, text);

  void tickSecond() {
    if (secondsRemaining > 0) {
      secondsRemaining -= 1;
      notifyListeners();
    }
  }

  /// Total session length so far is 15 min + 15 min per granted extension,
  /// capped at 60 min — so at most three extensions.
  bool get canExtend =>
      sessionSecondsInitial + extensionsGranted * extensionSeconds < maxSeconds;

  void requestExtension() {
    extensionRequestedByMe = true;
    notifyListeners();
  }

  void cancelExtensionRequest() {
    extensionRequestedByMe = false;
    notifyListeners();
  }

  /// Called only once BOTH people have agreed (the backend decides this).
  void grantExtension() {
    secondsRemaining += extensionSeconds;
    extensionsGranted += 1;
    extensionRequestedByMe = false;
    addSystemMessage('BOTH AGREED · +15:00');
  }

  void blockPartner() {
    partnerBlocked = true;
    notifyListeners();
  }

  void reportPartner(String category) {
    reportedCategory = category;
    notifyListeners();
  }

  void endConversation() {
    conversationEnded = true;
    notifyListeners();
  }

  void setFeeling(String feeling) {
    feelingAfter = feeling;
    notifyListeners();
  }

  void toggleHelpedBy(String option) {
    if (!helpedBy.add(option)) helpedBy.remove(option);
    notifyListeners();
  }

  /// The reflection is held in memory only so the screen can animate it
  /// away; it is cleared immediately afterwards and never sent anywhere.
  void holdReflection(String text) {
    privateReflection = text;
    notifyListeners();
  }

  void clearReflection() {
    privateReflection = null;
    notifyListeners();
  }
}
