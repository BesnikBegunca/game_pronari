# Pronari

Lojë me prona për iOS, në stilin e Monopoly, me qytetet dhe lagjet e Kosovës. Luhet me 2–6 shokë:
- **online** me kod dhome, përmes serverit në Railway
- **pa internet**, me Bluetooth / Wi-Fi direkt (iPhone me iPhone)
- **me botë**, në një telefon

## Struktura

```
engine/   Rregullat e lojës në Dart të pastër (tabela, kartat, motori, botët, host-i)
server/   Serveri online (WebSocket): dhoma me kod 6-shifror, gjendja mbahet vetëm në server
app/      App-i Flutter për iOS: ekranet, tabela, ankandi, tregtia, chat-i, loja pa internet
railway.json  Konfigurimi i Railway për serverin
```

Motori është i njëjtë kudo: serveri online dhe telefoni host (në lojën pa internet / me botë)
përdorin të njëjtin `GameHost`. Klientët dërgojnë vetëm veprime (`roll`, `buy`, `bid`…), dhe
host-i i kontrollon me rregullat, kështu askush s'mund të mashtrojë me zarat.

## 1. Provo rregullat (opsionale)

```bash
cd engine
dart pub get
dart test        # luan 100 lojëra vetëm me botë dhe kontrollon që përfundojnë pa gabime
```

## 2. Publiko serverin në Railway

1. Hidhe këtë dosje në një repo në GitHub.
2. Në Railway: **New Project → Deploy from GitHub repo**, zgjidh repo-n.
   Railway e lexon `railway.json` dhe e ndërton me `server/Dockerfile`.
3. Te shërbimi: **Settings → Networking → Generate Domain**.
4. Kontrollo që punon: hap `https://<domeni-yt>/`; duhet të shkruajë `Pronari server OK`.

## 3. Lidhe app-in me serverin

Te `app/lib/config.dart` ndrysho `defaultValue` me domenin tënd:

```dart
defaultValue: 'wss://<domeni-yt>/ws',
```

(ose jepe gjatë ndërtimit: `flutter run --dart-define=PRONARI_SERVER=wss://<domeni-yt>/ws`)

## 4. Ndërto app-in për iOS (në Mac)

Duhen: Flutter 3.24+ dhe Xcode 15+ me CocoaPods.

```bash
cd app
bash setup_ios.sh
```

Skripti:
- krijon dosjen `ios/`
- shton lejet në `Info.plist`: Bluetooth, rrjeti lokal dhe `NSBonjourServices` (`_pronari._tcp`) për lojën pa internet
- e vendos app-in vetëm në portret
- krijon ikonën nga logoja
- instalon CocoaPods

Pastaj:

1. Hap `app/ios/Runner.xcworkspace` në Xcode.
2. Te **Runner → Signing & Capabilities**, zgjidh Team-in tënd (llogaria Apple Developer).
   Bundle ID: `com.besnikbegunca.pronari`.
3. Lidh iPhone-in dhe shtyp **Run**, ose nga terminali: `flutter run --release`.

> Loja pa internet nuk punon në Simulator: provoje në dy iPhone të vërtetë.

## 5. TestFlight / App Store

```bash
cd app
flutter build ipa --release
```

Hap `build/ios/archive/Runner.xcarchive` në Xcode (Organizer), pastaj **Distribute App → App Store Connect**.
Në App Store Connect krijo app-in me të njëjtin Bundle ID dhe shto testuesit te TestFlight.

## Rregullat kryesore

- Secili fillon me €1.500 (ndryshohet në dhomë). Sa herë kalon Fillimin merr €200.
- Pronë e lirë: e blen, ose del në ankand.
- Grup i plotë = qira dyfishe. Ndërtohet njëtrajtshëm: 4 shtëpi, pastaj hotel.
- 4 stacione: €25/50/100/200. KEDS dhe Ujësjellësi: 4× zarat (10× nëse i ke të dyja).
- Burgu: del me €50, me dyshe ose me kartë. Pas 3 provave paguan dhe del.
- Hipoteka jep 50% të çmimit. Për ta liruar paguan 50% + 10%.
- Kush s'paguan dot falimenton, dhe pronat i kalojnë kreditorit. Fiton i fundit që mbetet.
- Kur mbaron koha e radhës (opsionale), loja vazhdon automatikisht: s'blen, s'ndërton, vetëm vazhdon.
  Kur dikujt i bie interneti, luan për të një bot i kujdesshëm derisa të kthehet.

## Statusi aktual

- Serveri online: `https://pronari-server-production.up.railway.app` (Railway, projekti **Pronari**). Ndërtohet vetë sa herë bën push në `main`.
- App-i lidhet me `wss://pronari-server-production.up.railway.app/ws` (`app/lib/config.dart`).
- Privacy Policy URL: `https://pronari-server-production.up.railway.app/privacy`
- Support URL: `https://pronari-server-production.up.railway.app/support`

## Lista për App Store Connect

- **App Information:** emri *Pronari*, kategoria *Games → Board*, Bundle ID `com.besnikbegunca.pronari`.
- **Age Rating:** pa dhunë dhe pa lojëra fati me para të vërteta. Duhet të dalë 4+ (ose 9+ për shkak të chat-it).
- **App Privacy:** "Data Not Collected" për gjurmim. Emri i lojtarit dhe chat-i janë "Other User Content", të palidhura me identitetin.
- **Screenshots:** 6.9" (iPhone 16/17 Pro Max), të paktën 3: tabela, ankandi, dhoma me kod.
- **Encryption:** `ITSAppUsesNonExemptEncryption = NO` (e vendos `setup_ios.sh`).
