/// Tabela e lojës: 40 fusha, 22 prona në 8 grupe, 4 stacione, 2 shërbime.

enum TileType { go, property, station, utility, tax, chance, chest, jail, parking, goToJail }

class Tile {
  final int index;
  final String name;
  final TileType type;

  /// Grupi i ngjyrës 0–7 (vetëm për prona), përndryshe -1.
  final int group;
  final int price;

  /// Qiratë: [bazë, 1 shtëpi, 2, 3, 4, hotel] (vetëm për prona).
  final List<int> rents;
  final int houseCost;

  /// Shuma e tatimit (vetëm për fushat tatim).
  final int tax;

  /// Çelësi i ikonës që e vizaton app-i.
  final String icon;

  const Tile(
    this.index,
    this.name,
    this.type, {
    this.group = -1,
    this.price = 0,
    this.rents = const [],
    this.houseCost = 0,
    this.tax = 0,
    required this.icon,
  });

  bool get isOwnable =>
      type == TileType.property || type == TileType.station || type == TileType.utility;

  int get mortgageValue => price ~/ 2;

  /// Kostoja për ta liruar nga hipoteka: 50% + 10% kamatë.
  int get unmortgageCost => (mortgageValue * 1.1).ceil();
}

const List<String> groupNames = [
  'Kafe',
  'Qiell',
  'Rozë',
  'Portokalli',
  'E kuqe',
  'E verdhë',
  'Jeshile',
  'Blu',
];

const int jailIndex = 10;
const int goSalary = 200;
const int jailFine = 50;

const List<Tile> board = [
  Tile(0, 'FILLIMI', TileType.go, icon: 'start'),
  Tile(1, 'Dragash', TileType.property, group: 0, price: 60, rents: [2, 10, 30, 90, 160, 250], houseCost: 50, icon: 'peak'),
  Tile(2, 'Kasa e Lagjes', TileType.chest, icon: 'chest'),
  Tile(3, 'Shtërpcë', TileType.property, group: 0, price: 60, rents: [4, 20, 60, 180, 320, 450], houseCost: 50, icon: 'ski'),
  Tile(4, 'Tatim në të ardhura', TileType.tax, tax: 200, icon: 'tax'),
  Tile(5, 'Stacioni i Autobusëve', TileType.station, price: 200, icon: 'bus'),
  Tile(6, 'Kaçanik', TileType.property, group: 1, price: 100, rents: [6, 30, 90, 270, 400, 550], houseCost: 50, icon: 'rivers'),
  Tile(7, 'Fati', TileType.chance, icon: 'chance'),
  Tile(8, 'Hani i Elezit', TileType.property, group: 1, price: 100, rents: [6, 30, 90, 270, 400, 550], houseCost: 50, icon: 'factory'),
  Tile(9, 'Shtime', TileType.property, group: 1, price: 120, rents: [8, 40, 100, 300, 450, 600], houseCost: 50, icon: 'wheat'),
  Tile(10, 'BURGU', TileType.jail, icon: 'jail'),
  Tile(11, 'Malishevë', TileType.property, group: 2, price: 140, rents: [10, 50, 150, 450, 625, 750], houseCost: 100, icon: 'grapes'),
  Tile(12, 'KEDS · Rryma', TileType.utility, price: 150, icon: 'bolt'),
  Tile(13, 'Skenderaj', TileType.property, group: 2, price: 140, rents: [10, 50, 150, 450, 625, 750], houseCost: 100, icon: 'oak'),
  Tile(14, 'Podujevë', TileType.property, group: 2, price: 160, rents: [12, 60, 180, 500, 700, 900], houseCost: 100, icon: 'lake'),
  Tile(15, 'Stacioni i Trenit', TileType.station, price: 200, icon: 'train'),
  Tile(16, 'Vushtrri', TileType.property, group: 3, price: 180, rents: [14, 70, 200, 550, 750, 950], houseCost: 100, icon: 'bridge'),
  Tile(17, 'Kasa e Lagjes', TileType.chest, icon: 'chest'),
  Tile(18, 'Lipjan', TileType.property, group: 3, price: 180, rents: [14, 70, 200, 550, 750, 950], houseCost: 100, icon: 'barn'),
  Tile(19, 'Fushë Kosovë', TileType.property, group: 3, price: 200, rents: [16, 80, 220, 600, 800, 1000], houseCost: 100, icon: 'sunflower'),
  Tile(20, 'PUSHIM NË KAFE', TileType.parking, icon: 'coffee'),
  Tile(21, 'Mitrovicë', TileType.property, group: 4, price: 220, rents: [18, 90, 250, 700, 875, 1050], houseCost: 150, icon: 'pickaxe'),
  Tile(22, 'Fati', TileType.chance, icon: 'chance'),
  Tile(23, 'Gjilan', TileType.property, group: 4, price: 220, rents: [18, 90, 250, 700, 875, 1050], houseCost: 150, icon: 'apple'),
  Tile(24, 'Gjakovë', TileType.property, group: 4, price: 240, rents: [20, 100, 300, 750, 925, 1100], houseCost: 150, icon: 'clock'),
  Tile(25, 'Autostrada R7', TileType.station, price: 200, icon: 'road'),
  Tile(26, 'Ferizaj', TileType.property, group: 5, price: 260, rents: [22, 110, 330, 800, 975, 1150], houseCost: 150, icon: 'rails'),
  Tile(27, 'Pejë', TileType.property, group: 5, price: 260, rents: [22, 110, 330, 800, 975, 1150], houseCost: 150, icon: 'mountains'),
  Tile(28, 'Ujësjellësi', TileType.utility, price: 150, icon: 'drop'),
  Tile(29, 'Prizren', TileType.property, group: 5, price: 280, rents: [24, 120, 360, 850, 1025, 1200], houseCost: 150, icon: 'castle'),
  Tile(30, 'SHKO NË BURG', TileType.goToJail, icon: 'police'),
  Tile(31, 'Ulpiana', TileType.property, group: 6, price: 300, rents: [26, 130, 390, 900, 1100, 1275], houseCost: 200, icon: 'column'),
  Tile(32, 'Dardania', TileType.property, group: 6, price: 300, rents: [26, 130, 390, 900, 1100, 1275], houseCost: 200, icon: 'block'),
  Tile(33, 'Kasa e Lagjes', TileType.chest, icon: 'chest'),
  Tile(34, 'Sunny Hill', TileType.property, group: 6, price: 320, rents: [28, 150, 450, 1000, 1200, 1400], houseCost: 200, icon: 'sunhill'),
  Tile(35, 'Aeroporti i Prishtinës', TileType.station, price: 200, icon: 'plane'),
  Tile(36, 'Fati', TileType.chance, icon: 'chance'),
  Tile(37, 'Arbëria', TileType.property, group: 7, price: 350, rents: [35, 175, 500, 1100, 1300, 1500], houseCost: 200, icon: 'villa'),
  Tile(38, 'Taksa e luksit', TileType.tax, tax: 100, icon: 'diamond'),
  Tile(39, 'Bulevardi Nënë Tereza', TileType.property, group: 7, price: 400, rents: [50, 200, 600, 1400, 1700, 2000], houseCost: 200, icon: 'skyline'),
];

/// Indekset e fushave të një grupi ngjyre.
List<int> groupTiles(int group) =>
    [for (final t in board) if (t.type == TileType.property && t.group == group) t.index];

List<int> tilesOfType(TileType type) => [for (final t in board) if (t.type == type) t.index];
