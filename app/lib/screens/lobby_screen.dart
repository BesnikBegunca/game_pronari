import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:pronari_engine/pronari_engine.dart';

import '../net/connection.dart';
import '../net/nearby_connection.dart';
import '../theme.dart';
import 'game_screen.dart';

class LobbyScreen extends StatefulWidget {
  final GameConnection connection;
  const LobbyScreen({super.key, required this.connection});

  @override
  State<LobbyScreen> createState() => _LobbyScreenState();
}

class _LobbyScreenState extends State<LobbyScreen> {
  GameConnection get c => widget.connection;
  StreamSubscription<String>? _errSub;
  bool _inGame = false;

  @override
  void initState() {
    super.initState();
    c.addListener(_changed);
    _errSub = c.errors.listen((e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e)));
    });
    WidgetsBinding.instance.addPostFrameCallback((_) => _changed());
  }

  @override
  void dispose() {
    c.removeListener(_changed);
    _errSub?.cancel();
    super.dispose();
  }

  Future<void> _changed() async {
    if (!mounted) return;
    final s = c.state;
    if (s != null && s.phase != Phase.lobby && !_inGame) {
      _inGame = true;
      await Navigator.of(context).push(MaterialPageRoute(builder: (_) => GameScreen(connection: c)));
      if (mounted) Navigator.of(context).pop();
      return;
    }
    if (s != null && s.playerById(c.myId) == null && s.phase == Phase.lobby) {
      // Host-i të largoi nga dhoma.
      Navigator.of(context).pop();
      return;
    }
    setState(() {});
  }

  void _updateSettings(void Function(GameSettings s) edit) {
    final s = GameSettings.fromJson(c.state!.settings.toJson());
    edit(s);
    c.send({'type': 'settings', 'settings': s.toJson()});
  }

  @override
  Widget build(BuildContext context) {
    final s = c.state;
    final isHost = c.isHost;
    return Scaffold(
      appBar: AppBar(title: const Text('Dhoma e pritjes')),
      body: s == null
          ? Center(child: Text(c.status ?? 'Po lidhet…', style: const TextStyle(color: AppColors.muted)))
          : SafeArea(
              child: Column(
                children: [
                  Expanded(
                    child: ListView(
                      padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
                      children: [
                        _header(),
                        if (c.status != null)
                          Padding(
                            padding: const EdgeInsets.only(top: 10),
                            child: Text(c.status!, style: const TextStyle(color: AppColors.gold)),
                          ),
                        const SizedBox(height: 18),
                        Row(children: [
                          const Text('LOJTARËT', style: TextStyle(color: AppColors.muted, fontWeight: FontWeight.w700, fontSize: 13)),
                          const Spacer(),
                          Text('${s.players.length} / 6', style: const TextStyle(color: AppColors.muted, fontSize: 13)),
                        ]),
                        const SizedBox(height: 8),
                        for (final p in s.players) _playerRow(p, isHost && p.id != s.hostId),
                        if (isHost && s.players.length < 6)
                          Padding(
                            padding: const EdgeInsets.only(top: 4),
                            child: OutlinedButton.icon(
                              onPressed: () => c.send({'type': 'addBot'}),
                              icon: const Icon(Icons.smart_toy_outlined),
                              label: const Text('Shto bot'),
                            ),
                          ),
                        const SizedBox(height: 22),
                        const Text('RREGULLAT E DHOMËS', style: TextStyle(color: AppColors.muted, fontWeight: FontWeight.w700, fontSize: 13)),
                        const SizedBox(height: 8),
                        _settings(s.settings, isHost),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
                    child: isHost
                        ? FilledButton(
                            onPressed: s.players.length >= 2 ? () => c.send({'type': 'start'}) : null,
                            child: Text(s.players.length >= 2 ? 'Fillo lojën' : 'Duhen të paktën 2 lojtarë'),
                          )
                        : const SizedBox(
                            height: 54,
                            child: Center(child: Text('Po pritet që host-i ta fillojë lojën…', style: TextStyle(color: AppColors.muted))),
                          ),
                  ),
                ],
              ),
            ),
    );
  }

  Widget _header() {
    switch (c.kind) {
      case ConnectionKind.online:
        return Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: AppColors.line),
          ),
          child: Column(children: [
            const Text('KODI I DHOMËS', style: TextStyle(color: AppColors.muted, fontSize: 12, fontWeight: FontWeight.w700, letterSpacing: 1)),
            const SizedBox(height: 6),
            Text(_spaced(c.roomCode ?? ''), style: displayFont(38, color: AppColors.gold).copyWith(letterSpacing: 4)),
            const SizedBox(height: 8),
            TextButton.icon(
              onPressed: () {
                Clipboard.setData(ClipboardData(text: 'Hyr në lojën time në Pronari me kodin ${c.roomCode}'));
                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Kodi u kopjua. Dërgoja shokëve.')));
              },
              icon: const Icon(Icons.copy, size: 18),
              label: const Text('Kopjo ftesën'),
            ),
          ]),
        );
      case ConnectionKind.nearbyHost:
        return _infoBox(Icons.bluetooth,
            'Loja jote është e dukshme për telefonat afër. Të lidhur: ${(c as NearbyHostConnection).connectedCount}.');
      case ConnectionKind.nearbyClient:
        return _infoBox(Icons.bluetooth_connected, 'Je lidhur me lojën pa internet.');
      case ConnectionKind.local:
        return _infoBox(Icons.smart_toy_outlined, 'Lojë me botë në këtë telefon.');
    }
  }

  Widget _infoBox(IconData icon, String text) => Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(16)),
        child: Row(children: [
          Icon(icon, color: const Color(0xFF7CC6E8)),
          const SizedBox(width: 12),
          Expanded(child: Text(text, style: const TextStyle(color: AppColors.soft))),
        ]),
      );

  String _spaced(String code) => code.length == 6 ? '${code.substring(0, 3)} ${code.substring(3)}' : code;

  Widget _playerRow(Player p, bool canRemove) {
    final s = c.state!;
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(14)),
      child: Row(children: [
        PlayerAvatar(player: p, size: 36),
        const SizedBox(width: 12),
        Expanded(
          child: Text.rich(TextSpan(children: [
            TextSpan(text: p.name, style: const TextStyle(fontWeight: FontWeight.w600)),
            if (p.id == s.hostId) const TextSpan(text: ' · host', style: TextStyle(color: AppColors.muted, fontSize: 12)),
            if (p.id == c.myId) const TextSpan(text: ' · ti', style: TextStyle(color: AppColors.muted, fontSize: 12)),
          ])),
        ),
        if (!p.connected) const Text('Shkëputur', style: TextStyle(color: AppColors.muted, fontSize: 12)),
        if (canRemove)
          IconButton(
            tooltip: 'Largo',
            onPressed: () => c.send({'type': 'removePlayer', 'target': p.id}),
            icon: const Icon(Icons.close, size: 20, color: AppColors.muted),
          ),
      ]),
    );
  }

  Widget _settings(GameSettings st, bool editable) {
    Widget row(String label, Widget control) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Row(children: [Expanded(child: Text(label)), control]),
        );
    Widget choice<T>(T value, List<T> options, String Function(T) label, void Function(T) onPick) {
      return DropdownButton<T>(
        value: value,
        underline: const SizedBox(),
        dropdownColor: AppColors.surface2,
        style: const TextStyle(color: AppColors.gold, fontWeight: FontWeight.w600, fontSize: 15),
        items: [for (final o in options) DropdownMenuItem(value: o, child: Text(label(o)))],
        onChanged: editable
            ? (v) {
                if (v != null) onPick(v);
              }
            : null,
      );
    }

    final moneyOptions = {1000, 1500, 2000, 3000, st.startMoney}.toList()..sort();
    final turnOptions = {30, 60, 90, 0, st.turnSeconds}.toList();
    final timeOptions = {0, 45, 60, 90, st.timeLimitMinutes}.toList()..sort();
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(16)),
      child: Column(children: [
        row('Paratë fillestare', choice(st.startMoney, moneyOptions, euro, (v) => _updateSettings((s) => s.startMoney = v))),
        row('Koha e radhës', choice(st.turnSeconds, turnOptions, (v) => v == 0 ? 'Pa limit' : '$v s', (v) => _updateSettings((s) => s.turnSeconds = v))),
        row('Lojë e shpejtë', choice(st.timeLimitMinutes, timeOptions, (v) => v == 0 ? 'Jo' : '$v min', (v) => _updateSettings((s) => s.timeLimitMinutes = v))),
        row('Ankandi', Switch(value: st.auctions, onChanged: editable ? (v) => _updateSettings((s) => s.auctions = v) : null)),
        row('Gjobat te Pushim në Kafe', Switch(value: st.freeParkingPot, onChanged: editable ? (v) => _updateSettings((s) => s.freeParkingPot = v) : null)),
        row('Qira edhe kur je në burg', Switch(value: st.jailRent, onChanged: editable ? (v) => _updateSettings((s) => s.jailRent = v) : null)),
      ]),
    );
  }
}

class PlayerAvatar extends StatelessWidget {
  final Player player;
  final double size;
  const PlayerAvatar({super.key, required this.player, this.size = 32});

  @override
  Widget build(BuildContext context) {
    final color = AppColors.players[player.color % AppColors.players.length];
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: player.bankrupt ? AppColors.surface2 : color, shape: BoxShape.circle),
      alignment: Alignment.center,
      child: player.isBot
          ? Icon(Icons.smart_toy, size: size * 0.55, color: AppColors.paperInk)
          : Text(
              player.name.isEmpty ? '?' : player.name.characters.first.toUpperCase(),
              style: TextStyle(fontWeight: FontWeight.w800, color: AppColors.paperInk, fontSize: size * 0.42),
            ),
    );
  }
}
