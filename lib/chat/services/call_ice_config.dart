import 'dart:convert';

/// ICE servers used by audio calls (WebRTC).
///
/// The defaults are free public STUN servers, which connect most calls on
/// ordinary home and mobile networks. Some school or carrier networks block
/// direct connections; those calls need a TURN relay. A TURN server can be
/// added at build time without code changes:
///
/// ```
/// flutter build apk --dart-define=WEBRTC_ICE_SERVERS='[
///   {"urls":"stun:stun.l.google.com:19302"},
///   {"urls":"turn:turn.example.org:3478","username":"u","credential":"p"}
/// ]'
/// ```
class CallIceConfig {
  static const String _fromBuild = String.fromEnvironment('WEBRTC_ICE_SERVERS');

  static const List<Map<String, dynamic>> defaultIceServers = [
    {'urls': 'stun:stun.l.google.com:19302'},
    {'urls': 'stun:stun1.l.google.com:19302'},
  ];

  /// The ICE servers configured for this build.
  static List<Map<String, dynamic>> get iceServers => parse(_fromBuild);

  /// Parses a JSON list of `{urls, username?, credential?}` entries. Anything
  /// empty or malformed falls back to [defaultIceServers] so calling keeps
  /// working.
  static List<Map<String, dynamic>> parse(String raw) {
    if (raw.trim().isEmpty) return defaultIceServers;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return defaultIceServers;
      final servers = <Map<String, dynamic>>[];
      for (final entry in decoded) {
        if (entry is! Map) continue;
        final urls = entry['urls'];
        final validUrls =
            (urls is String && urls.trim().isNotEmpty) ||
            (urls is List &&
                urls.isNotEmpty &&
                urls.every((url) => url is String && url.trim().isNotEmpty));
        if (!validUrls) continue;
        servers.add({
          'urls': urls,
          if (entry['username'] is String) 'username': entry['username'],
          if (entry['credential'] is String) 'credential': entry['credential'],
        });
      }
      return servers.isEmpty ? defaultIceServers : servers;
    } on FormatException {
      return defaultIceServers;
    }
  }
}
