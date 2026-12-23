import 'package:flutter_test/flutter_test.dart';
import 'package:melo/core/mock/mock_data.dart';
import 'package:melo/core/state/session_state.dart';

void main() {
  group('anonymous identity', () {
    test('matches the spec shape (e.g. Moon_4821, BlueCloud_731)', () {
      final shape = RegExp(r'^[A-Za-z]+_\d{3,4}$');
      for (var i = 0; i < 300; i++) {
        final id = MockData.generateIdentity();
        expect(shape.hasMatch(id), isTrue, reason: id);
      }
    });
  });

  group('timer + mutual extension', () {
    test('a session starts at 15 minutes', () {
      final s = SessionState();
      expect(s.secondsRemaining, 15 * 60);
      expect(s.canExtend, isTrue);
    });

    test('each approved extension adds 15 minutes', () {
      final s = SessionState();
      s.secondsRemaining = 100;
      s.grantExtension();
      expect(s.secondsRemaining, 100 + 15 * 60);
      expect(s.extensionsGranted, 1);
    });

    test('total length is capped at 60 minutes (three extensions)', () {
      final s = SessionState();
      s.grantExtension();
      s.grantExtension();
      expect(s.canExtend, isTrue);
      s.grantExtension();
      expect(s.canExtend, isFalse);
      expect(
        SessionState.sessionSecondsInitial + s.extensionsGranted * SessionState.extensionSeconds,
        SessionState.maxSeconds,
      );
    });

    test('granting an extension clears the pending request and posts BOTH AGREED', () {
      final s = SessionState();
      s.requestExtension();
      expect(s.extensionRequestedByMe, isTrue);
      s.grantExtension();
      expect(s.extensionRequestedByMe, isFalse);
      expect(s.messages.last.sender, MessageSender.system);
      expect(s.messages.last.text, contains('BOTH AGREED'));
    });

    test('ticking never goes below zero', () {
      final s = SessionState();
      s.secondsRemaining = 1;
      s.tickSecond();
      s.tickSecond();
      expect(s.secondsRemaining, 0);
    });
  });

  group('preferences', () {
    test('topics are capped at three', () {
      final s = SessionState();
      for (final id in ['emotions', 'family', 'confidence', 'growth']) {
        s.toggleTopic(id);
      }
      expect(s.topicIds.length, 3);
      expect(s.topicIds.contains('growth'), isFalse);
    });

    test('a topic can be deselected to make room', () {
      final s = SessionState();
      for (final id in ['emotions', 'family', 'confidence']) {
        s.toggleTopic(id);
      }
      s.toggleTopic('family');
      s.toggleTopic('growth');
      expect(s.topicIds, {'emotions', 'confidence', 'growth'});
    });
  });

  group('new session reset', () {
    test('startNewSession clears conversation state but keeps identity + settings', () {
      final s = SessionState();
      s.generateMyIdentity();
      final identity = s.myIdentity;
      s.toggleReduceMotion();
      s.setIntention('vent');
      s.setDepth('deep');
      s.matchWithPartner();
      s.sendMyMessage('hello');
      s.blockPartner();
      s.reportPartner('Spam');
      s.setFeeling('better');
      s.toggleHelpedBy('Being heard');
      s.holdReflection('leave this behind');
      s.endConversation();

      s.startNewSession();

      expect(s.myIdentity, identity);
      expect(s.reduceMotion, isTrue);
      expect(s.intentionId, isNull);
      expect(s.depthId, isNull);
      expect(s.partnerIdentity, isNull);
      expect(s.messages, isEmpty);
      expect(s.partnerBlocked, isFalse);
      expect(s.reportedCategory, isNull);
      expect(s.feelingAfter, isNull);
      expect(s.helpedBy, isEmpty);
      expect(s.privateReflection, isNull);
      expect(s.conversationEnded, isFalse);
      expect(s.secondsRemaining, SessionState.sessionSecondsInitial);
    });
  });

  group('private reflection', () {
    test('is held only until cleared', () {
      final s = SessionState();
      s.holdReflection('something private');
      expect(s.privateReflection, 'something private');
      s.clearReflection();
      expect(s.privateReflection, isNull);
    });
  });
}
