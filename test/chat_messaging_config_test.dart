import 'package:flutter_test/flutter_test.dart';
import 'package:opalmer_education/chat/models/chat_role.dart';
import 'package:opalmer_education/chat/services/call_ice_config.dart';

void main() {
  test('students can start a conversation, offered as "Message a Teacher"', () {
    expect(ChatRole.student.canComposeNewChat, isTrue);
    expect(ChatRole.student.composeTitle, 'Message a Teacher');
    expect(ChatRole.student.accessDeniedLabel, contains('your own teachers'));
    expect(ChatRole.student.frequentSectionLabel, 'My Teachers');
    expect(ChatRole.teacher.composeTitle, 'Send To');
    expect(ChatRole.parent.canComposeNewChat, isTrue);
  });

  group('call ICE servers', () {
    test('default to the public STUN servers', () {
      expect(CallIceConfig.parse(''), CallIceConfig.defaultIceServers);
      expect(CallIceConfig.iceServers, CallIceConfig.defaultIceServers);
    });

    test('accept a TURN server from the build config', () {
      final servers = CallIceConfig.parse(
        '[{"urls":"stun:stun.example.org:3478"},'
        '{"urls":["turn:turn.example.org:3478"],"username":"u","credential":"p"}]',
      );
      expect(servers, hasLength(2));
      expect(servers[1]['urls'], ['turn:turn.example.org:3478']);
      expect(servers[1]['username'], 'u');
      expect(servers[1]['credential'], 'p');
    });

    test('fall back to defaults on malformed input', () {
      for (final raw in ['not json', '{}', '[]', '[{"urls":""}]', '[1,2]']) {
        expect(
          CallIceConfig.parse(raw),
          CallIceConfig.defaultIceServers,
          reason: raw,
        );
      }
    });
  });
}
