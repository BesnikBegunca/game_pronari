import 'package:flutter/material.dart';
import 'package:pronari_engine/pronari_engine.dart';

import '../net/connection.dart';
import '../screens/lobby_screen.dart';
import '../theme.dart';
import 'tile_icons.dart';

Future<bool> confirm(BuildContext context, String title, String body) async {
  final r = await showDialog<bool>(
    context: context,
    builder: (_) => AlertDialog(
      backgroundColor: AppColors.surface,
      title: Text(title),
      content: Text(body),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Jo')),
        TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('Po')),
      ],
    ),
  );
  return r ?? false;
}

// ───────────────────────── Detajet e fushës ─────────────────────────

void showTileInfo(BuildContext context, GameConnection c, int index) {
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    builder: (_) => AnimatedBuilder(
      animation: c,
      builder: (context, _) {
        final s = c.state!;
        final t = board[index];
        final owner = s.playerById(s.owners[index]);
        final houses = s.houses[index] ?? 0;
        final group = groupColor(t);
        Widget row(String a, String b, {bool bold = false}) => Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(children: [
                Expanded(child: Text(a, style: TextStyle(color: bold ? AppColors.text : AppColors.soft, fontWeight: bold ? FontWeight.w700 : FontWeight.w400))),
                Text(b, style: TextStyle(fontWeight: bold ? FontWeight.w800 : FontWeight.w600)),
              ]),
            );
        final rows = <Widget>[];
        switch (t.type) {
          case TileType.property:
            rows.addAll([
              row('Qira', euro(t.rents[0]), bold: houses == 0),
              row('Me grupin e plotë', euro(t.rents[0] * 2)),
              for (var h = 1; h <= 4; h++) row('$h shtëpi', euro(t.rents[h]), bold: houses == h),
              row('Hotel', euro(t.rents[5]), bold: houses == 5),
              const Divider(color: AppColors.line),
              row('Kosto shtëpie / hoteli', euro(t.houseCost)),
              row('Hipoteka', euro(t.mortgageValue)),
            ]);
          case TileType.station:
            rows.addAll([
              row('1 stacion', '€25'),
              row('2 stacione', '€50'),
              row('3 stacione', '€100'),
              row('4 stacione', '€200'),
              const Divider(color: AppColors.line),
              row('Hipoteka', euro(t.mortgageValue)),
            ]);
          case TileType.utility:
            rows.addAll([
              row('Me një shërbim', '4 × zarat'),
              row('Me të dyja', '10 × zarat'),
              const Divider(color: AppColors.line),
              row('Hipoteka', euro(t.mortgageValue)),
            ]);
          case TileType.tax:
            rows.add(row('Paguan', euro(t.tax)));
          case TileType.go:
            rows.add(row('Sa herë kalon', '+€200'));
          case TileType.jail:
            rows.add(const Text('Del me €50, me dyshe ose me kartën “Dil nga burgu”.', style: TextStyle(color: AppColors.soft)));
          case TileType.goToJail:
            rows.add(const Text('Shkon drejt në burg pa kaluar Fillimin.', style: TextStyle(color: AppColors.soft)));
          case TileType.parking:
            rows.add(Text(
                s.settings.freeParkingPot ? 'Merr gjobat e mbledhura: ${euro(s.pot)}.' : 'Pushim falas. Nuk ndodh asgjë.',
                style: const TextStyle(color: AppColors.soft)));
          case TileType.chance:
          case TileType.chest:
            rows.add(const Text('Tërhiq një kartë dhe zbato atë që shkruan.', style: TextStyle(color: AppColors.soft)));
        }
        return Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 28),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(color: group ?? tileBackground(t), borderRadius: BorderRadius.circular(14)),
              child: Row(children: [
                Icon(iconForTile(t), color: AppColors.paperInk, size: 30),
                const SizedBox(width: 12),
                Expanded(child: Text(t.name, style: displayFont(24, color: AppColors.paperInk))),
                if (t.price > 0) Text(euro(t.price), style: displayFont(20, color: AppColors.paperInk)),
              ]),
            ),
            const SizedBox(height: 12),
            if (t.isOwnable)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(children: [
                  if (owner != null) ...[PlayerAvatar(player: owner, size: 22), const SizedBox(width: 8)],
                  Text(owner == null ? 'E lirë' : 'Pronar: ${owner.name}${s.mortgaged.contains(index) ? ' · me hipotekë' : ''}',
                      style: const TextStyle(fontWeight: FontWeight.w600)),
                ]),
              ),
            ...rows,
          ]),
        );
      },
    ),
  );
}

// ───────────────────────── Pronat e mia ─────────────────────────

void showProperties(BuildContext context, GameConnection c) {
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    builder: (_) => DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.7,
      maxChildSize: 0.95,
      builder: (context, scroll) => AnimatedBuilder(
        animation: c,
        builder: (context, _) {
          final s = c.state!;
          final g = c.helper!;
          final mine = s.tilesOf(c.myId);
          final me = c.me!;
          final sellable = g.sellableTiles(c.myId).toSet();
          final mortgageable = g.mortgageableTiles(c.myId).toSet();
          return ListView(
            controller: scroll,
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
            children: [
              Row(children: [
                Text('Pronat e mia', style: displayFont(22)),
                const Spacer(),
                Text(euro(me.money), style: displayFont(20, color: AppColors.gold)),
              ]),
              const SizedBox(height: 4),
              const Text('Ndërtimi, shitja dhe hipoteka bëhen në radhën tënde ose kur ke borxh.',
                  style: TextStyle(color: AppColors.muted, fontSize: 13)),
              const SizedBox(height: 12),
              if (mine.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 30),
                  child: Center(child: Text('Ende s\'ke asnjë pronë.', style: TextStyle(color: AppColors.muted))),
                ),
              for (final i in mine)
                _PropertyRow(
                  tile: board[i],
                  houses: s.houses[i] ?? 0,
                  mortgaged: s.mortgaged.contains(i),
                  canBuild: g.whyCantBuild(c.myId, i) == null,
                  canSell: sellable.contains(i),
                  canMortgage: mortgageable.contains(i),
                  canUnmortgage: s.mortgaged.contains(i) && me.money >= board[i].unmortgageCost,
                  onAction: (type) => c.send({'type': type, 'tile': i}),
                  onInfo: () => showTileInfo(context, c, i),
                ),
            ],
          );
        },
      ),
    ),
  );
}

class _PropertyRow extends StatelessWidget {
  final Tile tile;
  final int houses;
  final bool mortgaged, canBuild, canSell, canMortgage, canUnmortgage;
  final void Function(String type) onAction;
  final VoidCallback onInfo;
  const _PropertyRow({
    required this.tile,
    required this.houses,
    required this.mortgaged,
    required this.canBuild,
    required this.canSell,
    required this.canMortgage,
    required this.canUnmortgage,
    required this.onAction,
    required this.onInfo,
  });

  @override
  Widget build(BuildContext context) {
    final group = groupColor(tile);
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: AppColors.surface2, borderRadius: BorderRadius.circular(14)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        InkWell(
          onTap: onInfo,
          child: Row(children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(color: group ?? tileBackground(tile), borderRadius: BorderRadius.circular(9)),
              child: Icon(iconForTile(tile), size: 20, color: AppColors.paperInk),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(tile.name, style: const TextStyle(fontWeight: FontWeight.w700)),
                Text(
                  mortgaged
                      ? 'Me hipotekë'
                      : houses == 5
                          ? 'Hotel'
                          : houses > 0
                              ? '$houses shtëpi'
                              : tile.type == TileType.property
                                  ? 'Pa ndërtesa'
                                  : (tile.type == TileType.station ? 'Stacion' : 'Shërbim'),
                  style: const TextStyle(fontSize: 12, color: AppColors.muted),
                ),
              ]),
            ),
          ]),
        ),
        const SizedBox(height: 8),
        Wrap(spacing: 6, runSpacing: 6, children: [
          if (tile.type == TileType.property) ...[
            _SmallButton(label: houses == 4 ? '+ Hotel (${euro(tile.houseCost)})' : '+ Shtëpi (${euro(tile.houseCost)})', onTap: canBuild ? () => onAction('build') : null),
            _SmallButton(label: '− Shit', onTap: canSell ? () => onAction('sell') : null),
          ],
          if (mortgaged)
            _SmallButton(label: 'Liro (${euro(tile.unmortgageCost)})', onTap: canUnmortgage ? () => onAction('unmortgage') : null)
          else
            _SmallButton(label: 'Hipotekë (+${euro(tile.mortgageValue)})', onTap: canMortgage ? () => onAction('mortgage') : null),
        ]),
      ]),
    );
  }
}

class _SmallButton extends StatelessWidget {
  final String label;
  final VoidCallback? onTap;
  const _SmallButton({required this.label, this.onTap});

  @override
  Widget build(BuildContext context) {
    return OutlinedButton(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(0, 40),
        padding: const EdgeInsets.symmetric(horizontal: 12),
        textStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
      ),
      onPressed: onTap,
      child: Text(label),
    );
  }
}

// ───────────────────────── Tregtia ─────────────────────────

void showTradeComposer(BuildContext context, GameConnection c) {
  final s = c.state!;
  final myTurn = s.phase == Phase.playing && s.currentPlayer.id == c.myId && (s.stage == Stage.roll || s.stage == Stage.end);
  if (!myTurn || s.trade != null) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(s.trade != null ? 'Ka një ofertë tregtie në pritje.' : 'Mund të ofrosh tregti vetëm në radhën tënde.'),
    ));
    return;
  }
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    builder: (_) => _TradeComposer(connection: c),
  );
}

class _TradeComposer extends StatefulWidget {
  final GameConnection connection;
  const _TradeComposer({required this.connection});
  @override
  State<_TradeComposer> createState() => _TradeComposerState();
}

class _TradeComposerState extends State<_TradeComposer> {
  GameConnection get c => widget.connection;
  String? _to;
  final _give = <int>{};
  final _get = <int>{};
  double _giveMoney = 0;
  double _getMoney = 0;

  double _cl(double v, double lo, double hi) => v < lo ? lo : (v > hi ? hi : v);

  bool _tradable(GameState s, int t) {
    final tile = board[t];
    if (tile.type != TileType.property) return true;
    return groupTiles(tile.group).every((i) => (s.houses[i] ?? 0) == 0);
  }

  @override
  Widget build(BuildContext context) {
    final s = c.state!;
    final me = c.me!;
    final others = [for (final p in s.activePlayers) if (p.id != c.myId) p];
    final other = s.playerById(_to);
    Widget tileChip(int t, Set<int> set) {
      final tile = board[t];
      final ok = _tradable(s, t);
      return FilterChip(
        avatar: CircleAvatar(backgroundColor: groupColor(tile) ?? tileBackground(tile), radius: 8),
        label: Text(tile.name),
        selected: set.contains(t),
        onSelected: ok ? (v) => setState(() => v ? set.add(t) : set.remove(t)) : null,
      );
    }

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.85,
      maxChildSize: 0.95,
      builder: (context, scroll) => ListView(
        controller: scroll,
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
        children: [
          Text('Ofro tregti', style: displayFont(22)),
          const SizedBox(height: 12),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final p in others)
              ChoiceChip(
                avatar: PlayerAvatar(player: p, size: 20),
                label: Text(p.name),
                selected: _to == p.id,
                onSelected: (_) => setState(() {
                  _to = p.id;
                  _get.clear();
                  _getMoney = 0;
                }),
              ),
          ]),
          if (other != null) ...[
            const SizedBox(height: 18),
            const Text('TI JEP', style: TextStyle(color: AppColors.muted, fontWeight: FontWeight.w700, fontSize: 13)),
            const SizedBox(height: 6),
            Wrap(spacing: 6, runSpacing: 6, children: [for (final t in s.tilesOf(c.myId)) tileChip(t, _give)]),
            Row(children: [
              const Text('Para'),
              Expanded(
                child: Slider(
                  value: _cl(_giveMoney, 0, me.money.toDouble()),
                  max: me.money < 1 ? 1.0 : me.money.toDouble(),
                  divisions: (me.money ~/ 10).clamp(1, 1000),
                  onChanged: (v) => setState(() => _giveMoney = (v / 10).round() * 10.0),
                ),
              ),
              SizedBox(width: 70, child: Text(euro(_giveMoney.round()), textAlign: TextAlign.right)),
            ]),
            const SizedBox(height: 12),
            Text('${other.name.toUpperCase()} JEP', style: const TextStyle(color: AppColors.muted, fontWeight: FontWeight.w700, fontSize: 13)),
            const SizedBox(height: 6),
            Wrap(spacing: 6, runSpacing: 6, children: [for (final t in s.tilesOf(other.id)) tileChip(t, _get)]),
            Row(children: [
              const Text('Para'),
              Expanded(
                child: Slider(
                  value: _cl(_getMoney, 0, other.money.toDouble()),
                  max: other.money < 1 ? 1.0 : other.money.toDouble(),
                  divisions: (other.money ~/ 10).clamp(1, 1000),
                  onChanged: (v) => setState(() => _getMoney = (v / 10).round() * 10.0),
                ),
              ),
              SizedBox(width: 70, child: Text(euro(_getMoney.round()), textAlign: TextAlign.right)),
            ]),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: (_give.isEmpty && _get.isEmpty && _giveMoney == 0 && _getMoney == 0)
                  ? null
                  : () {
                      c.send({
                        'type': 'proposeTrade',
                        'to': other.id,
                        'giveTiles': _give.toList(),
                        'getTiles': _get.toList(),
                        'giveMoney': _giveMoney.round(),
                        'getMoney': _getMoney.round(),
                      });
                      Navigator.pop(context);
                    },
              child: const Text('Dërgo ofertën'),
            ),
          ],
        ],
      ),
    );
  }
}

void showIncomingTrade(BuildContext context, GameConnection c) {
  showModalBottomSheet(
    context: context,
    isDismissible: false,
    enableDrag: false,
    builder: (_) => AnimatedBuilder(
      animation: c,
      builder: (ctx, _) {
        final s = c.state;
        final t = s?.trade;
        if (s == null || t == null || t.to != c.myId) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (Navigator.of(ctx).canPop()) Navigator.of(ctx).pop();
          });
          return const SizedBox(height: 80);
        }
        final from = s.playerById(t.from)!;
        String list(List<int> tiles, int money) {
          final parts = [for (final i in tiles) board[i].name, if (money > 0) euro(money)];
          return parts.isEmpty ? 'Asgjë' : parts.join(', ');
        }

        return Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 28),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              PlayerAvatar(player: from, size: 32),
              const SizedBox(width: 10),
              Expanded(child: Text('${from.name} të ofron tregti', style: displayFont(20))),
            ]),
            const SizedBox(height: 14),
            const Text('TI MERR', style: TextStyle(color: AppColors.muted, fontWeight: FontWeight.w700, fontSize: 12)),
            Text(list(t.giveTiles, t.giveMoney), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
            const SizedBox(height: 10),
            const Text('TI JEP', style: TextStyle(color: AppColors.muted, fontWeight: FontWeight.w700, fontSize: 12)),
            Text(list(t.getTiles, t.getMoney), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
            const SizedBox(height: 18),
            FilledButton(
              onPressed: () {
                c.send({'type': 'acceptTrade'});
                Navigator.pop(ctx);
              },
              child: const Text('Prano'),
            ),
            const SizedBox(height: 8),
            OutlinedButton(
              onPressed: () {
                c.send({'type': 'rejectTrade'});
                Navigator.pop(ctx);
              },
              child: const Text('Refuzo'),
            ),
          ]),
        );
      },
    ),
  );
}

// ───────────────────────── Ditari dhe chat-i ─────────────────────────

void showLogAndChat(BuildContext context, GameConnection c) {
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    builder: (_) => DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.75,
      maxChildSize: 0.95,
      builder: (context, scroll) => _LogChat(connection: c, scroll: scroll),
    ),
  );
}

class _LogChat extends StatefulWidget {
  final GameConnection connection;
  final ScrollController scroll;
  const _LogChat({required this.connection, required this.scroll});
  @override
  State<_LogChat> createState() => _LogChatState();
}

class _LogChatState extends State<_LogChat> {
  int _tab = 0;
  final _text = TextEditingController();

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.connection;
    return AnimatedBuilder(
      animation: c,
      builder: (context, _) {
        final log = c.state?.log.reversed.toList() ?? [];
        final chat = c.chat.reversed.toList();
        return Padding(
          padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
          child: Column(children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: SegmentedButton<int>(
                segments: const [
                  ButtonSegment(value: 0, label: Text('Ditari'), icon: Icon(Icons.list_alt)),
                  ButtonSegment(value: 1, label: Text('Chat'), icon: Icon(Icons.chat_bubble_outline)),
                ],
                selected: {_tab},
                onSelectionChanged: (v) => setState(() => _tab = v.first),
              ),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: ListView.builder(
                controller: widget.scroll,
                reverse: _tab == 1,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                itemCount: _tab == 0 ? log.length : chat.length,
                itemBuilder: (_, i) => _tab == 0
                    ? Padding(
                        padding: const EdgeInsets.symmetric(vertical: 5),
                        child: Text(log[i], style: TextStyle(color: i == 0 ? AppColors.text : AppColors.soft)),
                      )
                    : Padding(
                        padding: const EdgeInsets.symmetric(vertical: 5),
                        child: Text.rich(TextSpan(children: [
                          TextSpan(text: '${chat[i].name}: ', style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.gold)),
                          TextSpan(text: chat[i].text),
                        ])),
                      ),
              ),
            ),
            if (_tab == 1)
              SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                  child: Row(children: [
                    Expanded(
                      child: TextField(
                        controller: _text,
                        maxLength: 200,
                        decoration: const InputDecoration(hintText: 'Shkruaj diçka…', counterText: ''),
                        onSubmitted: (_) => _sendChat(),
                      ),
                    ),
                    IconButton(onPressed: _sendChat, icon: const Icon(Icons.send, color: AppColors.gold)),
                  ]),
                ),
              ),
          ]),
        );
      },
    );
  }

  void _sendChat() {
    final t = _text.text.trim();
    if (t.isEmpty) return;
    widget.connection.sendChat(t);
    _text.clear();
  }
}

// ───────────────────────── Fituesi ─────────────────────────

class WinnerView extends StatelessWidget {
  final GameState state;
  final String myId;
  final VoidCallback onExit;
  const WinnerView({super.key, required this.state, required this.myId, required this.onExit});

  @override
  Widget build(BuildContext context) {
    final g = Game(state);
    final winner = state.playerById(state.winnerId);
    final ranking = [...state.players]..sort((a, b) {
        if (a.id == state.winnerId) return -1;
        if (b.id == state.winnerId) return 1;
        if (a.bankrupt != b.bankrupt) return a.bankrupt ? 1 : -1;
        return g.netWorth(b).compareTo(g.netWorth(a));
      });
    final iWon = winner?.id == myId;
    return Container(
      color: const Color(0xF20F1720),
      padding: const EdgeInsets.all(24),
      child: Column(children: [
        const Spacer(),
        Container(
          width: 110,
          height: 110,
          decoration: BoxDecoration(color: const Color(0xFF2A2413), shape: BoxShape.circle, border: Border.all(color: AppColors.gold, width: 2)),
          child: const Icon(Icons.emoji_events_outlined, color: AppColors.gold, size: 58),
        ),
        const SizedBox(height: 16),
        const Text('PRONARI I RI I KOSOVËS', style: TextStyle(color: AppColors.gold, fontWeight: FontWeight.w800, letterSpacing: 2, fontSize: 13)),
        const SizedBox(height: 8),
        Text(iWon ? 'Fitove!' : '${winner?.name ?? '?'} fitoi!', style: displayFont(38)),
        const SizedBox(height: 20),
        for (var i = 0; i < ranking.length; i++)
          Container(
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: i == 0 ? AppColors.gold : AppColors.line),
            ),
            child: Row(children: [
              SizedBox(width: 24, child: Text('${i + 1}', style: const TextStyle(fontWeight: FontWeight.w800, color: AppColors.muted))),
              PlayerAvatar(player: ranking[i], size: 30),
              const SizedBox(width: 10),
              Expanded(child: Text(ranking[i].name, style: const TextStyle(fontWeight: FontWeight.w600))),
              Text(ranking[i].bankrupt ? 'Falimentoi' : euro(g.netWorth(ranking[i])),
                  style: TextStyle(fontWeight: FontWeight.w700, color: ranking[i].bankrupt ? AppColors.muted : AppColors.text)),
            ]),
          ),
        const Spacer(),
        FilledButton(onPressed: onExit, child: const Text('Kthehu në ballinë')),
      ]),
    );
  }
}
