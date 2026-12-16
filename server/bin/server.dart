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
        if (text.isEmpty) return;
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
