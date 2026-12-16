import 'package:flutter/material.dart';
import 'package:pronari_engine/pronari_engine.dart';

import '../theme.dart';
import 'dice.dart';
import 'tile_icons.dart';

enum _Side { bottom, left, top, right, corner }

/// Tabela e lojës (11×11): fushat, pronarët, shtëpitë dhe figurat e lojtarëve.
class BoardView extends StatelessWidget {
  final GameState state;
  final void Function(int tile)? onTileTap;
  const BoardView({super.key, required this.state, this.onTileTap});

  @override
  Widget build(BuildContext context) {
    return AspectRatio(
      aspectRatio: 1,
      child: LayoutBuilder(builder: (context, box) {
        final size = box.maxWidth;
        final c = size * 0.135;
        final w = (size - 2 * c) / 9;
        Rect rectOf(int i) {
          if (i == 0) return Rect.fromLTWH(size - c, size - c, c, c);
          if (i < 10) return Rect.fromLTWH(size - c - i * w, size - c, w, c);
          if (i == 10) return Rect.fromLTWH(0, size - c, c, c);
          if (i < 20) return Rect.fromLTWH(0, size - c - (i - 10) * w, c, w);
          if (i == 20) return Rect.fromLTWH(0, 0, c, c);
          if (i < 30) return Rect.fromLTWH(c + (i - 21) * w, 0, w, c);
          if (i == 30) return Rect.fromLTWH(size - c, 0, c, c);
          return Rect.fromLTWH(size - c, c + (i - 31) * w, c, w);
        }

        _Side sideOf(int i) {
          if (i % 10 == 0) return _Side.corner;
          if (i < 10) return _Side.bottom;
          if (i < 20) return _Side.left;
          if (i < 30) return _Side.top;
          return _Side.right;
        }

        final tokens = <Widget>[];
        final byTile = <int, List<Player>>{};
        for (final p in state.players) {
          if (!p.bankrupt) byTile.putIfAbsent(p.position, () => []).add(p);
        }
        final tokenSize = w * 0.42;
        for (final e in byTile.entries) {
          final r = rectOf(e.key);
          for (var k = 0; k < e.value.length; k++) {
            final p = e.value[k];
            final dx = (k % 3 - 1) * tokenSize * 0.75;
            final dy = (k ~/ 3 - 0.5) * tokenSize * 0.8;
            final center = r.center + Offset(dx, e.value.length > 3 ? dy : 0);
            tokens.add(AnimatedPositioned(
              key: ValueKey('tok-${p.id}'),
              duration: const Duration(milliseconds: 450),
              curve: Curves.easeOutCubic,
              left: center.dx - tokenSize / 2,
              top: center.dy - tokenSize / 2,
              width: tokenSize,
              height: tokenSize,
              child: IgnorePointer(
                child: Container(
                  decoration: BoxDecoration(
                    color: AppColors.players[p.color % AppColors.players.length],
                    shape: BoxShape.circle,
                    border: Border.all(color: AppColors.paperInk, width: tokenSize * 0.12),
                    boxShadow: const [BoxShadow(color: Color(0x55000000), blurRadius: 3, offset: Offset(0, 1))],
                  ),
                ),
              ),
            ));
          }
        }

        return Container(
          decoration: BoxDecoration(
            color: const Color(0xFF1D2733),
            borderRadius: BorderRadius.circular(10),
          ),
          clipBehavior: Clip.antiAlias,
          child: Stack(children: [
            for (var i = 0; i < 40; i++)
              Positioned.fromRect(
                rect: rectOf(i).deflate(0.6),
                child: GestureDetector(
                  onTap: onTileTap == null ? null : () => onTileTap!(i),
                  child: _TileCell(tile: board[i], side: sideOf(i), state: state, unit: w),
                ),
              ),
            Positioned.fromRect(
              rect: Rect.fromLTWH(c, c, size - 2 * c, size - 2 * c).deflate(0.6),
              child: _Center(state: state, unit: w),
            ),
            ...tokens,
          ]),
        );
      }),
    );
  }
}

class _TileCell extends StatelessWidget {
  final Tile tile;
  final _Side side;
  final GameState state;
  final double unit;
  const _TileCell({required this.tile, required this.side, required this.state, required this.unit});

  @override
  Widget build(BuildContext context) {
    final group = groupColor(tile);
    final ownerId = state.owners[tile.index];
    final owner = state.playerById(ownerId);
    final houses = state.houses[tile.index] ?? 0;
    final mortgaged = state.mortgaged.contains(tile.index);
    final corner = side == _Side.corner;
    final band = unit * 0.24;
    final horizontal = side == _Side.left || side == _Side.right;

    final icon = Icon(iconForTile(tile), size: corner ? unit * 0.9 : (horizontal ? unit * 0.42 : unit * 0.5), color: tileInk(tile));
    final name = Text(
      tile.name,
      maxLines: 2,
      textAlign: horizontal ? TextAlign.left : TextAlign.center,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(fontSize: corner ? unit * 0.2 : unit * 0.15, fontWeight: FontWeight.w800, color: AppColors.paperInk, height: 1.05),
    );
    final price = (tile.price > 0 && ownerId == null)
        ? Text(euro(tile.price), style: TextStyle(fontSize: unit * 0.14, fontWeight: FontWeight.w700, color: const Color(0xFF4A5563)))
        : null;
    final Widget content = ClipRect(
      child: Padding(
        padding: EdgeInsets.all(unit * 0.05),
        child: horizontal
            ? Row(children: [
                icon,
                SizedBox(width: unit * 0.06),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [name, if (price != null) price],
                  ),
                ),
              ])
            : Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [icon, SizedBox(height: unit * 0.04), name, if (price != null) price],
              ),
      ),
    );

    Widget bandWidget() {
      final children = <Widget>[
        for (var k = 0; k < (houses == 5 ? 0 : houses); k++)
          Container(width: band * 0.6, height: band * 0.6, margin: EdgeInsets.all(band * 0.06), color: const Color(0xFF2FA866)),
        if (houses == 5)
          Container(width: band * 1.4, height: band * 0.7, color: const Color(0xFFE0413A)),
      ];
      return Container(
        color: group,
        alignment: Alignment.center,
        child: horizontal
            ? Column(mainAxisAlignment: MainAxisAlignment.center, children: children)
            : Row(mainAxisAlignment: MainAxisAlignment.center, children: children),
      );
    }

    Widget ownerMark() => Container(color: AppColors.players[owner!.color % AppColors.players.length]);

    Widget cell;
    if (corner) {
      cell = content;
    } else {
      // Shiriti i grupit në anën e brendshme, shenja e pronarit në anën e jashtme.
      final inner = group != null ? bandWidget() : null;
      final outer = owner != null ? ownerMark() : null;
      final list = <Widget>[
        if (inner != null) SizedBox(width: horizontal ? band : null, height: horizontal ? null : band, child: inner),
        Expanded(child: content),
        if (outer != null) SizedBox(width: horizontal ? unit * 0.1 : null, height: horizontal ? null : unit * 0.1, child: outer),
      ];
      // Brenda = drejt qendrës: për fushat poshtë është lart, majtas është djathtas, etj.
      final ordered = (side == _Side.bottom || side == _Side.right) ? list : list.reversed.toList();
      cell = horizontal ? Row(children: ordered) : Column(children: ordered);
    }

    return Container(
      color: tileBackground(tile),
      child: Stack(fit: StackFit.expand, children: [
        cell,
        if (mortgaged)
          Container(
            color: const Color(0xAA0F1720),
            alignment: Alignment.center,
            child: Icon(Icons.money_off, color: AppColors.gold, size: unit * 0.45),
          ),
      ]),
    );
  }
}

class _Center extends StatelessWidget {
  final GameState state;
  final double unit;
  const _Center({required this.state, required this.unit});

  @override
  Widget build(BuildContext context) {
    final card = state.lastCard;
    final lastLog = state.log.isEmpty ? '' : state.log.last;
    return Container(
      color: AppColors.paper,
      padding: EdgeInsets.all(unit * 0.35),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text('PRONARI', style: displayFont(unit * 1.05, color: AppColors.paperInk)),
          SizedBox(height: unit * 0.25),
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            DieFace(value: state.dice[0], size: unit * 0.95),
            SizedBox(width: unit * 0.25),
            DieFace(value: state.dice[1], size: unit * 0.95),
          ]),
          SizedBox(height: unit * 0.3),
          if (card != null)
            Container(
              padding: EdgeInsets.all(unit * 0.2),
              decoration: BoxDecoration(
                color: card.deck == 'chance' ? const Color(0xFFFDE2C4) : const Color(0xFFD6ECF7),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: AppColors.paperInk, width: 1.2),
              ),
              child: Column(children: [
                Text(card.deck == 'chance' ? 'FATI' : 'KASA E LAGJES',
                    style: TextStyle(fontSize: unit * 0.2, fontWeight: FontWeight.w800, color: AppColors.paperInk, letterSpacing: 1)),
                SizedBox(height: unit * 0.06),
                Text(card.text, textAlign: TextAlign.center, style: TextStyle(fontSize: unit * 0.24, color: AppColors.paperInk, height: 1.2)),
              ]),
            )
          else
            Text(lastLog,
                textAlign: TextAlign.center,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: unit * 0.26, color: const Color(0xFF3A4552), height: 1.25)),
        ],
      ),
    );
  }
}
