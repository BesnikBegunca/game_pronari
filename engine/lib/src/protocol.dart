import 'dart:convert';

/// Mesazhet që shkëmbejnë app-i dhe host-i (serveri ose telefoni host).
///
/// Klienti → host:
///   {'t':'create', 'name', 'playerId'}            (vetëm online: krijo dhomë)
///   {'t':'join',   'room', 'name', 'playerId'}    (online: hyr me kod; nearby: përshëndetje)
///   {'t':'action', 'action': {...}}
///   {'t':'chat',   'text'}
///
/// Host → klienti:
///   {'t':'welcome', 'playerId', 'room'}
///   {'t':'state',   'state': {...}}
///   {'t':'error',   'message'}
///   {'t':'chat',    'from', 'name', 'text'}
/// Chat-i lejon vetëm këto fraza të gatshme (pa tekst të lirë mes përdoruesve).
const List<String> quickPhrases = [
  'Përshëndetje! 👋',
  'Fat të mbarë! 🍀',
  'Bravo! 👏',
  'Hajde, hidh zarat! 🎲',
  'Ma shit këtë pronë? 🏠',
  'Jo, s\'e shes! 😄',
  'Oh jo… 😅',
  'Lojë e mirë! 🤝',
];

class Msg {
  static String encode(Map<String, dynamic> m) => jsonEncode(m);

  static Map<String, dynamic>? decode(Object? raw) {
    try {
      final s = raw is String ? raw : utf8.decode(raw as List<int>);
      final v = jsonDecode(s);
      return v is Map ? v.cast<String, dynamic>() : null;
    } catch (_) {
      return null;
    }
  }

  static Map<String, dynamic> welcome(String playerId, String room) => {'t': 'welcome', 'playerId': playerId, 'room': room};
  static Map<String, dynamic> state(Map<String, dynamic> s) => {'t': 'state', 'state': s};
  static Map<String, dynamic> error(String message) => {'t': 'error', 'message': message};
  static Map<String, dynamic> chat(String from, String name, String text) => {'t': 'chat', 'from': from, 'name': name, 'text': text};
}
