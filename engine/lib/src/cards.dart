/// Kartat "Fati" dhe "Kasa e Lagjes".

enum CardKind {
  money, // +/- para nga banka
  moveTo, // shko te fusha (merr €200 nëse kalon Fillimin)
  moveBack, // kthehu N fusha
  goToJail,
  jailFree, // dil nga burgu falas (ruhet)
  collectEach, // çdo lojtar të jep N
  payEach, // i jep çdo lojtari N
  repairs, // paguaj për çdo shtëpi / hotel
  nearestStation, // shko te stacioni më i afërt, paguaj qira dyfishe
  nearestUtility, // shko te shërbimi më i afërt, paguaj 10× zarat
}

class GameCard {
  final String text;
  final CardKind kind;
  final int value;
  final int value2;
  const GameCard(this.text, this.kind, [this.value = 0, this.value2 = 0]);
}

const List<GameCard> chanceCards = [
  GameCard('Fitove në lotari! Merr €100.', CardKind.money, 100),
  GameCard('Gjobë trafiku në magjistrale: paguaj €50.', CardKind.money, -50),
  GameCard('Shko te Bulevardi Nënë Tereza.', CardKind.moveTo, 39),
  GameCard('Shko në Fillimi dhe merr €200.', CardKind.moveTo, 0),
  GameCard('Shko te Prizreni. Nëse kalon Fillimin, merr €200.', CardKind.moveTo, 29),
  GameCard('Shko te Mitrovica. Nëse kalon Fillimin, merr €200.', CardKind.moveTo, 21),
  GameCard('Udhëto me tren: shko te Stacioni i Trenit.', CardKind.moveTo, 15),
  GameCard('Shko te stacioni më i afërt. Nëse ka pronar, paguaj qira dyfishe.', CardKind.nearestStation),
  GameCard('Shko te stacioni më i afërt. Nëse ka pronar, paguaj qira dyfishe.', CardKind.nearestStation),
  GameCard('Shko te shërbimi më i afërt. Nëse ka pronar, paguaj 10× zarat.', CardKind.nearestUtility),
  GameCard('Kthehu 3 fusha prapa.', CardKind.moveBack, 3),
  GameCard('Shko drejt në Burg. Mos kalo Fillimin.', CardKind.goToJail),
  GameCard('Dil nga burgu falas. Ruaje kartën.', CardKind.jailFree),
  GameCard('Banka të paguan dividentë: merr €50.', CardKind.money, 50),
  GameCard('U zgjodhe kryetar i lagjes: i jep çdo lojtari €50.', CardKind.payEach, 50),
  GameCard('Riparime të përgjithshme: €25 për shtëpi, €100 për hotel.', CardKind.repairs, 25, 100),
];

const List<GameCard> chestCards = [
  GameCard('Shko në Fillimi dhe merr €200.', CardKind.moveTo, 0),
  GameCard('Gabim i bankës në favorin tënd: merr €200.', CardKind.money, 200),
  GameCard('Fatura e mjekut: paguaj €50.', CardKind.money, -50),
  GameCard('Shitje e mjaltit nga fshati: merr €50.', CardKind.money, 50),
  GameCard('Dil nga burgu falas. Ruaje kartën.', CardKind.jailFree),
  GameCard('Shko drejt në Burg. Mos kalo Fillimin.', CardKind.goToJail),
  GameCard('Dasma e kushëririt: çdo lojtar të jep €20.', CardKind.collectEach, 20),
  GameCard('Kthim tatimi: merr €20.', CardKind.money, 20),
  GameCard('Ditëlindja jote: çdo lojtar të jep €10.', CardKind.collectEach, 10),
  GameCard('Sigurimi i jetës maturoi: merr €100.', CardKind.money, 100),
  GameCard('Shkolla e fëmijëve: paguaj €50.', CardKind.money, -50),
  GameCard('Fitove garën e shahut në lagje: merr €50.', CardKind.money, 50),
  GameCard('Konsulencë për fqinjin: merr €25.', CardKind.money, 25),
  GameCard('Riparim çatie: €40 për shtëpi, €115 për hotel.', CardKind.repairs, 40, 115),
  GameCard('Fitove çmimin e dytë në konkursin e bukurisë: merr €10.', CardKind.money, 10),
  GameCard('Trashëgimi nga xhaxhai në Zvicër: merr €100.', CardKind.money, 100),
];
