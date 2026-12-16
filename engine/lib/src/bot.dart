import 'board.dart';
import 'engine.dart';
import 'models.dart';

/// Vendimet e botëve. Përdoret edhe për lojtarët që i mbaron koha e radhës
/// ose që u shkëputën (me [cautious] = true: s'blen e s'ndërton, vetëm vazhdon lojën).
Map<String, dynamic>? decideAction(Game game, String id, {bool cautious = false}) {
  final s = game.state;
  if (s.phase != Phase.playing) return null;
  final me = s.playerById(id);
  if (me == null || me.bankrupt) return null;

  // 1. Borxhi ka përparësi.
  if (s.debt?.playerId == id) {
    if (me.money >= s.debt!.total) return {'type': 'payDebt'};
    final sell = game.sellableTiles(id);
    if (sell.isNotEmpty) return {'type': 'sell', 'tile': sell.first};
    final mort = game.mortgageableTiles(id)..sort((a, b) => board[a].price.compareTo(board[b].price));
    if (mort.isNotEmpty) return {'type': 'mortgage', 'tile': mort.first};
    return {'type': 'bankrupt'};
  }

  // 2. Ankandi.
  if (s.stage == Stage.auction && s.auction != null && game.auctionWaitingOn().contains(id)) {
    final a = s.auction!;
    if (cautious) return {'type': 'pass'};
    final tile = board[a.tile];
    var limit = tile.price;
    if (_completesGroup(game, id, a.tile)) limit = (tile.price * 1.6).round();
    if (limit > me.money - 80) limit = me.money - 80;
    final next = a.highBid + (a.highBid < 100 ? 10 : 20);
    if (next <= limit) return {'type': 'bid', 'amount': next};
    return {'type': 'pass'};
  }

  // 3. Oferta tregtie për mua.
  if (s.trade?.to == id) {
    if (cautious) return {'type': 'rejectTrade'};
    return {'type': _tradeIsGood(game, s.trade!) ? 'acceptTrade' : 'rejectTrade'};
  }

  if (s.currentPlayer.id != id) return null;

  switch (s.stage) {
    case Stage.roll:
      if (me.inJail) {
        if (me.jailCards > 0) return {'type': 'useJailCard'};
        if (!cautious && me.money > 400 && _unownedCount(s) > 6) return {'type': 'payJail'};
      }
      if (!cautious) {
        final b = _buildChoice(game, id);
        if (b != null) return b;
      }
      return {'type': 'roll'};
    case Stage.buy:
      {
        final t = board[s.pendingTile!];
        if (cautious) return {'type': 'decline'};
        final completes = _completesGroup(game, id, t.index);
        if (me.money >= t.price && (me.money - t.price >= 120 || completes)) return {'type': 'buy'};
        return {'type': 'decline'};
      }
    case Stage.end:
      if (!cautious) {
        final b = _buildChoice(game, id);
        if (b != null) return b;
        for (final m in s.mortgaged.where((t) => s.owners[t] == id)) {
          if (me.money > board[m].unmortgageCost + 500) return {'type': 'unmortgage', 'tile': m};
        }
      }
      return {'type': 'endTurn'};
    default:
      return null;
  }
}

Map<String, dynamic>? _buildChoice(Game game, String id) {
  final s = game.state;
  final me = s.playerById(id)!;
  int? best;
  var bestHouses = 99;
  for (final t in s.tilesOf(id)) {
    if (game.whyCantBuild(id, t) != null) continue;
    if (me.money - board[t].houseCost < 300) continue;
    final h = s.houses[t] ?? 0;
    if (h < bestHouses) {
      bestHouses = h;
      best = t;
    }
  }
  return best == null ? null : {'type': 'build', 'tile': best};
}

bool _completesGroup(Game game, String id, int tile) {
  final t = board[tile];
  if (t.type != TileType.property) return false;
  return groupTiles(t.group).where((i) => i != tile).every((i) => game.state.owners[i] == id);
}

int _unownedCount(GameState s) => board.where((t) => t.isOwnable && !s.owners.containsKey(t.index)).length;

bool _tradeIsGood(Game game, TradeOffer o) {
  int value(List<int> tiles) => tiles.fold(0, (sum, t) => sum + board[t].price);
  final receive = value(o.giveTiles) + o.giveMoney;
  final give = value(o.getTiles) + o.getMoney;
  // Mos jep asnjëherë pronë që i plotëson grupin tjetrit.
  for (final t in o.getTiles) {
    if (_completesGroup(game, o.from, t)) return false;
  }
  return receive >= give * 1.25 && receive > 0;
}
