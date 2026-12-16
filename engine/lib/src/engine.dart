import 'dart:math';

import 'board.dart';
import 'cards.dart';
import 'models.dart';

class GameError implements Exception {
  final String message;
  GameError(this.message);
  @override
  String toString() => message;
}

const List<String> botNames = ['Bot Arbi', 'Bot Vesa', 'Bot Genti', 'Bot Era', 'Bot Dreni', 'Bot Lira'];
const int maxPlayers = 6;

/// Motori i lojës: merr veprime dhe ndryshon gjendjen sipas rregullave.
/// Çdo veprim ka formën {'type': ..., ...}; "by" është id-ja e lojtarit që e bën,
/// të cilën e vendos host-i (jo klienti), që askush të mos luajë në emër të tjetrit.
class Game {
  final GameState state;
  final Random rng;
  final int Function() now;
  int _botCounter = 0;

  Game(this.state, {Random? rng, int Function()? now})
      : rng = rng ?? Random.secure(),
        now = now ?? (() => DateTime.now().millisecondsSinceEpoch);

  factory Game.create({required String hostId, required String hostName, Random? rng}) {
    final s = GameState(hostId: hostId);
    final g = Game(s, rng: rng);
    g._join(hostId, hostName, false);
    return g;
  }

  // ───────────────────────── Hyrja e veprimeve ─────────────────────────

  void apply(String by, Map<String, dynamic> a) {
    final type = a['type'] as String? ?? '';
    switch (type) {
      case 'join':
        _join(by, (a['name'] as String? ?? 'Lojtar').trim(), false);
      case 'leave':
        _leave(by);
      case 'addBot':
        _requireHost(by);
        _addBot();
      case 'removePlayer':
        _requireHost(by);
        _removePlayer(a['target'] as String);
      case 'settings':
        {
          _requireHost(by);
          _requirePhase(Phase.lobby);
          final s = GameSettings.fromJson((a['settings'] as Map).cast<String, dynamic>());
          s.startMoney = s.startMoney.clamp(500, 5000);
          s.turnSeconds = s.turnSeconds.clamp(0, 300);
          state.settings = s;
          for (final p in state.players) {
            p.money = s.startMoney;
          }
        }
      case 'start':
        _start(by);
      case 'roll':
        _roll(by);
      case 'buy':
        _buy(by);
      case 'decline':
        _decline(by);
      case 'bid':
        _bid(by, a['amount'] as int);
      case 'pass':
        _passAuction(by);
      case 'build':
        _build(by, a['tile'] as int);
      case 'sell':
        _sell(by, a['tile'] as int);
      case 'mortgage':
        _mortgage(by, a['tile'] as int);
      case 'unmortgage':
        _unmortgage(by, a['tile'] as int);
      case 'payJail':
        _payJail(by);
      case 'useJailCard':
        _useJailCard(by);
      case 'proposeTrade':
        _proposeTrade(by, a);
      case 'acceptTrade':
        _acceptTrade(by);
      case 'rejectTrade':
        _rejectTrade(by);
      case 'cancelTrade':
        _cancelTrade(by);
      case 'payDebt':
        _payDebt(by);
      case 'bankrupt':
        _declareBankrupt(by);
      case 'endTurn':
        _endTurn(by);
      case 'endByTime':
        _requireHost(by);
        _endByTime();
      default:
        throw GameError('Veprim i panjohur: $type');
    }
    state.version++;
  }

  // ───────────────────────── Dhoma e pritjes ─────────────────────────

  void _join(String id, String name, bool isBot) {
    final existing = state.playerById(id);
    if (existing != null) {
      existing.connected = true;
      if (name.isNotEmpty) existing.name = name;
      return;
    }
    if (state.phase != Phase.lobby) throw GameError('Loja ka filluar.');
    if (state.players.length >= maxPlayers) throw GameError('Dhoma është plot (6 lojtarë).');
    final used = state.players.map((p) => p.color).toSet();
    final color = List.generate(maxPlayers, (i) => i).firstWhere((c) => !used.contains(c));
    final clean = name.isEmpty ? 'Lojtar ${state.players.length + 1}' : (name.length > 16 ? name.substring(0, 16) : name);
    state.players.add(Player(id: id, name: clean, color: color, isBot: isBot, money: state.settings.startMoney));
    _log('$clean hyri në dhomë.');
  }

  void _leave(String id) {
    final p = state.playerById(id);
    if (p == null) return;
    if (state.phase == Phase.lobby) {
      if (id == state.hostId) return;
      state.players.remove(p);
      _log('${p.name} doli nga dhoma.');
    } else {
      p.connected = false;
      _log('${p.name} u shkëput.');
    }
  }

  void _addBot() {
    _requirePhase(Phase.lobby);
    final usedNames = state.players.map((p) => p.name).toSet();
    final name = botNames.firstWhere((n) => !usedNames.contains(n), orElse: () => 'Bot');
    _botCounter++;
    _join('bot-${now()}-$_botCounter', name, true);
  }

  void _removePlayer(String target) {
    _requirePhase(Phase.lobby);
    if (target == state.hostId) throw GameError('Host-i nuk mund të largohet.');
    state.players.removeWhere((p) => p.id == target);
  }

  void _start(String by) {
    _requireHost(by);
    _requirePhase(Phase.lobby);
    if (state.players.length < 2) throw GameError('Duhen të paktën 2 lojtarë.');
    for (final p in state.players) {
      p.money = state.settings.startMoney;
      p.position = 0;
    }
    state.chanceOrder = List.generate(chanceCards.length, (i) => i)..shuffle(rng);
    state.chestOrder = List.generate(chestCards.length, (i) => i)..shuffle(rng);
    state.current = rng.nextInt(state.players.length);
    state.phase = Phase.playing;
    state.stage = Stage.roll;
    state.startedAt = now();
    state.turnStartedAt = now();
    _log('Loja filloi! E para e ka ${state.currentPlayer.name}.');
  }

  // ───────────────────────── Zarat dhe lëvizja ─────────────────────────

  void _roll(String by) {
    final p = _requireTurn(by, Stage.roll);
    final a = rng.nextInt(6) + 1, b = rng.nextInt(6) + 1;
    state.dice = [a, b];
    state.lastCard = null;
    final isDouble = a == b;
    _log('${p.name} hodhi $a + $b.');

    if (p.inJail) {
      state.rollAgain = false;
      if (isDouble) {
        p.inJail = false;
        p.jailTurns = 0;
        _log('${p.name} doli nga burgi me dyshe.');
        _move(p, a + b);
      } else {
        p.jailTurns++;
        if (p.jailTurns >= 3) {
          p.inJail = false;
          p.jailTurns = 0;
          _log('${p.name} paguan €$jailFine dhe del nga burgi.');
          _charge(p, jailFine, null);
          _move(p, a + b);
        } else {
          _log('${p.name} mbetet në burg.');
        }
      }
      _afterMove();
      return;
    }

    if (isDouble) {
      state.doubles++;
      if (state.doubles >= 3) {
        _log('Tri dyshe radhazi! ${p.name} shkon në burg.');
        _sendToJail(p);
        _afterMove();
        return;
      }
    }
    state.rollAgain = isDouble;
    _move(p, a + b);
    _afterMove();
  }

  void _move(Player p, int steps, {int stationMult = 1, bool utility10 = false}) {
    final target = (p.position + steps) % 40;
    if (p.position + steps >= 40) {
      p.money += goSalary;
      _log('${p.name} kaloi Fillimin: +€$goSalary.');
    }
    p.position = target;
    _land(p, stationMult: stationMult, utility10: utility10);
  }

  void _land(Player p, {int stationMult = 1, bool utility10 = false}) {
    final tile = board[p.position];
    switch (tile.type) {
      case TileType.go:
      case TileType.jail:
        break;
      case TileType.parking:
        if (state.settings.freeParkingPot && state.pot > 0) {
          p.money += state.pot;
          _log('${p.name} mori €${state.pot} te Pushim në Kafe.');
          state.pot = 0;
        }
      case TileType.goToJail:
        _log('${p.name} shkon në burg.');
        _sendToJail(p);
      case TileType.tax:
        _log('${p.name} paguan ${tile.name}: €${tile.tax}.');
        _charge(p, tile.tax, null);
      case TileType.chance:
        _drawCard(p, 'chance');
      case TileType.chest:
        _drawCard(p, 'chest');
      case TileType.property:
      case TileType.station:
      case TileType.utility:
        _landOwnable(p, tile, stationMult, utility10);
    }
  }

  void _landOwnable(Player p, Tile tile, int stationMult, bool utility10) {
    {
        final ownerId = state.owners[tile.index];
        if (ownerId == null) {
          state.pendingTile = tile.index;
          return;
        }
        if (ownerId == p.id) return;
        if (state.mortgaged.contains(tile.index)) {
          _log('${tile.name} është me hipotekë: s\'paguhet qira.');
          return;
        }
        final owner = state.playerById(ownerId)!;
        if (owner.inJail && !state.settings.jailRent) {
          _log('${owner.name} është në burg: s\'merr qira.');
          return;
        }
        final rent = rentFor(tile.index, diceSum: state.dice[0] + state.dice[1], stationMult: stationMult, utility10: utility10);
        _log('${p.name} i paguan ${owner.name} €$rent qira për ${tile.name}.');
        _charge(p, rent, owner.id);
    }
  }

  int rentFor(int tileIndex, {required int diceSum, int stationMult = 1, bool utility10 = false}) {
    final tile = board[tileIndex];
    final ownerId = state.owners[tileIndex];
    if (ownerId == null) return 0;
    switch (tile.type) {
      case TileType.property:
        {
          final h = state.houses[tileIndex] ?? 0;
          if (h > 0) return tile.rents[h];
          return tile.rents[0] * (ownsGroup(ownerId, tile.group) ? 2 : 1);
        }
      case TileType.station:
        {
          final n = tilesOfType(TileType.station).where((i) => state.owners[i] == ownerId).length;
          return (25 << (n - 1)) * stationMult;
        }
      case TileType.utility:
        {
          final n = tilesOfType(TileType.utility).where((i) => state.owners[i] == ownerId).length;
          return diceSum * (utility10 || n == 2 ? 10 : 4);
        }
      default:
        return 0;
    }
  }

  bool ownsGroup(String playerId, int group) => groupTiles(group).every((i) => state.owners[i] == playerId);

  void _sendToJail(Player p) {
    p.position = jailIndex;
    p.inJail = true;
    p.jailTurns = 0;
    state.rollAgain = false;
    state.doubles = 0;
  }

  void _drawCard(Player p, String deck) {
    final GameCard card;
    if (deck == 'chance') {
      card = chanceCards[state.chanceOrder[state.chanceIdx]];
      state.chanceIdx = (state.chanceIdx + 1) % state.chanceOrder.length;
    } else {
      card = chestCards[state.chestOrder[state.chestIdx]];
      state.chestIdx = (state.chestIdx + 1) % state.chestOrder.length;
    }
    state.lastCard = LastCard(deck, card.text, p.id);
    _log('${deck == 'chance' ? 'Fati' : 'Kasa e Lagjes'}: ${card.text}');
    final others = [for (final o in state.activePlayers) if (o.id != p.id) o];
    switch (card.kind) {
      case CardKind.money:
        if (card.value >= 0) {
          p.money += card.value;
        } else {
          _charge(p, -card.value, null);
        }
      case CardKind.moveTo:
        _move(p, (card.value - p.position + 40) % 40);
      case CardKind.moveBack:
        p.position = (p.position - card.value + 40) % 40;
        _land(p);
      case CardKind.goToJail:
        _sendToJail(p);
      case CardKind.jailFree:
        p.jailCards++;
      case CardKind.collectEach:
        for (final o in others) {
          _forcePay(o, card.value, p.id);
        }
      case CardKind.payEach:
        for (final o in others) {
          _charge(p, card.value, o.id);
        }
      case CardKind.repairs:
        _repairs(p, card);
      case CardKind.nearestStation:
        _move(p, _stepsToNext(p.position, TileType.station), stationMult: 2);
      case CardKind.nearestUtility:
        _move(p, _stepsToNext(p.position, TileType.utility), utility10: true);
    }
  }

  void _repairs(Player p, GameCard card) {
    {
        var houses = 0, hotels = 0;
        for (final t in state.tilesOf(p.id)) {
          final h = state.houses[t] ?? 0;
          if (h == 5) {
            hotels++;
          } else {
            houses += h;
          }
        }
        final cost = houses * card.value + hotels * card.value2;
        if (cost > 0) _charge(p, cost, null);
    }
  }

  int _stepsToNext(int from, TileType type) {
    for (var s = 1; s <= 40; s++) {
      if (board[(from + s) % 40].type == type) return s;
    }
    return 0;
  }

  void _afterMove() {
    if (state.debt != null) {
      state.stage = Stage.debt;
    } else {
      _nextStage();
    }
  }

  void _nextStage() {
    if (state.pendingTile != null) {
      state.stage = Stage.buy;
    } else if (state.rollAgain && !state.currentPlayer.inJail && !state.currentPlayer.bankrupt) {
      state.stage = Stage.roll;
    } else {
      state.stage = Stage.end;
    }
  }

  // ───────────────────────── Pagesat ─────────────────────────

  /// Paguan shumën; nëse s'ka para mjaftueshëm, krijohet borxh.
  void _charge(Player payer, int amount, String? toId) {
    if (amount <= 0) return;
    final debt = state.debt;
    if (debt != null && debt.playerId == payer.id) {
      debt.items.add(DebtItem(toId, amount));
      return;
    }
    if (payer.money >= amount) {
      _transfer(payer, amount, toId);
    } else {
      state.debt = Debt(payer.id, [DebtItem(toId, amount)]);
      _log('${payer.name} s\'ka para mjaftueshëm: borxh €$amount.');
    }
  }

  void _transfer(Player payer, int amount, String? toId) {
    payer.money -= amount;
    if (toId == null) {
      if (state.settings.freeParkingPot) state.pot += amount;
    } else {
      state.playerById(toId)?.money += amount;
    }
  }

  /// Për lojtarë që nuk janë në radhë (p.sh. "çdo lojtar të jep €20"):
  /// shesin/vendosin hipotekë automatikisht, ose falimentojnë.
  void _forcePay(Player payer, int amount, String toId) {
    if (payer.money < amount) _autoLiquidate(payer, amount);
    if (payer.money >= amount) {
      _transfer(payer, amount, toId);
    } else {
      _bankruptTo(payer, toId);
    }
  }

  void _autoLiquidate(Player p, int target) {
    var guard = 0;
    while (p.money < target && guard++ < 200) {
      final sellable = sellableTiles(p.id);
      if (sellable.isNotEmpty) {
        _doSell(p, sellable.first);
        continue;
      }
      final mort = mortgageableTiles(p.id);
      if (mort.isNotEmpty) {
        _doMortgage(p, mort.first);
        continue;
      }
      break;
    }
  }

  void _payDebt(String by) {
    final debt = state.debt;
    if (debt == null || debt.playerId != by) throw GameError('Nuk ke borxh.');
    final p = state.playerById(by)!;
    if (p.money < debt.total) throw GameError('Të duhen edhe €${debt.total - p.money}. Shit ndërtesa ose vendos hipotekë.');
    for (final item in debt.items) {
      _transfer(p, item.amount, item.to);
    }
    state.debt = null;
    _log('${p.name} e pagoi borxhin.');
    _nextStage();
  }

  void _declareBankrupt(String by) {
    final debt = state.debt;
    if (debt == null || debt.playerId != by) throw GameError('Mund të falimentosh vetëm kur ke borxh.');
    final p = state.playerById(by)!;
    String? creditor;
    var best = 0;
    for (final i in debt.items) {
      if (i.to != null && i.amount > best) {
        best = i.amount;
        creditor = i.to;
      }
    }
    state.debt = null;
    _bankruptTo(p, creditor);
    if (state.phase == Phase.playing && state.currentPlayer.id == p.id) _advanceTurn();
  }

  void _bankruptTo(Player p, String? toId) {
    // Ndërtesat i kthehen bankës me gjysmë çmimi.
    for (final t in state.tilesOf(p.id)) {
      final h = state.houses[t] ?? 0;
      if (h > 0) {
        p.money += h * board[t].houseCost ~/ 2;
        if (h == 5) {
          state.hotelsLeft++;
        } else {
          state.housesLeft += h;
        }
        state.houses.remove(t);
      }
    }
    final creditor = state.playerById(toId);
    if (creditor != null) {
      creditor.money += p.money;
      creditor.jailCards += p.jailCards;
      for (final t in state.tilesOf(p.id)) {
        state.owners[t] = creditor.id;
      }
      _log('${p.name} falimentoi. Gjithçka i kalon ${creditor.name}.');
    } else {
      for (final t in state.tilesOf(p.id)) {
        state.owners.remove(t);
        state.mortgaged.remove(t);
      }
      _log('${p.name} falimentoi. Pronat i kthehen bankës.');
    }
    p.money = 0;
    p.jailCards = 0;
    p.bankrupt = true;
    if (state.trade != null && (state.trade!.from == p.id || state.trade!.to == p.id)) state.trade = null;
    _checkWinner();
  }

  void _checkWinner() {
    final alive = state.activePlayers;
    if (alive.length == 1 && state.phase == Phase.playing) {
      state.phase = Phase.finished;
      state.winnerId = alive.first.id;
      _log('${alive.first.name} fitoi lojën!');
    }
  }

  int netWorth(Player p) {
    var w = p.money;
    for (final t in state.tilesOf(p.id)) {
      final tile = board[t];
      w += state.mortgaged.contains(t) ? tile.mortgageValue : tile.price;
      w += (state.houses[t] ?? 0) * tile.houseCost;
    }
    return w;
  }

  void _endByTime() {
    _requirePhase(Phase.playing);
    final alive = state.activePlayers..sort((a, b) => netWorth(b).compareTo(netWorth(a)));
    state.phase = Phase.finished;
    state.winnerId = alive.first.id;
    _log('Koha mbaroi! ${alive.first.name} fitoi me pasurinë më të madhe.');
  }

  // ───────────────────────── Blerja dhe ankandi ─────────────────────────

  void _buy(String by) {
    final p = _requireTurn(by, Stage.buy);
    final t = board[state.pendingTile!];
    if (p.money < t.price) throw GameError('S\'ke para mjaftueshëm për ${t.name}.');
    p.money -= t.price;
    state.owners[t.index] = p.id;
    state.pendingTile = null;
    _log('${p.name} bleu ${t.name} për €${t.price}.');
    _nextStage();
  }

  void _decline(String by) {
    final p = _requireTurn(by, Stage.buy);
    final t = state.pendingTile!;
    if (state.settings.auctions && state.activePlayers.length > 1) {
      state.auction = Auction(tile: t);
      state.stage = Stage.auction;
      _log('${p.name} nuk e bleu ${board[t].name}. Fillon ankandi!');
    } else {
      state.pendingTile = null;
      _nextStage();
    }
  }

  void _bid(String by, int amount) {
    final a = _requireAuction();
    final p = _requireBidder(by);
    if (amount <= a.highBid) throw GameError('Oferta duhet të jetë mbi €${a.highBid}.');
    if (amount > p.money) throw GameError('S\'ke aq para.');
    a.highBid = amount;
    a.highBidder = by;
    _log('${p.name} ofroi €$amount.');
    _checkAuctionEnd();
  }

  void _passAuction(String by) {
    final a = _requireAuction();
    final p = _requireBidder(by);
    if (a.highBidder == by) throw GameError('Ti ke ofertën më të lartë.');
    a.passed.add(by);
    _log('${p.name} hoqi dorë.');
    _checkAuctionEnd();
  }

  List<String> auctionWaitingOn() {
    final a = state.auction;
    if (a == null) return [];
    return [for (final p in state.activePlayers) if (!a.passed.contains(p.id) && p.id != a.highBidder) p.id];
  }

  void _checkAuctionEnd() {
    final a = state.auction!;
    if (auctionWaitingOn().isNotEmpty) return;
    final tile = board[a.tile];
    final winner = state.playerById(a.highBidder);
    if (winner != null) {
      winner.money -= a.highBid;
      state.owners[a.tile] = winner.id;
      _log('${winner.name} fitoi ankandin: ${tile.name} për €${a.highBid}.');
    } else {
      _log('Askush nuk e bleu ${tile.name}.');
    }
    state.auction = null;
    state.pendingTile = null;
    _nextStage();
  }

  Auction _requireAuction() {
    if (state.phase != Phase.playing || state.stage != Stage.auction || state.auction == null) {
      throw GameError('Nuk ka ankand.');
    }
    return state.auction!;
  }

  Player _requireBidder(String by) {
    final p = state.playerById(by);
    if (p == null || p.bankrupt) throw GameError('Nuk merr pjesë.');
    if (state.auction!.passed.contains(by)) throw GameError('Ke hequr dorë nga ky ankand.');
    return p;
  }

  // ───────────────────────── Ndërtimi dhe hipoteka ─────────────────────────

  Player _requireManager(String by) {
    if (state.phase != Phase.playing) throw GameError('Loja nuk është në lojë.');
    final p = state.playerById(by);
    if (p == null || p.bankrupt) throw GameError('Lojtar i panjohur.');
    final isTurn = state.currentPlayer.id == by && state.stage != Stage.auction;
    final inDebt = state.debt?.playerId == by;
    if (!isTurn && !inDebt) throw GameError('Mund ta bësh këtë vetëm në radhën tënde.');
    return p;
  }

  int groupMinHouses(int group) => groupTiles(group).map((i) => state.houses[i] ?? 0).reduce(min);
  int groupMaxHouses(int group) => groupTiles(group).map((i) => state.houses[i] ?? 0).reduce(max);

  String? whyCantBuild(String playerId, int tile) {
    final t = board[tile];
    if (t.type != TileType.property) return 'Vetëm në qytete/lagje.';
    if (state.owners[tile] != playerId) return 'Nuk është e jotja.';
    if (!ownsGroup(playerId, t.group)) return 'Të duhet i gjithë grupi ${groupNames[t.group]}.';
    if (groupTiles(t.group).any(state.mortgaged.contains)) return 'Një pronë e grupit është me hipotekë.';
    final h = state.houses[tile] ?? 0;
    if (h >= 5) return 'Ka hotel.';
    if (h > groupMinHouses(t.group)) return 'Ndërto njëtrajtshëm në grup.';
    if (h == 4 && state.hotelsLeft <= 0) return 'Banka s\'ka më hotele.';
    if (h < 4 && state.housesLeft <= 0) return 'Banka s\'ka më shtëpi.';
    final p = state.playerById(playerId)!;
    if (p.money < t.houseCost) return 'S\'ke para mjaftueshëm.';
    return null;
  }

  void _build(String by, int tile) {
    final p = _requireManager(by);
    final why = whyCantBuild(by, tile);
    if (why != null) throw GameError(why);
    final t = board[tile];
    final h = state.houses[tile] ?? 0;
    p.money -= t.houseCost;
    if (h == 4) {
      state.hotelsLeft--;
      state.housesLeft += 4;
    } else {
      state.housesLeft--;
    }
    state.houses[tile] = h + 1;
    _log('${p.name} ndërtoi ${h == 4 ? 'hotel' : 'shtëpi'} te ${t.name}.');
  }

  List<int> sellableTiles(String playerId) => [
        for (final t in state.tilesOf(playerId))
          if ((state.houses[t] ?? 0) > 0 &&
              (state.houses[t] ?? 0) == groupMaxHouses(board[t].group) &&
              !((state.houses[t] ?? 0) == 5 && state.housesLeft < 4))
            t
      ];

  List<int> mortgageableTiles(String playerId) => [
        for (final t in state.tilesOf(playerId))
          if (!state.mortgaged.contains(t) &&
              (board[t].type != TileType.property || groupMaxHouses(board[t].group) == 0))
            t
      ];

  void _sell(String by, int tile) {
    final p = _requireManager(by);
    if (!sellableTiles(by).contains(tile)) throw GameError('S\'mund të shitet ndërtesë këtu (shit njëtrajtshëm).');
    _doSell(p, tile);
  }

  void _doSell(Player p, int tile) {
    final t = board[tile];
    final h = state.houses[tile]!;
    if (h == 5) {
      state.hotelsLeft++;
      state.housesLeft -= 4;
    } else {
      state.housesLeft++;
    }
    if (h - 1 == 0) {
      state.houses.remove(tile);
    } else {
      state.houses[tile] = h - 1;
    }
    p.money += t.houseCost ~/ 2;
    _log('${p.name} shiti një ${h == 5 ? 'hotel' : 'shtëpi'} te ${t.name}.');
  }

  void _mortgage(String by, int tile) {
    final p = _requireManager(by);
    if (!mortgageableTiles(by).contains(tile)) throw GameError('S\'mund të vendoset hipotekë (shit ndërtesat e grupit më parë).');
    _doMortgage(p, tile);
  }

  void _doMortgage(Player p, int tile) {
    state.mortgaged.add(tile);
    p.money += board[tile].mortgageValue;
    _log('${p.name} vendosi hipotekë te ${board[tile].name} (+€${board[tile].mortgageValue}).');
  }

  void _unmortgage(String by, int tile) {
    final p = _requireManager(by);
    if (state.owners[tile] != by || !state.mortgaged.contains(tile)) throw GameError('Kjo pronë nuk është me hipotekë.');
    final cost = board[tile].unmortgageCost;
    if (p.money < cost) throw GameError('Të duhen €$cost.');
    p.money -= cost;
    state.mortgaged.remove(tile);
    _log('${p.name} e liroi ${board[tile].name} nga hipoteka.');
  }

  // ───────────────────────── Burgu ─────────────────────────

  void _payJail(String by) {
    final p = _requireTurn(by, Stage.roll);
    if (!p.inJail) throw GameError('Nuk je në burg.');
    if (p.money < jailFine) throw GameError('S\'ke €$jailFine.');
    _transfer(p, jailFine, null);
    p.inJail = false;
    p.jailTurns = 0;
    _log('${p.name} pagoi €$jailFine dhe doli nga burgu.');
  }

  void _useJailCard(String by) {
    final p = _requireTurn(by, Stage.roll);
    if (!p.inJail || p.jailCards <= 0) throw GameError('S\'ke kartë për të dalë nga burgu.');
    p.jailCards--;
    p.inJail = false;
    p.jailTurns = 0;
    _log('${p.name} përdori kartën dhe doli nga burgu.');
  }

  // ───────────────────────── Tregtia ─────────────────────────

  void _proposeTrade(String by, Map<String, dynamic> a) {
    final p = state.playerById(by);
    if (state.phase != Phase.playing || p == null) throw GameError('Nuk mund të tregtosh tani.');
    if (state.currentPlayer.id != by || (state.stage != Stage.roll && state.stage != Stage.end)) {
      throw GameError('Mund të ofrosh tregti vetëm në radhën tënde.');
    }
    if (state.trade != null) throw GameError('Ka tashmë një ofertë në pritje.');
    final offer = TradeOffer(
      from: by,
      to: a['to'] as String,
      giveTiles: (a['giveTiles'] as List? ?? []).cast<int>(),
      getTiles: (a['getTiles'] as List? ?? []).cast<int>(),
      giveMoney: a['giveMoney'] as int? ?? 0,
      getMoney: a['getMoney'] as int? ?? 0,
    );
    _validateTrade(offer);
    state.trade = offer;
    _log('${p.name} i ofroi tregti ${state.playerById(offer.to)!.name}.');
  }

  void _validateTrade(TradeOffer o) {
    final from = state.playerById(o.from), to = state.playerById(o.to);
    if (from == null || to == null || to.bankrupt || from.id == to.id) throw GameError('Lojtar i pavlefshëm.');
    if (o.giveTiles.isEmpty && o.getTiles.isEmpty && o.giveMoney == 0 && o.getMoney == 0) throw GameError('Oferta është bosh.');
    if (o.giveMoney < 0 || o.getMoney < 0) throw GameError('Shumë e pavlefshme.');
    if (o.giveMoney > from.money) throw GameError('${from.name} s\'ka €${o.giveMoney}.');
    if (o.getMoney > to.money) throw GameError('${to.name} s\'ka €${o.getMoney}.');
    for (final t in o.giveTiles) {
      if (state.owners[t] != from.id) throw GameError('${board[t].name} nuk është e ${from.name}.');
    }
    for (final t in o.getTiles) {
      if (state.owners[t] != to.id) throw GameError('${board[t].name} nuk është e ${to.name}.');
    }
    for (final t in [...o.giveTiles, ...o.getTiles]) {
      if (board[t].type == TileType.property && groupMaxHouses(board[t].group) > 0) {
        throw GameError('Shit ndërtesat e grupit para se ta tregtosh ${board[t].name}.');
      }
    }
  }

  void _acceptTrade(String by) {
    final o = state.trade;
    if (o == null || o.to != by) throw GameError('Nuk ke ofertë.');
    _validateTrade(o);
    final from = state.playerById(o.from)!, to = state.playerById(o.to)!;
    for (final t in o.giveTiles) {
      state.owners[t] = to.id;
    }
    for (final t in o.getTiles) {
      state.owners[t] = from.id;
    }
    from.money += o.getMoney - o.giveMoney;
    to.money += o.giveMoney - o.getMoney;
    state.trade = null;
    _log('${to.name} e pranoi tregtinë me ${from.name}.');
  }

  void _rejectTrade(String by) {
    final o = state.trade;
    if (o == null || o.to != by) throw GameError('Nuk ke ofertë.');
    state.trade = null;
    _log('${state.playerById(by)!.name} e refuzoi tregtinë.');
  }

  void _cancelTrade(String by) {
    final o = state.trade;
    if (o == null || o.from != by) throw GameError('Nuk ke ofertë për ta anuluar.');
    state.trade = null;
  }

  // ───────────────────────── Radha ─────────────────────────

  void _endTurn(String by) {
    _requireTurn(by, Stage.end);
    _advanceTurn();
  }

  void _advanceTurn() {
    if (state.phase != Phase.playing) return;
    state.trade = null;
    state.doubles = 0;
    state.rollAgain = false;
    state.pendingTile = null;
    state.auction = null;
    var i = state.current;
    for (var k = 0; k < state.players.length; k++) {
      i = (i + 1) % state.players.length;
      if (!state.players[i].bankrupt) break;
    }
    state.current = i;
    state.stage = Stage.roll;
    state.turnStartedAt = now();
    _log('Radha e ${state.currentPlayer.name}.');
  }

  // ───────────────────────── Ndihmëse ─────────────────────────

  void _requireHost(String by) {
    if (by != state.hostId) throw GameError('Vetëm host-i mund ta bëjë këtë.');
  }

  void _requirePhase(Phase ph) {
    if (state.phase != ph) throw GameError(ph == Phase.lobby ? 'Loja ka filluar.' : 'Loja nuk ka filluar.');
  }

  Player _requireTurn(String by, Stage stage) {
    _requirePhase(Phase.playing);
    if (state.currentPlayer.id != by) throw GameError('Nuk është radha jote.');
    if (state.stage != stage) throw GameError('Jo tani.');
    return state.currentPlayer;
  }

  void _log(String msg) {
    state.log.add(msg);
    if (state.log.length > 60) state.log.removeRange(0, state.log.length - 60);
  }
}

/// Kush duhet të veprojë tani (për kohëmatësin dhe për botët).
List<String> playersToAct(GameState s) {
  if (s.phase != Phase.playing) return [];
  final ids = <String>[];
  switch (s.stage) {
    case Stage.roll:
    case Stage.buy:
    case Stage.end:
      ids.add(s.currentPlayer.id);
    case Stage.debt:
      if (s.debt != null) ids.add(s.debt!.playerId);
    case Stage.auction:
      {
        final a = s.auction;
        if (a != null) {
          for (final p in s.activePlayers) {
            if (!a.passed.contains(p.id) && p.id != a.highBidder) ids.add(p.id);
          }
        }
      }
  }
  if (s.trade != null && !ids.contains(s.trade!.to)) ids.add(s.trade!.to);
  return ids;
}
