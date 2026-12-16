import 'dart:math';

import 'package:pronari_engine/pronari_engine.dart';
import 'package:test/test.dart';

void main() {
  test('tabela ka 40 fusha me indekse të sakta', () {
    expect(board.length, 40);
    for (var i = 0; i < 40; i++) {
      expect(board[i].index, i);
    }
    expect(board.where((t) => t.type == TileType.property).length, 22);
  });

  test('100 lojëra vetëm me botë përfundojnë pa gabime', () {
    for (var seed = 0; seed < 100; seed++) {
      final game = Game.create(hostId: 'h', hostName: 'Host', rng: Random(seed));
      game.state.players.first.isBot = true;
      game.apply('h', {'type': 'addBot'});
      game.apply('h', {'type': 'addBot'});
      game.apply('h', {'type': 'addBot'});
      game.apply('h', {'type': 'start'});
      var steps = 0;
      while (game.state.phase == Phase.playing && steps < 20000) {
        final who = playersToAct(game.state);
        expect(who, isNotEmpty);
        final id = who.first;
        final action = decideAction(game, id);
        expect(action, isNotNull, reason: 'stage ${game.state.stage}');
        game.apply(id, action!);
        steps++;
      }
      if (game.state.phase == Phase.playing) {
        game.apply('h', {'type': 'endByTime'});
      }
      expect(game.state.phase, Phase.finished);
      // Gjendja kalon nëpër JSON pa humbje.
      final again = GameState.fromJson(game.state.toJson());
      expect(again.toJson().toString(), game.state.toJson().toString());
    }
  });
}
