import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:pronari_engine/pronari_engine.dart';

import '../identity.dart';
import '../net/connection.dart';
import '../theme.dart';
import '../widgets/board_view.dart';
import '../widgets/sheets.dart';
import 'lobby_screen.dart';

class GameScreen extends StatefulWidget {
  final GameConnection connection;
  const GameScreen({super.key, required this.connection});

  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen> {
  GameConnection get c => widget.connection;
  StreamSubscription<String>? _errSub;
  String? _shownTradeKey;
  bool _winRecorded = false;
  int _lastLogLen = 0;

  @override
  void initState() {
    super.initState();
    c.addListener(_changed);
    _errSub = c.errors.listen((e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text(e)));
      }
    });
  }

  @override
  void dispose() {
    c.removeListener(_changed);
    _errSub?.cancel();
    super.dispose();
  }

  void _changed() {
    if (!mounted) return;
    final s = c.state;
    if (s == null) return;
    // Dridhje e lehtë kur të vjen radha.
    if (s.log.length != _lastLogLen) {
      _lastLogLen = s.log.length;
      if (s.phase == Phase.playing && s.currentPlayer.id == c.myId && s.stage == Stage.roll) {
        HapticFeedback.mediumImpact();
      }
    }
    // Oferta tregtie për mua.
    final t = s.trade;
    if (t != null && t.to == c.myId) {
      final key = '${t.from}-${t.giveTiles}-${t.getTiles}-${t.giveMoney}-${t.getMoney}-${s.current}';
      if (key != _shownTradeKey) {
        _shownTradeKey = key;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) showIncomingTrade(context, c);
        });
      }
    }
    if (s.phase == Phase.finished && s.winnerId == c.myId && !_winRecorded) {
      _winRecorded = true;
      Identity.addWin();
    }
    setState(() {});
  }

  Future<void> _confirmExit() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: const Text('Të dalësh nga loja?'),
        content: Text(c.kind == ConnectionKind.nearbyHost || c.kind == ConnectionKind.local
            ? 'Ti je host-i: nëse del, loja mbaron për të gjithë.'
            : 'Mund të kthehesh me të njëjtin kod. Deri atëherë luan një bot për ty.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Qëndro')),
          TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('Dil')),
        ],
      ),
    );
    if (ok == true && mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final s = c.state!;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _confirmExit();
      },
      child: Scaffold(
        body: SafeArea(
          child: Stack(children: [
            Column(children: [
              _PlayersBar(state: s, myId: c.myId),
              if (c.status != null)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(c.status!, style: const TextStyle(color: AppColors.gold, fontSize: 13)),
                ),
              Expanded(
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                    child: InteractiveViewer(
                      maxScale: 3.5,
                      child: BoardView(state: s, onTileTap: (i) => showTileInfo(context, c, i)),
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: ActionPanel(connection: c),
              ),
              const SizedBox(height: 8),
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
                child: Row(children: [
                  _BarButton(icon: Icons.home_work_outlined, label: 'Pronat', onTap: () => showProperties(context, c)),
                  _BarButton(icon: Icons.swap_horiz, label: 'Tregto', onTap: () => showTradeComposer(context, c)),
                  _BarButton(icon: Icons.chat_bubble_outline, label: 'Ditari', onTap: () => showLogAndChat(context, c)),
                  _BarButton(icon: Icons.logout, label: 'Dil', onTap: _confirmExit),
                ]),
              ),
            ]),
            if (s.phase == Phase.finished) WinnerView(state: s, myId: c.myId, onExit: () => Navigator.of(context).pop()),
          ]),
        ),
      ),
    );
  }
}

class _PlayersBar extends StatelessWidget {
  final GameState state;
  final String myId;
  const _PlayersBar({required this.state, required this.myId});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 64,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
        itemCount: state.players.length,
        separatorBuilder: (_, __) => const SizedBox(width: 6),
        itemBuilder: (_, i) {
          final p = state.players[i];
          final isTurn = state.phase == Phase.playing && state.current == i;
          return AnimatedContainer(
            duration: const Duration(milliseconds: 250),
            width: 96,
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: isTurn ? AppColors.gold : AppColors.line, width: isTurn ? 2 : 1),
            ),
            child: Opacity(
              opacity: p.bankrupt ? 0.4 : 1,
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  PlayerAvatar(player: p, size: 20),
                  const SizedBox(width: 5),
                  Expanded(
                    child: Text(p.id == myId ? 'Ti' : p.name,
                        overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                  ),
                  if (p.inJail) const Icon(Icons.lock, size: 12, color: AppColors.muted),
                  if (!p.connected && !p.isBot) const Icon(Icons.wifi_off, size: 12, color: AppColors.muted),
                ]),
                const SizedBox(height: 3),
                Text(p.bankrupt ? 'Falimentoi' : euro(p.money),
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: p.bankrupt ? AppColors.muted : AppColors.text)),
              ]),
            ),
          );
        },
      ),
    );
  }
}

class _BarButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  const _BarButton({required this.icon, required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 3),
        child: Material(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(14),
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: onTap,
            child: SizedBox(
              height: 54,
              child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                Icon(icon, size: 20, color: AppColors.soft),
                const SizedBox(height: 3),
                Text(label, style: const TextStyle(fontSize: 11, color: AppColors.soft, fontWeight: FontWeight.w600)),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

/// Paneli i veprimeve: ndryshon sipas hapit të lojës dhe nëse është radha jote.
class ActionPanel extends StatelessWidget {
  final GameConnection connection;
  const ActionPanel({super.key, required this.connection});

  @override
  Widget build(BuildContext context) {
    final c = connection;
    final s = c.state!;
    final me = c.me;
    final myTurn = s.phase == Phase.playing && s.currentPlayer.id == c.myId;

    Widget box(List<Widget> children) => Container(
          width: double.infinity,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: myTurn ? AppColors.gold.withValues(alpha: 0.6) : AppColors.line),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: children),
        );
    Text title(String t) => Text(t, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700));
    Text sub(String t) => Text(t, style: const TextStyle(fontSize: 13, color: AppColors.soft));
    const gap = SizedBox(height: 10);

    if (s.phase != Phase.playing || me == null) return const SizedBox.shrink();
    if (me.bankrupt) return box([title('Ke falimentuar'), sub('Mund ta ndjekësh lojën deri në fund.')]);

    // Ankandi
    if (s.stage == Stage.auction && s.auction != null) {
      final a = s.auction!;
      final tile = board[a.tile];
      final high = s.playerById(a.highBidder);
      final waiting = c.helper!.auctionWaitingOn();
      final canBid = waiting.contains(c.myId);
      return box([
        title('Ankand: ${tile.name}'),
        sub(high == null ? 'Ende pa ofertë · çmimi €${tile.price}' : 'Oferta më e lartë: ${euro(a.highBid)} nga ${high.id == c.myId ? 'ti' : high.name}'),
        gap,
        if (canBid)
          Row(children: [
            for (final inc in [10, 50, 100])
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: FilledButton(
                    style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
                    onPressed: a.highBid + inc <= me.money ? () => c.send({'type': 'bid', 'amount': a.highBid + inc}) : null,
                    child: Text('+$inc'),
                  ),
                ),
              ),
            Expanded(
              child: OutlinedButton(
                style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(48)),
                onPressed: () => c.send({'type': 'pass'}),
                child: const Text('Hiq dorë'),
              ),
            ),
          ])
        else
          sub(a.highBidder == c.myId ? 'Ti ke ofertën më të lartë. Po presin të tjerët…' : 'Ke hequr dorë. Po presin të tjerët…'),
      ]);
    }

    // Borxhi
    if (s.debt != null && s.debt!.playerId == c.myId) {
      final total = s.debt!.total;
      return box([
        title('Ke borxh ${euro(total)}'),
        sub('Ke ${euro(me.money)}. Shit ndërtesa ose vendos hipotekë te "Pronat" për të mbledhur para.'),
        gap,
        FilledButton(onPressed: me.money >= total ? () => c.send({'type': 'payDebt'}) : null, child: Text('Paguaj ${euro(total)}')),
        const SizedBox(height: 8),
        Row(children: [
          Expanded(child: OutlinedButton(onPressed: () => showProperties(context, c), child: const Text('Pronat'))),
          const SizedBox(width: 8),
          Expanded(
            child: OutlinedButton(
              onPressed: () async {
                final ok = await confirm(context, 'Të falimentosh?', 'Do të dalësh nga loja dhe pronat i kalojnë kreditorit.');
                if (ok) c.send({'type': 'bankrupt'});
              },
              child: const Text('Falimento'),
            ),
          ),
        ]),
      ]);
    }

    // Oferta ime në pritje
    final trade = s.trade;
    final pendingMine = trade != null && trade.from == c.myId
        ? Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Row(children: [
              Expanded(child: sub('Pritet përgjigja e ${s.playerById(trade.to)?.name ?? ''} për tregtinë.')),
              TextButton(onPressed: () => c.send({'type': 'cancelTrade'}), child: const Text('Anulo')),
            ]),
          )
        : null;

    if (!myTurn) {
      final cur = s.currentPlayer;
      final what = switch (s.stage) {
        Stage.roll => 'po hedh zarat',
        Stage.buy => 'po vendos për ${board[s.pendingTile ?? 0].name}',
        Stage.debt => 'po mbledh para për borxhin',
        _ => 'po luan',
      };
      return box([
        Row(children: [
          PlayerAvatar(player: cur, size: 28),
          const SizedBox(width: 10),
          Expanded(child: title('Radha e ${cur.name}')),
        ]),
        const SizedBox(height: 4),
        sub('${cur.name} $what…'),
      ]);
    }

    switch (s.stage) {
      case Stage.roll:
        return box([
          title(me.inJail ? 'Je në burg (provimi ${me.jailTurns + 1} nga 3)' : (s.doubles > 0 ? 'Dyshe! Hidh sërish' : 'Radha jote')),
          gap,
          if (me.inJail)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: me.money >= jailFine ? () => c.send({'type': 'payJail'}) : null,
                    child: const Text('Paguaj €50'),
                  ),
                ),
                if (me.jailCards > 0) ...[
                  const SizedBox(width: 8),
                  Expanded(child: OutlinedButton(onPressed: () => c.send({'type': 'useJailCard'}), child: const Text('Përdor kartën'))),
                ],
              ]),
            ),
          FilledButton.icon(
            onPressed: () {
              HapticFeedback.selectionClick();
              c.send({'type': 'roll'});
            },
            icon: const Icon(Icons.casino_outlined),
            label: Text(me.inJail ? 'Provo dyshe' : 'Hidh zarat'),
          ),
          if (pendingMine != null) pendingMine,
        ]);
      case Stage.buy:
        return _buyBox(context, c, s, me, box, title, sub);
      case Stage.end:
        return box([
          title('Radha jote'),
          sub('Mund të ndërtosh, të tregtosh ose ta përfundosh radhën.'),
          gap,
          FilledButton(onPressed: () => c.send({'type': 'endTurn'}), child: const Text('Përfundo radhën')),
          if (pendingMine != null) pendingMine,
        ]);
      default:
        return const SizedBox.shrink();
    }
  }

  Widget _buyBox(BuildContext context, GameConnection c, GameState s, Player me, Widget Function(List<Widget>) box,
      Text Function(String) title, Text Function(String) sub) {
    const gap = SizedBox(height: 10);
    final tile = board[s.pendingTile!];
    final canAfford = me.money >= tile.price;
    return box([
          Row(children: [
            if (tile.type == TileType.property)
              Container(width: 14, height: 14, margin: const EdgeInsets.only(right: 8), decoration: BoxDecoration(color: AppColors.groups[tile.group], borderRadius: BorderRadius.circular(3))),
            Expanded(child: title(tile.name)),
            TextButton(onPressed: () => showTileInfo(context, c, tile.index), child: const Text('Detajet')),
          ]),
          sub(canAfford ? 'Pas blerjes të mbeten ${euro(me.money - tile.price)}.' : 'S\'ke para mjaftueshëm. Mund të vendosësh hipotekë te "Pronat".'),
          gap,
          FilledButton(onPressed: canAfford ? () => c.send({'type': 'buy'}) : null, child: Text('Blej për ${euro(tile.price)}')),
          const SizedBox(height: 8),
          OutlinedButton(
            onPressed: () => c.send({'type': 'decline'}),
            child: Text(s.settings.auctions ? 'Nxirre në ankand' : 'Mos e blej'),
          ),
        ]);
  }
}
