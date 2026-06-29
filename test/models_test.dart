import 'package:flutter_test/flutter_test.dart';
import 'package:webrtc_project/domain/models/call_model.dart';
import 'package:webrtc_project/domain/models/user_model.dart';
import 'package:webrtc_project/domain/models/chat_message.dart';

void main() {
  group('Models Serialization Tests', () {
    test('UserModel serialization', () {
      final user = UserModel(
        userId: '123',
        username: 'alice',
        online: true,
        inCall: false,
      );

      final map = user.toFirestore();
      expect(map['displayName'], 'alice');
      expect(map['isOnline'], true);
      expect(map['inCall'], false);
    });

    test('CallModel serialization', () {
      final call = CallModel(
        callId: 'call_1',
        callerId: '123',
        callerName: 'alice',
        calleeId: '456',
        calleeName: 'bob',
        status: 'ringing',
        type: 'video',
      );

      final map = call.toFirestore();
      expect(map['callerId'], '123');
      expect(map['calleeName'], 'bob');
      expect(map['status'], 'ringing');
      expect(map['type'], 'video');
    });

    test('ChatMessage serialization', () {
      final msg = ChatMessage(
        id: 'msg_1',
        senderId: '123',
        senderName: 'alice',
        text: 'hello',
        timestamp: DateTime(2026, 1, 1),
      );

      final map = msg.toJson();
      expect(map['senderId'], '123');
      expect(map['text'], 'hello');

      final cloned = ChatMessage.fromJson(map, '456');
      expect(cloned.id, 'msg_1');
      expect(cloned.text, 'hello');
      expect(cloned.senderName, 'alice');
      expect(cloned.isMe, false);

      final clonedMe = ChatMessage.fromJson(map, '123');
      expect(clonedMe.isMe, true);
    });
  });
}
