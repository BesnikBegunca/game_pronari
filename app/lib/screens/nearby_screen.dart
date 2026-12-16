import 'package:flutter/material.dart';
import 'package:flutter_nearby_connections_plus/flutter_nearby_connections_plus.dart' as nc;

import '../identity.dart';
import '../net/nearby_connection.dart';
import '../theme.dart';
import 'lobby_screen.dart';

/// Loja pa internet: një iPhone bëhet host, të tjerët lidhen me Bluetooth / Wi-Fi direkt.
class NearbyScreen extends StatefulWidget {
  const NearbyScreen({super.key});

  @override
  State<NearbyScreen> createState() => _NearbyScreenState();
}

class _NearbyScreenState extends State<NearbyScreen> {
  NearbyClientConnection? _client;
  bool _opened = false;

  @override
  void dispose() {
    if (!_opened) _client?.close();
    super.dispose();
  }

  Future<void> _host() async {
    final c = NearbyHostConnection(Identity.playerId, Identity.name);
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => LobbyScreen(connection: c)));
    c.close();
  }

  void _startJoin() {
    setState(() {
      _client = NearbyClientConnection(Identity.playerId, Identity.name);
      _client!.addListener(_onClient);
    });
  }

  Future<void> _onClient() async {
    final c = _client;
    if (c == null || !mounted) return;
    setState(() {});
    if (c.state != null && !_opened) {
      _opened = true;
      c.removeListener(_onClient);
      await Navigator.of(context).push(MaterialPageRoute(builder: (_) => LobbyScreen(connection: c)));
      c.close();
      if (mounted) {
        setState(() {
          _client = null;
          _opened = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = _client;
    return Scaffold(
      appBar: AppBar(title: const Text('Luaj pa internet')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            const _Radar(),
            const SizedBox(height: 12),
            const Text(
              'Një telefon bëhet host-i. Shokët afër (deri në 10 m) e gjejnë lojën dhe hyjnë pa internet.',
              textAlign: TextAlign.center,
              style: TextStyle(color: AppColors.soft, height: 1.45),
            ),
            const SizedBox(height: 20),
            if (c == null) ...[
              FilledButton.icon(onPressed: _host, icon: const Icon(Icons.wifi_tethering), label: const Text('Krijo lojën (unë jam host)')),
              const SizedBox(height: 12),
              OutlinedButton.icon(onPressed: _startJoin, icon: const Icon(Icons.search), label: const Text('Bashkohu në lojën e shokut')),
            ] else ...[
              Text(c.status ?? 'Lojërat afër', style: const TextStyle(color: AppColors.muted, fontWeight: FontWeight.w600)),
              const SizedBox(height: 10),
              if (c.hosts.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 24),
                  child: Center(child: CircularProgressIndicator()),
                ),
              for (final h in c.hosts)
                Card(
                  color: AppColors.surface,
                  child: ListTile(
                    leading: const CircleAvatar(backgroundColor: AppColors.gold, child: Icon(Icons.home, color: AppColors.paperInk)),
                    title: Text('Loja e ${h.hostName}'),
                    subtitle: Text(switch (h.state) {
                      nc.SessionState.connected => 'Lidhur',
                      nc.SessionState.connecting => 'Po lidhet…',
                      _ => 'Prek për t\'u lidhur',
                    }),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => c.connectTo(h),
                  ),
                ),
              const SizedBox(height: 12),
              TextButton(
                onPressed: () {
                  c.close();
                  setState(() => _client = null);
                },
                child: const Text('Anulo'),
              ),
            ],
            const SizedBox(height: 20),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFF172431),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFF2B3D4F)),
              ),
              child: const Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.info_outline, size: 18, color: Color(0xFF7CC6E8)),
                  SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Mbaji Bluetooth dhe Wi-Fi të ndezur (s\'ka nevojë të jesh i lidhur me rrjet). Vetëm iPhone me iPhone.',
                      style: TextStyle(fontSize: 13, color: AppColors.soft, height: 1.4),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Radar extends StatefulWidget {
  const _Radar();
  @override
  State<_Radar> createState() => _RadarState();
}

class _RadarState extends State<_Radar> with SingleTickerProviderStateMixin {
  late final AnimationController _a = AnimationController(vsync: this, duration: const Duration(seconds: 2))..repeat();

  @override
  void dispose() {
    _a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 170,
      child: AnimatedBuilder(
        animation: _a,
        builder: (_, __) => Stack(
          alignment: Alignment.center,
          children: [
            for (final k in [0.0, 0.33, 0.66])
              Builder(builder: (_) {
                final t = (_a.value + k) % 1.0;
                return Container(
                  width: 60 + 110 * t,
                  height: 60 + 110 * t,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: const Color(0xFF7CC6E8).withValues(alpha: 1 - t)),
                  ),
                );
              }),
            Container(
              width: 56,
              height: 56,
              decoration: const BoxDecoration(color: Color(0xFF7CC6E8), shape: BoxShape.circle),
              child: const Icon(Icons.bluetooth, color: AppColors.ink, size: 28),
            ),
          ],
        ),
      ),
    );
  }
}
