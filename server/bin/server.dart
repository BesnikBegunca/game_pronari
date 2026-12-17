import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'package:pronari_engine/pronari_engine.dart';
import 'package:shelf/shelf.dart';
import 'package:shelf/shelf_io.dart' as io;
import 'package:shelf_web_socket/shelf_web_socket.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

/// Serveri online: çdo dhomë ka një kod 6-shifror dhe një GameHost.
/// Gjendja e lojës mbahet vetëm këtu, kështu askush s'mund të mashtrojë me zarat.

final _rooms = <String, Room>{};
final _rng = Random.secure();

class Room {
  final String code;
  late final GameHost host;
  final sockets = <String, WebSocketChannel>{};
  DateTime lastActivity = DateTime.now();

  Room(this.code, String hostId, String hostName) {
    host = GameHost(
      hostId: hostId,
      hostName: hostName,
      onState: (s) => broadcast(Msg.state(s.toJson())),
      onError: (id, m) => sendTo(id, Msg.error(m)),
    );
  }

  void broadcast(Map<String, dynamic> msg) {
    lastActivity = DateTime.now();
    final text = Msg.encode(msg);
    for (final ws in sockets.values) {
      ws.sink.add(text);
    }
  }

  void sendTo(String id, Map<String, dynamic> msg) => sockets[id]?.sink.add(Msg.encode(msg));
}

String _newCode() {
  while (true) {
    final c = (100000 + _rng.nextInt(900000)).toString();
    if (!_rooms.containsKey(c)) return c;
  }
}

void _onConnection(WebSocketChannel ws, String? protocol) {
  Room? room;
  String? playerId;

  void send(Map<String, dynamic> m) => ws.sink.add(Msg.encode(m));

  ws.stream.listen(
    (raw) {
      final m = Msg.decode(raw);
      if (m == null) return;
      final t = m['t'];
      if (t == 'create' || t == 'join') {
        final id = (m['playerId'] as String?)?.trim() ?? '';
        final name = (m['name'] as String?)?.trim() ?? 'Lojtar';
        if (id.isEmpty || id.length > 64) return send(Msg.error('Id e pavlefshme.'));
        if (t == 'create') {
          final r = Room(_newCode(), id, name);
          _rooms[r.code] = r;
          room = r;
        } else {
          final r = _rooms[(m['room'] as String? ?? '').trim()];
          if (r == null) return send(Msg.error('Dhoma nuk u gjet. Kontrollo kodin.'));
          final existing = r.host.state.playerById(id);
          if (existing == null) {
            try {
              r.host.game.apply(id, {'type': 'join', 'name': name});
            } on GameError catch (e) {
              return send(Msg.error(e.message));
            }
          }
          room = r;
        }
        playerId = id;
        room!.sockets[id]?.sink.close();
        room!.sockets[id] = ws;
        send(Msg.welcome(id, room!.code));
        room!.host.setConnected(id, true);
        room!.broadcast(Msg.state(room!.host.state.toJson()));
        return;
      }
      final r = room, id = playerId;
      if (r == null || id == null) return send(Msg.error('Hyr në një dhomë më parë.'));
      r.lastActivity = DateTime.now();
      if (t == 'action') {
        final action = (m['action'] as Map?)?.cast<String, dynamic>();
        if (action != null) r.host.handle(id, action);
      } else if (t == 'chat') {
        final text = (m['text'] as String? ?? '').trim();
        if (!quickPhrases.contains(text)) return;
        final name = r.host.state.playerById(id)?.name ?? '?';
        r.broadcast(Msg.chat(id, name, text.length > 200 ? text.substring(0, 200) : text));
      }
    },
    onDone: () {
      final r = room, id = playerId;
      if (r != null && id != null && identical(r.sockets[id], ws)) {
        r.sockets.remove(id);
        r.host.setConnected(id, false);
      }
    },
    onError: (_) {},
  );
}

Future<void> main() async {
  final port = int.tryParse(Platform.environment['PORT'] ?? '') ?? 8080;
  final ws = webSocketHandler(_onConnection, pingInterval: const Duration(seconds: 20));

  final handler = const Pipeline().addMiddleware(logRequests()).addHandler((Request req) {
    if (req.url.path == 'ws') return ws(req);
    if (req.url.path.isEmpty) {
      return Response.ok('Pronari server OK · ${_rooms.length} dhoma');
    }
    if (req.url.path == 'privacy') {
      return Response.ok(_privacyHtml, headers: {'content-type': 'text/html; charset=utf-8'});
    }
    if (req.url.path == 'support') {
      return Response.ok(_supportHtml, headers: {'content-type': 'text/html; charset=utf-8'});
    }
    return Response.notFound('Nuk u gjet');
  });

  // Pastrimi i dhomave të vjetra.
  Timer.periodic(const Duration(minutes: 5), (_) {
    final now = DateTime.now();
    _rooms.removeWhere((code, r) {
      final idle = now.difference(r.lastActivity);
      final dead = (r.sockets.isEmpty && idle > const Duration(minutes: 30)) || idle > const Duration(hours: 6);
      if (dead) r.host.dispose();
      return dead;
    });
  });

  final server = await io.serve(handler, InternetAddress.anyIPv4, port);
  print('Pronari server në portin ${server.port}');
}

const _style = '<meta name="viewport" content="width=device-width, initial-scale=1">'
    '<style>body{font-family:-apple-system,Helvetica,Arial,sans-serif;max-width:720px;margin:40px auto;padding:0 20px;'
    'line-height:1.6;color:#141B24}h1{margin-bottom:4px}h2{margin-top:28px}small{color:#5B6878}</style>';

const _privacyHtml = '''<!doctype html><html lang="sq"><head><meta charset="utf-8"><title>Pronari – Politika e privatësisë</title>$_style</head><body>
<h1>Pronari – Politika e privatësisë</h1><small>Përditësuar më 16 dhjetor 2026</small>
<p>Pronari është një lojë me prona për shokë. Ne mbledhim sa më pak të dhëna të jetë e mundur.</p>
<h2>Çfarë të dhënash përdor loja</h2>
<ul>
<li><b>Emri i lojtarit</b> që e shkruan vetë në app. U shfaqet lojtarëve të tjerë në të njëjtën lojë.</li>
<li><b>Një id e rastësishme</b> e krijuar në telefonin tënd, që të mund të rilidhesh në lojë nëse të bie interneti.</li>
<li><b>Mesazhet e chat-it</b> brenda lojës, që u dërgohen vetëm lojtarëve të asaj loje.</li>
</ul>
<p>Gjatë lojës online këto të dhëna mbahen përkohësisht në memorien e serverit dhe fshihen kur dhoma mbyllet
(më së voni pas disa orësh). Nuk ruhen në databazë, nuk shiten dhe nuk u jepen palëve të treta.
Loja nuk përdor reklama, analitikë apo gjurmim.</p>
<h2>Loja pa internet</h2>
<p>Për lojën pa internet app-i përdor Bluetooth-in dhe rrjetin lokal (Multipeer Connectivity të Apple)
vetëm për t'u lidhur me telefonat e shokëve afër. Asgjë nuk dërgohet në internet.</p>
<h2>Fëmijët</h2>
<p>Loja nuk mbledh me dije të dhëna personale nga fëmijët.</p>
<h2>Kontakti</h2>
<p>Për pyetje: <a href="mailto:bb51184@ubt-uni.net">bb51184@ubt-uni.net</a></p>
</body></html>''';

const _supportHtml = '''<!doctype html><html lang="sq"><head><meta charset="utf-8"><title>Pronari – Ndihma</title>$_style</head><body>
<h1>Pronari – Ndihma</h1>
<h2>Si të luaj me shokët?</h2>
<p><b>Online:</b> njëri shtyp “Krijo dhomë online” dhe u dërgon shokëve kodin 6-shifror. Të tjerët shtypin “Hyr me kod”.</p>
<p><b>Pa internet:</b> njëri shtyp “Pa internet → Krijo lojën”, të tjerët “Bashkohu”. Mbani Bluetooth dhe Wi-Fi të ndezur.</p>
<h2>Më ra interneti</h2>
<p>Hap sërish app-in dhe hyr me të njëjtin kod: vazhdon aty ku e le. Deri atëherë luan një bot për ty.</p>
<h2>Kontakti</h2>
<p>Shkruaj në <a href="mailto:bb51184@ubt-uni.net">bb51184@ubt-uni.net</a></p>
</body></html>''';
