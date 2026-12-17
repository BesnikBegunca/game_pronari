import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter_nearby_connections_plus/flutter_nearby_connections_plus.dart' as nc;
import 'package:pronari_engine/pronari_engine.dart';

import '../config.dart';
import 'connection.dart';

/// Emri që shohin të tjerët në Multipeer. Në iOS ky emër është edhe id-ja e pajisjes,
/// prandaj i shtojmë një prapashtesë që të jetë unik.
String _deviceName(String role, String name) {
  final clean = name.replaceAll('|', ' ').trim();
  final tag = Random().nextInt(0xFFFF).toRadixString(16).padLeft(4, '0');
  final short = clean.length > 20 ? clean.substring(0, 20) : clean;
  return '$role|$short|$tag';
}

/// Host-i i lojës pa internet: loja zhvillohet në këtë telefon,
/// shokët lidhen me Bluetooth / Wi-Fi direkt dhe marrin gjendjen pas çdo veprimi.
class NearbyHostConnection extends LocalConnection {
  final nc.NearbyService _service = nc.NearbyService();
  StreamSubscription? _stateSub, _dataSub;
  final Map<String, String> _deviceOfPlayer = {}; // playerId -> deviceId
  final Set<String> _connectedDevices = {};
  late final String deviceName;

  NearbyHostConnection(super.myId, super.myName) {
    deviceName = _deviceName('PRONARI', myName);
    roomCode = null;
    status = 'Po pret shokët…';
    _start();
  }

  @override
  ConnectionKind get kind => ConnectionKind.nearbyHost;

  Future<void> _start() async {
    await _service.init(
      serviceType: nearbyServiceType,
      deviceName: deviceName,
      strategy: nc.Strategy.P2P_STAR,
      callback: (bool running) async {
        if (running) {
          await _service.stopAdvertisingPeer();
          await Future.delayed(const Duration(milliseconds: 300));
          await _service.startAdvertisingPeer();
        }
      },
    );
    _stateSub = _service.stateChangedSubscription(callback: (List<nc.Device> devices) {
      final now = {for (final d in devices) if (d.state == nc.SessionState.connected) d.deviceId};
      final lost = _connectedDevices.difference(now);
      _connectedDevices
        ..clear()
        ..addAll(now);
      for (final dev in lost) {
        final pid = _deviceOfPlayer.entries.where((e) => e.value == dev).map((e) => e.key).firstOrNull;
        if (pid != null) host.setConnected(pid, false);
      }
      notifyListeners();
    });
    _dataSub = _service.dataReceivedSubscription(callback: (dynamic data) => _onData(data));
  }

  void _onData(dynamic data) {
    final raw = data is Map ? data['message'] : data;
    final m = Msg.decode(raw is String ? raw : jsonEncode(raw));
    if (m == null) return;
    final from = m['from'] as String?;
    final device = (m['device'] as String?) ?? (data is Map ? data['senderDeviceId'] as String? : null);
    if (from == null || device == null) return;
    switch (m['t']) {
      case 'join':
        {
          _deviceOfPlayer[from] = device;
          final exists = host.state.playerById(from) != null;
          if (exists) {
            host.setConnected(from, true);
          } else {
            host.handle(from, {'type': 'join', 'name': m['name'] ?? 'Lojtar'});
          }
          _sendTo(device, Msg.welcome(from, 'nearby'));
          _sendTo(device, Msg.state(host.state.toJson()));
        }
      case 'action':
        {
          final action = (m['action'] as Map?)?.cast<String, dynamic>();
          if (action != null) host.handle(from, action);
        }
      case 'chat':
        {
          final name = host.state.playerById(from)?.name ?? '?';
          final text = '${m['text'] ?? ''}';
          if (!quickPhrases.contains(text)) return;
          addChat(name, text);
          _broadcast(Msg.chat(from, name, text));
        }
    }
  }

  void _sendTo(String deviceId, Map<String, dynamic> msg) {
    _service.sendMessage(deviceId, Msg.encode(msg));
  }

  void _broadcast(Map<String, dynamic> msg) {
    final text = Msg.encode(msg);
    for (final d in _deviceOfPlayer.values.toSet()) {
      if (_connectedDevices.contains(d)) _service.sendMessage(d, text);
    }
  }

  int get connectedCount => _connectedDevices.length;

  @override
  void onHostState(GameState s) {
    super.onHostState(s);
    _broadcast(Msg.state(s.toJson()));
  }

  @override
  void onHostError(String playerId, String message) {
    super.onHostError(playerId, message);
    final d = _deviceOfPlayer[playerId];
    if (d != null && playerId != myId) _sendTo(d, Msg.error(message));
  }

  @override
  void sendChat(String text) {
    addChat(myName, text);
    _broadcast(Msg.chat(myId, myName, text));
  }

  @override
  void close() {
    _stateSub?.cancel();
    _dataSub?.cancel();
    _service.stopAdvertisingPeer();
    for (final d in _connectedDevices) {
      _service.disconnectPeer(deviceID: d);
    }
    super.close();
  }
}

class NearbyHostInfo {
  final String deviceId;
  final String hostName;
  final nc.SessionState state;
  NearbyHostInfo(this.deviceId, this.hostName, this.state);
}

/// Lojtari që hyn në lojën pa internet të dikujt tjetër.
class NearbyClientConnection extends GameConnection {
  final nc.NearbyService _service = nc.NearbyService();
  StreamSubscription? _stateSub, _dataSub;
  late final String deviceName;
  List<NearbyHostInfo> hosts = [];
  String? _hostDevice;
  bool _joinSent = false;

  NearbyClientConnection(super.myId, super.myName) {
    deviceName = _deviceName('LOJTAR', myName);
    status = 'Po kërkon lojëra afër…';
    _start();
  }

  @override
  ConnectionKind get kind => ConnectionKind.nearbyClient;

  Future<void> _start() async {
    await _service.init(
      serviceType: nearbyServiceType,
      deviceName: deviceName,
      strategy: nc.Strategy.P2P_STAR,
      callback: (bool running) async {
        if (running) {
          await _service.stopBrowsingForPeers();
          await Future.delayed(const Duration(milliseconds: 300));
          await _service.startBrowsingForPeers();
        }
      },
    );
    _stateSub = _service.stateChangedSubscription(callback: (List<nc.Device> devices) {
      hosts = [
        for (final d in devices)
          if (d.deviceName.startsWith('PRONARI|'))
            NearbyHostInfo(d.deviceId, d.deviceName.split('|').elementAtOrNull(1) ?? d.deviceName, d.state)
      ];
      final hd = _hostDevice;
      if (hd != null) {
        final h = hosts.where((x) => x.deviceId == hd).firstOrNull;
        final isConnected = h?.state == nc.SessionState.connected;
        if (isConnected && !_joinSent) {
          _joinSent = true;
          _sendRaw({'t': 'join', 'name': myName});
        }
        if (!isConnected && connected) {
          connected = false;
          status = 'U shkëpute nga host-i. Po rilidhet…';
          _joinSent = false;
          _service.invitePeer(deviceID: hd, deviceName: h?.hostName ?? '');
        }
      }
      notifyListeners();
    });
    _dataSub = _service.dataReceivedSubscription(callback: (dynamic data) {
      final raw = data is Map ? data['message'] : data;
      final m = Msg.decode(raw is String ? raw : jsonEncode(raw));
      if (m == null) return;
      switch (m['t']) {
        case 'welcome':
          connected = true;
          status = null;
          roomCode = 'nearby';
          notifyListeners();
        case 'state':
          connected = true;
          setState(GameState.fromJson((m['state'] as Map).cast<String, dynamic>()));
        case 'error':
          addError(m['message'] as String);
        case 'chat':
          addChat(m['name'] as String, m['text'] as String);
      }
    });
  }

  /// Lidhu me host-in e zgjedhur.
  void connectTo(NearbyHostInfo h) {
    _hostDevice = h.deviceId;
    _joinSent = false;
    status = 'Po lidhet me ${h.hostName}…';
    notifyListeners();
    if (h.state == nc.SessionState.connected) {
      _joinSent = true;
      _sendRaw({'t': 'join', 'name': myName});
    } else {
      _service.invitePeer(deviceID: h.deviceId, deviceName: h.hostName);
    }
  }

  void _sendRaw(Map<String, dynamic> m) {
    final hd = _hostDevice;
    if (hd == null) return;
    _service.sendMessage(hd, Msg.encode({...m, 'from': myId, 'device': deviceName}));
  }

  @override
  void send(Map<String, dynamic> action) => _sendRaw({'t': 'action', 'action': action});

  @override
  void sendChat(String text) => _sendRaw({'t': 'chat', 'text': text});

  @override
  void close() {
    _stateSub?.cancel();
    _dataSub?.cancel();
    _service.stopBrowsingForPeers();
    final hd = _hostDevice;
    if (hd != null) _service.disconnectPeer(deviceID: hd);
    super.close();
  }
}
