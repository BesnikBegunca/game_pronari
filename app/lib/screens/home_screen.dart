import 'package:flutter/material.dart';

import '../identity.dart';
import '../net/connection.dart';
import '../net/online_connection.dart';
import '../theme.dart';
import 'lobby_screen.dart';
import 'nearby_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _name = TextEditingController(text: Identity.name);
  bool _busy = false;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<String?> _ensureName() async {
    final n = _name.text.trim();
    if (n.isEmpty) {
      _toast('Shkruaj emrin tënd më parë.');
      return null;
    }
    await Identity.setName(n);
    return n;
  }

  void _toast(String m) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

  Future<void> _openLobby(GameConnection c) async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => LobbyScreen(connection: c)));
    c.close();
    if (mounted) setState(() {});
  }

  Future<void> _createOnline() async {
    final n = await _ensureName();
    if (n == null) return;
    setState(() => _busy = true);
    try {
      final c = await OnlineConnection.create(Identity.playerId, n);
      if (!mounted) return;
      setState(() => _busy = false);
      await _openLobby(c);
    } catch (e) {
      _toast('$e'.replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _joinOnline() async {
    final n = await _ensureName();
    if (n == null || !mounted) return;
    final code = await showDialog<String>(context: context, builder: (_) => const _CodeDialog());
    if (code == null || code.length != 6) return;
    setState(() => _busy = true);
    try {
      final c = await OnlineConnection.join(Identity.playerId, n, code);
      if (!mounted) return;
      setState(() => _busy = false);
      await _openLobby(c);
    } catch (e) {
      _toast('$e'.replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _playBots() async {
    final n = await _ensureName();
    if (n == null || !mounted) return;
    final c = LocalConnection(Identity.playerId, n);
    c.send({'type': 'addBot'});
    c.send({'type': 'addBot'});
    c.send({'type': 'addBot'});
    await _openLobby(c);
  }

  Future<void> _nearby() async {
    final n = await _ensureName();
    if (n == null || !mounted) return;
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => const NearbyScreen()));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Stack(
          children: [
            ListView(
              padding: const EdgeInsets.fromLTRB(20, 24, 20, 24),
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(
                        color: AppColors.surface,
                        borderRadius: BorderRadius.circular(99),
                        border: Border.all(color: AppColors.line),
                      ),
                      child: Row(children: [
                        const Icon(Icons.emoji_events_outlined, size: 16, color: AppColors.gold),
                        const SizedBox(width: 6),
                        Text('${Identity.wins} fitore', style: const TextStyle(fontSize: 13, color: AppColors.soft)),
                      ]),
                    ),
                  ],
                ),
                const SizedBox(height: 28),
                Center(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(26),
                    child: Image.asset('assets/icon/app_icon.png', width: 104, height: 104),
                  ),
                ),
                const SizedBox(height: 14),
                Center(child: Text('Pronari', style: displayFont(42))),
                const SizedBox(height: 4),
                const Center(
                  child: Text('Blej. Ndërto. Fito kundër shokëve.', style: TextStyle(color: AppColors.muted, fontSize: 15)),
                ),
                const SizedBox(height: 32),
                TextField(
                  controller: _name,
                  textCapitalization: TextCapitalization.words,
                  maxLength: 16,
                  decoration: const InputDecoration(labelText: 'Emri yt', counterText: '', prefixIcon: Icon(Icons.person_outline)),
                  onSubmitted: (v) => Identity.setName(v),
                ),
                const SizedBox(height: 16),
                FilledButton.icon(
                  onPressed: _busy ? null : _createOnline,
                  icon: const Icon(Icons.add),
                  label: const Text('Krijo dhomë online'),
                ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: _busy ? null : _joinOnline,
                  icon: const Icon(Icons.login),
                  label: const Text('Hyr me kod'),
                ),
                const SizedBox(height: 12),
                Row(children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _busy ? null : _nearby,
                      icon: const Icon(Icons.bluetooth, color: Color(0xFF7CC6E8)),
                      label: const Text('Pa internet'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _busy ? null : _playBots,
                      icon: const Icon(Icons.smart_toy_outlined),
                      label: const Text('Me botë'),
                    ),
                  ),
                ]),
                const SizedBox(height: 28),
                const _RulesCard(),
              ],
            ),
            if (_busy)
              const ColoredBox(color: Color(0x88000000), child: Center(child: CircularProgressIndicator())),
          ],
        ),
      ),
    );
  }
}

class _CodeDialog extends StatefulWidget {
  const _CodeDialog();
  @override
  State<_CodeDialog> createState() => _CodeDialogState();
}

class _CodeDialogState extends State<_CodeDialog> {
  final _c = TextEditingController();
  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: AppColors.surface,
      title: const Text('Kodi i dhomës'),
      content: TextField(
        controller: _c,
        autofocus: true,
        keyboardType: TextInputType.number,
        maxLength: 6,
        textAlign: TextAlign.center,
        style: displayFont(32, color: AppColors.gold),
        decoration: const InputDecoration(counterText: '', hintText: '000000'),
        onSubmitted: (v) => Navigator.pop(context, v.trim()),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Anulo')),
        TextButton(onPressed: () => Navigator.pop(context, _c.text.trim()), child: const Text('Hyr')),
      ],
    );
  }
}

class _RulesCard extends StatelessWidget {
  const _RulesCard();
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.line),
      ),
      child: const Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Si luhet', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
          SizedBox(height: 8),
          Text(
            'Hidh zarat, blej qytetet e Kosovës, plotëso grupet e ngjyrave dhe ndërto shtëpi e hotele. '
            'Kush ndalon në pronën tënde të paguan qira. Fiton i fundit që mbetet pa falimentuar.',
            style: TextStyle(color: AppColors.soft, height: 1.45),
          ),
        ],
      ),
    );
  }
}
