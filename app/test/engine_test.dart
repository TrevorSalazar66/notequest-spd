import 'dart:io';
import 'dart:math';
import 'package:flutter_test/flutter_test.dart';
import 'package:notequest_spd/data/item_visuals.dart';
import 'package:notequest_spd/data/models.dart';
import 'package:notequest_spd/data/notequest_repository.dart';
import 'package:notequest_spd/engine/dice.dart';
import 'package:notequest_spd/engine/fov.dart';
import 'package:notequest_spd/engine/game_state.dart';
import 'package:notequest_spd/engine/grid_map.dart';
import 'package:notequest_spd/engine/pathfinding.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  late NoteQuestRepository repo;

  setUpAll(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    repo = NoteQuestRepository.fromJsonStrings(
      coreJson: File('assets/data/core_rules.json').readAsStringSync(),
      racesJson: File('assets/data/races.json').readAsStringSync(),
      classesJson: File('assets/data/classes.json').readAsStringSync(),
      spellsJson: File('assets/data/spells.json').readAsStringSync(),
      dungeonsBasicJson: File('assets/data/dungeons_basic.json').readAsStringSync(),
      dungeonsDeadlyJson: File('assets/data/dungeons_deadly.json').readAsStringSync(),
      roomPresetsJson: File('assets/data/room_presets.json').readAsStringSync(),
    );
  });

  test('Carrega todas as raças, classes, magias e masmorras dos JSONs', () {
    expect(repo.basicRaces.length, 11);
    expect(repo.basicClasses.length, 11);
    expect(repo.basicDungeons.length, 6);
    expect(repo.dungeonsById.length, 15);
    expect(repo.monsterTraits.length, 14);
  });

  test('DiceRoller avalia expressões do NoteQuest', () {
    final dice = DiceRoller(42);
    for (var i = 0; i < 50; i++) {
      final r = dice.eval('1d6+2');
      expect(r, inInclusiveRange(3, 8));
    }
    expect(dice.eval('2d6 x 10'), inInclusiveRange(20, 120));
  });

  test('FOV e A* funcionam no DungeonGridMap', () {
    final map = DungeonGridMap(depth: 1);
    final startSeg = map.buildEntrance();
    FieldOfView.compute(map, startSeg.center, 5);
    expect(map.visibility[startSeg.center.y][startSeg.center.x], VisibilityState.visible);

    final target = GridPoint(startSeg.center.x + 1, startSeg.center.y + 1);
    final path = Pathfinding.findPath(map, startSeg.center, target);
    expect(path, isNotEmpty);
    expect(path.last, target);
  });

  test('NoteQuestGameState inicia run, desarma armadilha e emite VFX', () {
    final state = NoteQuestGameState(repo: repo, dice: DiceRoller(7));
    state.startNewRun(name: 'Herói Teste');
    expect(state.torches, 9);
    expect(state.hp, greaterThan(0));
    expect(state.dungeonTitle, isNotEmpty);
    expect(state.status, RunStatus.playing);

    state.disarmTrapsInRoom();
    expect(state.torches, 8);
    expect(state.currentMap.segmentAt(state.heroPos)?.trapDisarmed, isTrue);
    expect(state.drainVfx(), isNotEmpty);
  });

  test('Save JSON round-trip preserva herói, moedas, tochas e mochila', () {
    final state = NoteQuestGameState(repo: repo, dice: DiceRoller(11));
    state.startNewRun(
      name: 'Thorin',
      fixedRace: repo.basicRaces.firstWhere((r) => r.id == 'anao'),
      fixedClass: repo.basicClasses.firstWhere((c) => c.id == 'ferreiro'),
      fixedDungeon: repo.dungeonsById['palacio'],
    );
    state.coins = 42;
    state.backpack.add(BackpackItem(
      name: 'Poção de Vida',
      description: 'Recupera todos os PV.',
      kind: 'potion_hp',
    ));

    final saved = state.toSaveJson();
    final restored = NoteQuestGameState(repo: repo, dice: DiceRoller(11));
    restored.restoreFromSaveJson(saved);

    expect(restored.heroName, 'Thorin');
    expect(restored.race.id, 'anao');
    expect(restored.heroClass.id, 'ferreiro');
    expect(restored.dungeon.id, 'palacio');
    expect(restored.coins, 42);
    expect(restored.backpack.length, 1);
  });

  test('Geração de masmorra SEMPRE garante escadaria para o próximo andar (zero dead-end)', () {
    for (var seed = 1; seed <= 20; seed++) {
      final rng = Random(seed);
      final map = DungeonGridMap(depth: 1);
      map.buildEntrance();

      // Abre todas as portas com "Pequena sala." (pior caso: 0 portas novas)
      var safety = 0;
      while (map.unopenedDoorCount > 0 && safety < 50) {
        safety++;
        final nextDoor = map.doors.values.firstWhere(
          (d) =>
              map.tileAt(d.pos) == TileType.doorUnchecked ||
              map.tileAt(d.pos) == TileType.doorLocked,
        );
        map.setTile(nextDoor.pos, TileType.doorOpen);
        map.carveSegmentBehindDoor(nextDoor, 'Pequena sala.', rng);
      }

      expect(map.hasStairsDown, isTrue, reason: 'Andar com seed $seed ficou sem escadaria!');
    }
  });

  test('Auto-walk segue caminho A* automaticamente e drop/coleta física funciona', () {
    final state = NoteQuestGameState(repo: repo, dice: DiceRoller(19));
    state.startNewRun(name: 'Explorador');
    final start = state.heroPos;
    final dest = GridPoint(start.x + 2, start.y + 1);

    // Larga um item na posição inicial
    state.backpack.add(BackpackItem(
      name: 'Poção de Vida',
      description: 'Recupera todos os PV.',
      kind: 'potion_hp',
    ));
    state.dropBackpackItem(0);
    expect(state.backpack, isEmpty);
    expect(state.groundDrops.length, 1);

    // Toca em tile distante e deixa o auto-walk completar o trajeto
    state.handleTileTap(dest);
    var ticks = 0;
    while (state.autoWalkPath.isNotEmpty && ticks < 20) {
      state.tickAutoWalk();
      ticks++;
    }
    expect(state.heroPos, dest);

    // Volta andando até o drop e verifica coleta automática
    state.handleTileTap(start);
    ticks = 0;
    while (state.autoWalkPath.isNotEmpty && ticks < 20) {
      state.tickAutoWalk();
      ticks++;
    }
    expect(state.heroPos, start);
    expect(state.backpack.length, 1);
    expect(state.groundDrops, isEmpty);
  });

  test('Carrega 5400 presets únicos (15 masmorras x 3 andares x 5 categorias x 24) e aplica com rotação', () {
    expect(repo.roomPresets.length, 15);
    var total = 0;
    for (final dEntry in repo.roomPresets.entries) {
      expect(dEntry.value.length, 3);
      for (final fEntry in dEntry.value.entries) {
        expect(fEntry.value.length, 5);
        for (final cEntry in fEntry.value.entries) {
          expect(cEntry.value.length, 24);
          final uniqueSigs = cEntry.value.map((rows) => rows.join('|')).toSet();
          expect(uniqueSigs.length, 24);
          total += cEntry.value.length;
        }
      }
    }
    expect(total, 5400);

    // Testa aplicação com rotação 90° em corredor vertical
    final map = DungeonGridMap(depth: 1);
    map.buildEntrance();
    final northDoor = map.doors.values.firstWhere((d) => d.direction == const GridPoint(0, -1));
    map.setTile(northDoor.pos, TileType.doorOpen);
    final seg = map.carveSegmentBehindDoor(northDoor, 'Corredor com duas portas.', Random(1));
    expect(seg, isNotNull);
    final preset = repo.randomRoomPreset('palacio', 1, 'corridor', Random(1));
    expect(preset, isNotNull);
    map.applyPresetLayout(seg!, preset!, northDoor.direction);
    expect(map.isWalkable(northDoor.pos + northDoor.direction), isTrue);
  });

  test('Inventário 5x6 (30 slots), stack infinito, sprites únicos e modificador Vorpal', () {
    expect(NoteQuestGameState.maxBackpackSlots, 30);
    final p1 = BackpackItem(name: 'Poção de Vida', description: 'Recupera todos os PV.', kind: 'potion_hp');
    final p2 = BackpackItem(name: 'Poção de Vida', description: 'Recupera todos os PV.', kind: 'potion_hp');
    expect(p1.canStackWith(p2), isTrue);

    // Sprites únicos por arma e por peça de armadura
    expect(ItemVisuals.weaponAsset('Rapieira'), isNot(ItemVisuals.weaponAsset('Machado')));
    expect(ItemVisuals.weaponAsset('Adaga'), isNot(ItemVisuals.weaponAsset('Martelo')));
    expect(ItemVisuals.armorAsset('elmo', 'Elmo'), isNot(ItemVisuals.armorAsset('botas', 'Botas')));
    expect(ItemVisuals.armorAsset('peitoral', 'Peitoral'), isNot(ItemVisuals.armorAsset('ombreiras', 'Ombreiras')));

    // Detecção de encantamento Vorpal com descrição mecânica
    final vorpal = ItemVisuals.detectEnchantment('Espada Vorpal');
    expect(vorpal, isNotNull);
    expect(vorpal!.badge, 'VORPAL');
    expect(vorpal.effectText.toLowerCase(), contains('6'));
  });

  test('Personagem vencedor pode continuar para outra masmorra ou ir para a Cidade', () {
    final state = NoteQuestGameState(repo: repo, dice: DiceRoller(23));
    state.startNewRun(name: 'Lenda');
    state.coins = 77;
    state.dungeonsCleared = 1;
    state.goToCityAfterVictory();
    expect(state.status, RunStatus.inCity);
    expect(state.waitingForNextDungeon, isTrue);

    state.continueToNextDungeon();
    expect(state.status, RunStatus.playing);
    expect(state.heroName, 'Lenda');
    expect(state.coins, 77);
    expect(state.currentDepth, 1);
    expect(state.waitingForNextDungeon, isFalse);
  });

  test('Mobília interativa (Fonte), ataque surpresa em sono e resolução de evento funcionam', () {
    final state = NoteQuestGameState(repo: repo, dice: DiceRoller(31));
    state.startNewRun(name: 'Tático');
    state.hp = 5;
    final fountainPos = GridPoint(state.heroPos.x + 1, state.heroPos.y);
    state.currentMap.setTile(fountainPos, TileType.fountain);

    // Tocar na fonte adjacente abre evento de Fonte Cristalina
    state.handleTileTap(fountainPos);
    expect(state.pendingRoomEvent, isNotNull);
    expect(state.pendingRoomEvent!.eventType, 'fountain');

    // Beber cura todos os PV
    state.resolveRoomEvent('drink');
    expect(state.pendingRoomEvent, isNull);
    expect(state.hp, state.maxHp);
  });

  test('Habilidades de Ferreiro, Cozinheiro e Rinoceróide funcionam corretamente', () {
    // 1. Ferreiro: repara armadura danificada gastando 1 Tocha
    final sFerreiro = NoteQuestGameState(repo: repo, dice: DiceRoller(41));
    sFerreiro.startNewRun(
      name: 'Brog',
      fixedRace: repo.basicRaces.firstWhere((r) => r.id == 'anao'),
      fixedClass: repo.basicClasses.firstWhere((c) => c.id == 'ferreiro'),
    );
    sFerreiro.equippedArmor['elmo'] = ArmorDef(
      name: 'Elmo de Ferro',
      slot: 'elmo',
      maxHp: 4,
      currentHp: 1,
    );
    final torchesBefore = sFerreiro.torches;
    sFerreiro.ferreiroRepairArmorWithTorch();
    expect(sFerreiro.torches, torchesBefore - 1);
    expect(sFerreiro.equippedArmor['elmo']!.currentHp, 4);

    // 2. Cozinheiro: ganha Provisão ao abater monstro não morto-vivo e come para +3 PV
    final sChef = NoteQuestGameState(repo: repo, dice: DiceRoller(42));
    sChef.startNewRun(
      name: 'Gusteau',
      fixedRace: repo.basicRaces.firstWhere((r) => r.id == 'humano'),
      fixedClass: repo.basicClasses.firstWhere((c) => c.id == 'cozinheiro'),
    );
    sChef.hp = sChef.maxHp - 5;
    final monsterPos = GridPoint(sChef.heroPos.x + 1, sChef.heroPos.y);
    sChef.currentMap.setTile(monsterPos, TileType.floor);
    final rat = MonsterEntity(
      id: 999,
      name: 'Rato Gigante',
      maxHp: 1,
      damage: 1,
      traits: const ['Fugitivo'],
      pos: monsterPos,
      asleep: true,
    );
    sChef.monsters.add(rat);
    sChef.handleTileTap(monsterPos); // ataque surpresa (+2) garante abate no Rato de 1 PV
    final provIdx = sChef.backpack.indexWhere((i) => i.kind == 'provision');
    expect(provIdx, isNot(-1));
    final hpBeforeEat = sChef.hp;
    sChef.useBackpackItem(provIdx);
    expect(sChef.hp, hpBeforeEat + 3);

    // 3. Rinoceróide: ativa Chifre (1d6) automaticamente quando arma inicial é fraca e permite alternar
    final sRhino = NoteQuestGameState(repo: repo, dice: DiceRoller(43));
    sRhino.startNewRun(
      name: 'Chifrudão',
      fixedRace: repo.basicRaces.firstWhere((r) => r.id == 'rinoceroide'),
      fixedClass: repo.basicClasses.firstWhere((c) => c.id == 'mendigo'),
    );
    expect(sRhino.useHornAttack, isTrue);
    sRhino.toggleRhinoHornAttack();
    expect(sRhino.useHornAttack, isFalse);
  });
}
