import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:pronari/main.dart' as app;

/// Luan një lojë me botë dhe nxjerr screenshot-et për App Store.
void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  Future<void> wait(WidgetTester t, int ms) async {
    for (var i = 0; i < ms ~/ 100; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 100));
      await t.pump();
    }
  }

  Future<bool> tap(WidgetTester t, Finder f) async {
    if (f.evaluate().isEmpty) return false;
    await t.tap(f.first, warnIfMissed: false);
    await wait(t, 500);
    return true;
  }

  testWidgets('screenshots', (t) async {
    // Gabimet e vizatimit (p.sh. overflow) shënohen, por s'e ndalin testin.
    final original = FlutterError.onError;
    final problems = <String>{};
    FlutterError.onError = (d) => problems.add(d.exceptionAsString().split('\n').first);

    app.main();
    await wait(t, 4000);

    await t.enterText(find.byType(TextField).first, 'Besnik');
    FocusManager.instance.primaryFocus?.unfocus();
    await wait(t, 1500);
    await binding.takeScreenshot('01_ballina');

    await tap(t, find.text('Me botë'));
    await wait(t, 1500);
    await binding.takeScreenshot('02_dhoma');

    await tap(t, find.text('Fillo lojën'));
    await wait(t, 2500);

    var boardShot = false, buyShot = false;
    for (var i = 0; i < 260 && !(boardShot && buyShot); i++) {
      final buy = find.textContaining('Blej për');
      if (buy.evaluate().isNotEmpty) {
        if (!buyShot && i > 60) {
          await wait(t, 800);
          await binding.takeScreenshot('04_blerja');
          buyShot = true;
        }
        await tap(t, buy);
        continue;
      }
      if (await tap(t, find.text('Hidh zarat'))) {
        await wait(t, 1200);
        continue;
      }
      if (await tap(t, find.text('Provo dyshe'))) continue;
      if (await tap(t, find.text('Nxirre në ankand'))) continue;
      if (await tap(t, find.text('Hiq dorë'))) continue;
      if (await tap(t, find.textContaining('Paguaj €'))) continue;
      if (find.text('Përfundo radhën').evaluate().isNotEmpty) {
        if (!boardShot && i > 120) {
          await binding.takeScreenshot('03_tabela');
          boardShot = true;
        }
        await tap(t, find.text('Përfundo radhën'));
        continue;
      }
      if (find.text('Prano').evaluate().isNotEmpty) {
        await tap(t, find.text('Refuzo'));
        continue;
      }
      await wait(t, 700);
    }
    if (!boardShot) await binding.takeScreenshot('03_tabela');

    if (await tap(t, find.text('Pronat'))) {
      await wait(t, 1500);
      await binding.takeScreenshot('05_pronat');
    }

    FlutterError.onError = original;
    // ignore: avoid_print
    print('PROBLEME VIZATIMI (${problems.length}):\n${problems.join('\n')}');
  }, timeout: const Timeout(Duration(minutes: 15)));
}
