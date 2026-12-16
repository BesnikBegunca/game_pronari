import 'dart:async';

import 'package:pronari_engine/pronari_engine.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

import '../config.dart';
import 'connection.dart';

/// Lidhja me serverin online përmes WebSocket. Rilidhet vetë nëse bie interneti.
class OnlineConnection extends GameConnection {
  WebSocketChannel? _ws;
  StreamSubscription? _sub;
  int _retries = 0;
  Timer? _retryTimer;
  final Completer<void> _welcome = Completer<void>();

  OnlineConnection._(super.myId, super.myName);

  @override
  ConnectionKind get kind => ConnectionKind.online;

  /// Krijon dhomë të re. Kthehet kur serveri e konfirmon.
  static Future<OnlineConnection> create(String myId, String name) async {
    final c = OnlineConnection._(myId, name);
    c._open({'t': 'create', 'playerId': myId, 'name': name});
    await c._waitWelcome();
    return c;
  }

  /// Hyn në dhomë me kod.
  static Future<OnlineConnection> join(String myId, String name, String code) async {
    final c = OnlineConnection._(myId, name);
    c.roomCode = code;
    c._open({'t': 'join', 'playerId': myId, 'name': name, 'room': code});
    await c._waitWelcome();
    return c;
  }

  Future<void> _waitWelcome() async {
    String? firstError;
    final sub = errors.listen((e) => firstError ??= e);
    try {
      await _welcome.future.timeout(const Duration(seconds: 12));
    } on TimeoutException {
      close();
      throw Exception(firstError ?? 'Serveri nuk u përgjigj. Kontrollo internetin.');
    } catch (e) {
      close();
      rethrow;
    } finally {
      await sub.cancel();
    }
  }

  void _open(Map<String, dynamic> hello) {
    status = 'Po lidhet…';
    notifyListeners();
    try {
      _ws = WebSocketChannel.connect(Uri.parse(serverUrl));
    } catch (e) {
      _failed('$e');
      return;
    }
    _sub = _ws!.stream.listen(
      _onMessage,
      onDone: () => _onDisconnect(),
      onError: (Object e) => _onDisconnect(),
    );
    _ws!.sink.add(Msg.encode(hello));
  }

  void _onMessage(dynamic raw) {
    final m = Msg.decode(raw);
    if (m == null) return;
    switch (m['t']) {
      case 'welcome':
        roomCode = m['room'] as String;
        connected = true;
        status = null;
        _retries = 0;
        if (!_welcome.isCompleted) _welcome.complete();
        notifyListeners();
      case 'state':
        setState(GameState.fromJson((m['state'] as Map).cast<String, dynamic>()));
      case 'error':
        {
          final msg = m['message'] as String;
          addError(msg);
          if (!_welcome.isCompleted) _welcome.completeError(Exception(msg));
        }
      case 'chat':
        addChat(m['name'] as String, m['text'] as String);
    }
  }

  void _failed(String why) {
    if (!_welcome.isCompleted) _welcome.completeError(Exception('S\'u lidh me serverin.'));
  }

  void _onDisconnect() {
    if (isClosed) return;
    connected = false;
    if (!_welcome.isCompleted) {
      _failed('mbyllur');
      return;
    }
    status = 'U shkëpute. Po rilidhet…';
    notifyListeners();
    _retryTimer?.cancel();
    final delay = Duration(seconds: (1 << _retries.clamp(0, 4)));
    _retries++;
    _retryTimer = Timer(delay, () {
      if (isClosed || roomCode == null) return;
      _sub?.cancel();
      _open({'t': 'join', 'playerId': myId, 'name': myName, 'room': roomCode});
    });
  }

  @override
  void send(Map<String, dynamic> action) {
    if (!connected) {
      addError('Nuk je i lidhur.');
      return;
    }
    _ws?.sink.add(Msg.encode({'t': 'action', 'action': action}));
  }

  @override
  void sendChat(String text) => _ws?.sink.add(Msg.encode({'t': 'chat', 'text': text}));

  @override
  void close() {
    _retryTimer?.cancel();
    _sub?.cancel();
    _ws?.sink.close();
    super.close();
  }
}
