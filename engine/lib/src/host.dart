import 'dart:async';

import 'bot.dart';
import 'engine.dart';
import 'models.dart';

/// Host-i i një loje: mban motorin, zbaton veprimet, luan për botët,
/// mban kohëmatësin e radhës dhe njofton kur ndryshon gjendja.
/// E përdor edhe serveri online, edhe telefoni host në lojën pa internet.
class GameHost {
  final Game game;
  final void Function(GameState state) onState;
  final void Function(String playerId, String message)? onError;
  final Duration botDelay;

  Timer? _botTimer;
  Timer? _turnTimer;
  Timer? _clockTimer;
  int _timerVersion = -1;
  bool _disposed = false;

  GameHost({
    required String hostId,
    required String hostName,
    required this.onState,
    this.onError,
    this.botDelay = const Duration(milliseconds: 900),
  }) : game = Game.create(hostId: hostId, hostName: hostName) {
    _clockTimer = Timer.periodic(const Duration(seconds: 15), (_) => _checkTimeLimit());
  }

  GameState get state => game.state;

  /// Zbaton një veprim nga lojtari [by]. Gabimet i kthehen vetëm atij.
  void handle(String by, Map<String, dynamic> action) {
    if (_disposed) return;
    try {
      game.apply(by, action);
    } on GameError catch (e) {
      onError?.call(by, e.message);
      return;
    } catch (e) {
      onError?.call(by, 'Gabim: $e');
      return;
    }
    _changed();
  }

  void setConnected(String playerId, bool connected) {
    final p = state.playerById(playerId);
    if (p == null) return;
    if (!connected) {
      handle(playerId, {'type': 'leave'});
    } else if (!p.connected) {
      handle(playerId, {'type': 'join', 'name': p.name});
    }
  }

  void _changed() {
    onState(state);
    _scheduleBots();
    _scheduleTurnTimer();
  }

  void _scheduleBots() {
    _botTimer?.cancel();
    if (state.phase != Phase.playing) return;
    final toAct = playersToAct(state);
    final auto = toAct.where((id) {
      final p = state.playerById(id);
      return p != null && (p.isBot || !p.connected);
    }).toList();
    if (auto.isEmpty) return;
    final version = state.version;
    final p = state.playerById(auto.first)!;
    final delay = p.isBot ? botDelay : const Duration(seconds: 4);
    _botTimer = Timer(delay, () {
      if (_disposed || state.version != version) return;
      final action = decideAction(game, p.id, cautious: !p.isBot);
      if (action != null) handle(p.id, action);
    });
  }

  void _scheduleTurnTimer() {
    final secs = state.settings.turnSeconds;
    if (state.phase != Phase.playing || secs <= 0) {
      _turnTimer?.cancel();
      return;
    }
    // Rinis kohëmatësin vetëm kur ndryshon radha ose hapi.
    final key = state.current * 100 + state.stage.index;
    if (key == _timerVersion && _turnTimer != null && _turnTimer!.isActive) return;
    _timerVersion = key;
    _turnTimer?.cancel();
    final version = state.version;
    _turnTimer = Timer(Duration(seconds: secs), () {
      if (_disposed || state.phase != Phase.playing) return;
      if (state.version == version || state.current * 100 + state.stage.index == key) {
        for (final id in List.of(playersToAct(state))) {
          if (!playersToAct(state).contains(id)) continue;
          final p = state.playerById(id);
          if (p == null || p.isBot) continue;
          final action = decideAction(game, id, cautious: true);
          if (action != null) handle(id, action);
        }
        _timerVersion = -1;
        _scheduleTurnTimer();
      }
    });
  }

  void _checkTimeLimit() {
    final mins = state.settings.timeLimitMinutes;
    if (state.phase != Phase.playing || mins <= 0) return;
    if (game.now() - state.startedAt >= mins * 60000) {
      handle(state.hostId, {'type': 'endByTime'});
    }
  }

  void dispose() {
    _disposed = true;
    _botTimer?.cancel();
    _turnTimer?.cancel();
    _clockTimer?.cancel();
  }
}
