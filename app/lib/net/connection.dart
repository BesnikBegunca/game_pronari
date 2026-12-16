import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:pronari_engine/pronari_engine.dart';

class ChatLine {
  final String name;
  final String text;
  ChatLine(this.name, this.text);
}

enum ConnectionKind { online, nearbyHost, nearbyClient, local }

/// Lidhja e app-it me lojën, pavarësisht nga mënyra (online, Bluetooth, botë).
abstract class GameConnection extends ChangeNotifier {
  final String myId;
  final String myName;
  GameConnection(this.myId, this.myName);

  ConnectionKind get kind;
  GameState? state;
  String? roomCode;
  bool connected = false;
  String? status;
  final chat = <ChatLine>[];
  final _errors = StreamController<String>.broadcast();
  Stream<String> get errors => _errors.stream;

  /// Llogaritjet ndihmëse (qira, ndërtim) bëhen me një kopje lokale të motorit.
  Game? get helper => state == null ? null : Game(state!);

  bool get isHost => state?.hostId == myId;
  Player? get me => state?.playerById(myId);

  void send(Map<String, dynamic> action);
  void sendChat(String text);

  @protected
  void setState(GameState s) {
    state = s;
    notifyListeners();
  }

  @protected
  void addError(String message) {
    if (!_errors.isClosed) _errors.add(message);
  }

  @protected
  void addChat(String name, String text) {
    chat.add(ChatLine(name, text));
    if (chat.length > 100) chat.removeAt(0);
    notifyListeners();
  }

  bool _closed = false;
  bool get isClosed => _closed;

  @override
  void notifyListeners() {
    if (!_closed) super.notifyListeners();
  }

  void close() {
    if (_closed) return;
    _closed = true;
    _errors.close();
    dispose();
  }
}

/// Loja zhvillohet brenda këtij telefoni (me botë, ose si host i lojës pa internet).
class LocalConnection extends GameConnection {
  late final GameHost host;

  LocalConnection(super.myId, super.myName) {
    host = GameHost(
      hostId: myId,
      hostName: myName,
      onState: onHostState,
      onError: onHostError,
    );
    connected = true;
    state = GameState.fromJson(host.state.toJson());
  }

  @override
  ConnectionKind get kind => ConnectionKind.local;

  @protected
  void onHostState(GameState s) {
    // Kopje e re që UI të mos lexojë gjendje gjysmë të ndryshuar.
    setState(GameState.fromJson(s.toJson()));
  }

  @protected
  void onHostError(String playerId, String message) {
    if (playerId == myId) addError(message);
  }

  @override
  void send(Map<String, dynamic> action) => host.handle(myId, action);

  @override
  void sendChat(String text) => addChat(myName, text);

  @override
  void close() {
    host.dispose();
    super.close();
  }
}
