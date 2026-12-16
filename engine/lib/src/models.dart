/// Gjendja e lojës. Mbahet vetëm te host-i (serveri ose telefoni host)
/// dhe u dërgohet të gjithëve si JSON pas çdo veprimi.

class Player {
  final String id;
  String name;
  int color;
  int money;
  int position;
  bool inJail;
  int jailTurns;
  int jailCards;
  bool bankrupt;
  bool isBot;
  bool connected;

  Player({
    required this.id,
    required this.name,
    required this.color,
    this.money = 1500,
    this.position = 0,
    this.inJail = false,
    this.jailTurns = 0,
    this.jailCards = 0,
    this.bankrupt = false,
    this.isBot = false,
    this.connected = true,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'color': color,
        'money': money,
        'position': position,
        'inJail': inJail,
        'jailTurns': jailTurns,
        'jailCards': jailCards,
        'bankrupt': bankrupt,
        'isBot': isBot,
        'connected': connected,
      };

  factory Player.fromJson(Map<String, dynamic> j) => Player(
        id: j['id'] as String,
        name: j['name'] as String,
        color: j['color'] as int,
        money: j['money'] as int,
        position: j['position'] as int,
        inJail: j['inJail'] as bool,
        jailTurns: j['jailTurns'] as int,
        jailCards: j['jailCards'] as int,
        bankrupt: j['bankrupt'] as bool,
        isBot: j['isBot'] as bool,
        connected: j['connected'] as bool,
      );
}

class GameSettings {
  int startMoney;
  bool auctions;
  bool freeParkingPot;
  int turnSeconds; // 0 = pa limit
  bool jailRent;
  int timeLimitMinutes; // 0 = pa limit (lojë e shpejtë kur > 0)

  GameSettings({
    this.startMoney = 1500,
    this.auctions = true,
    this.freeParkingPot = false,
    this.turnSeconds = 60,
    this.jailRent = true,
    this.timeLimitMinutes = 0,
  });

  Map<String, dynamic> toJson() => {
        'startMoney': startMoney,
        'auctions': auctions,
        'freeParkingPot': freeParkingPot,
        'turnSeconds': turnSeconds,
        'jailRent': jailRent,
        'timeLimitMinutes': timeLimitMinutes,
      };

  factory GameSettings.fromJson(Map<String, dynamic> j) => GameSettings(
        startMoney: j['startMoney'] as int,
        auctions: j['auctions'] as bool,
        freeParkingPot: j['freeParkingPot'] as bool,
        turnSeconds: j['turnSeconds'] as int,
        jailRent: j['jailRent'] as bool,
        timeLimitMinutes: j['timeLimitMinutes'] as int,
      );
}

enum Phase { lobby, playing, finished }

/// Hapi brenda radhës së lojtarit aktual.
enum Stage {
  roll, // duhet të hedhë zarat
  buy, // vendos: blej apo jo
  auction, // ankand në vazhdim
  debt, // ka borxh që duhet ta paguajë
  end, // mund ta përfundojë radhën
}

class Auction {
  final int tile;
  int highBid;
  String? highBidder;
  final Set<String> passed;

  Auction({required this.tile, this.highBid = 0, this.highBidder, Set<String>? passed})
      : passed = passed ?? <String>{};

  Map<String, dynamic> toJson() =>
      {'tile': tile, 'highBid': highBid, 'highBidder': highBidder, 'passed': passed.toList()};

  factory Auction.fromJson(Map<String, dynamic> j) => Auction(
        tile: j['tile'] as int,
        highBid: j['highBid'] as int,
        highBidder: j['highBidder'] as String?,
        passed: (j['passed'] as List).cast<String>().toSet(),
      );
}

class TradeOffer {
  final String from;
  final String to;
  final List<int> giveTiles; // nga "from" te "to"
  final List<int> getTiles; // nga "to" te "from"
  final int giveMoney;
  final int getMoney;

  TradeOffer({
    required this.from,
    required this.to,
    this.giveTiles = const [],
    this.getTiles = const [],
    this.giveMoney = 0,
    this.getMoney = 0,
  });

  Map<String, dynamic> toJson() => {
        'from': from,
        'to': to,
        'giveTiles': giveTiles,
        'getTiles': getTiles,
        'giveMoney': giveMoney,
        'getMoney': getMoney,
      };

  factory TradeOffer.fromJson(Map<String, dynamic> j) => TradeOffer(
        from: j['from'] as String,
        to: j['to'] as String,
        giveTiles: (j['giveTiles'] as List).cast<int>(),
        getTiles: (j['getTiles'] as List).cast<int>(),
        giveMoney: j['giveMoney'] as int,
        getMoney: j['getMoney'] as int,
      );
}

/// Një pjesë borxhi: "to" = id e lojtarit, ose null për bankën.
class DebtItem {
  final String? to;
  final int amount;
  DebtItem(this.to, this.amount);
  Map<String, dynamic> toJson() => {'to': to, 'amount': amount};
  factory DebtItem.fromJson(Map<String, dynamic> j) => DebtItem(j['to'] as String?, j['amount'] as int);
}

class Debt {
  final String playerId;
  final List<DebtItem> items;
  Debt(this.playerId, this.items);
  int get total => items.fold(0, (s, i) => s + i.amount);
  Map<String, dynamic> toJson() => {'playerId': playerId, 'items': [for (final i in items) i.toJson()]};
  factory Debt.fromJson(Map<String, dynamic> j) => Debt(
        j['playerId'] as String,
        [for (final i in j['items'] as List) DebtItem.fromJson((i as Map).cast<String, dynamic>())],
      );
}

class LastCard {
  final String deck; // 'chance' ose 'chest'
  final String text;
  final String playerId;
  LastCard(this.deck, this.text, this.playerId);
  Map<String, dynamic> toJson() => {'deck': deck, 'text': text, 'playerId': playerId};
  factory LastCard.fromJson(Map<String, dynamic> j) =>
      LastCard(j['deck'] as String, j['text'] as String, j['playerId'] as String);
}

class GameState {
  String hostId;
  Phase phase;
  GameSettings settings;
  List<Player> players;
  int current;
  Stage stage;
  List<int> dice;
  int doubles;
  bool rollAgain;
  int? pendingTile;
  Auction? auction;
  TradeOffer? trade;
  Debt? debt;
  Map<int, String> owners;
  Map<int, int> houses; // 1–4 shtëpi, 5 = hotel
  Set<int> mortgaged;
  int pot;
  int housesLeft;
  int hotelsLeft;
  List<int> chanceOrder;
  List<int> chestOrder;
  int chanceIdx;
  int chestIdx;
  LastCard? lastCard;
  List<String> log;
  String? winnerId;
  int startedAt; // ms
  int turnStartedAt; // ms
  int version;

  GameState({
    required this.hostId,
    this.phase = Phase.lobby,
    GameSettings? settings,
    List<Player>? players,
    this.current = 0,
    this.stage = Stage.roll,
    List<int>? dice,
    this.doubles = 0,
    this.rollAgain = false,
    this.pendingTile,
    this.auction,
    this.trade,
    this.debt,
    Map<int, String>? owners,
    Map<int, int>? houses,
    Set<int>? mortgaged,
    this.pot = 0,
    this.housesLeft = 32,
    this.hotelsLeft = 12,
    List<int>? chanceOrder,
    List<int>? chestOrder,
    this.chanceIdx = 0,
    this.chestIdx = 0,
    this.lastCard,
    List<String>? log,
    this.winnerId,
    this.startedAt = 0,
    this.turnStartedAt = 0,
    this.version = 0,
  })  : settings = settings ?? GameSettings(),
        players = players ?? [],
        dice = dice ?? [1, 1],
        owners = owners ?? {},
        houses = houses ?? {},
        mortgaged = mortgaged ?? {},
        chanceOrder = chanceOrder ?? [],
        chestOrder = chestOrder ?? [],
        log = log ?? [];

  Player get currentPlayer => players[current];

  Player? playerById(String? id) {
    if (id == null) return null;
    for (final p in players) {
      if (p.id == id) return p;
    }
    return null;
  }

  List<Player> get activePlayers => [for (final p in players) if (!p.bankrupt) p];

  List<int> tilesOf(String playerId) =>
      [for (final e in owners.entries) if (e.value == playerId) e.key]..sort();

  Map<String, dynamic> toJson() => {
        'hostId': hostId,
        'phase': phase.name,
        'settings': settings.toJson(),
        'players': [for (final p in players) p.toJson()],
        'current': current,
        'stage': stage.name,
        'dice': dice,
        'doubles': doubles,
        'rollAgain': rollAgain,
        'pendingTile': pendingTile,
        'auction': auction?.toJson(),
        'trade': trade?.toJson(),
        'debt': debt?.toJson(),
        'owners': {for (final e in owners.entries) '${e.key}': e.value},
        'houses': {for (final e in houses.entries) '${e.key}': e.value},
        'mortgaged': mortgaged.toList(),
        'pot': pot,
        'housesLeft': housesLeft,
        'hotelsLeft': hotelsLeft,
        'chanceOrder': chanceOrder,
        'chestOrder': chestOrder,
        'chanceIdx': chanceIdx,
        'chestIdx': chestIdx,
        'lastCard': lastCard?.toJson(),
        'log': log,
        'winnerId': winnerId,
        'startedAt': startedAt,
        'turnStartedAt': turnStartedAt,
        'version': version,
      };

  factory GameState.fromJson(Map<String, dynamic> j) {
    Map<String, dynamic>? m(String k) => (j[k] as Map?)?.cast<String, dynamic>();
    return GameState(
      hostId: j['hostId'] as String,
      phase: Phase.values.byName(j['phase'] as String),
      settings: GameSettings.fromJson(m('settings')!),
      players: [for (final p in j['players'] as List) Player.fromJson((p as Map).cast<String, dynamic>())],
      current: j['current'] as int,
      stage: Stage.values.byName(j['stage'] as String),
      dice: (j['dice'] as List).cast<int>(),
      doubles: j['doubles'] as int,
      rollAgain: j['rollAgain'] as bool,
      pendingTile: j['pendingTile'] as int?,
      auction: m('auction') == null ? null : Auction.fromJson(m('auction')!),
      trade: m('trade') == null ? null : TradeOffer.fromJson(m('trade')!),
      debt: m('debt') == null ? null : Debt.fromJson(m('debt')!),
      owners: {for (final e in m('owners')!.entries) int.parse(e.key): e.value as String},
      houses: {for (final e in m('houses')!.entries) int.parse(e.key): e.value as int},
      mortgaged: (j['mortgaged'] as List).cast<int>().toSet(),
      pot: j['pot'] as int,
      housesLeft: j['housesLeft'] as int,
      hotelsLeft: j['hotelsLeft'] as int,
      chanceOrder: (j['chanceOrder'] as List).cast<int>(),
      chestOrder: (j['chestOrder'] as List).cast<int>(),
      chanceIdx: j['chanceIdx'] as int,
      chestIdx: j['chestIdx'] as int,
      lastCard: m('lastCard') == null ? null : LastCard.fromJson(m('lastCard')!),
      log: (j['log'] as List).cast<String>(),
      winnerId: j['winnerId'] as String?,
      startedAt: j['startedAt'] as int,
      turnStartedAt: j['turnStartedAt'] as int,
      version: j['version'] as int,
    );
  }
}
