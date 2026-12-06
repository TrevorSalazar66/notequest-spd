import 'dart:convert';
import 'dart:math';
import 'package:flutter/services.dart';
import 'models.dart';

/// Repositório data-driven que carrega todas as regras e tabelas do NoteQuest a partir dos JSONs.
class NoteQuestRepository {
  final Map<String, dynamic> coreRules;
  final List<RaceDef> basicRaces;
  final List<ClassDef> basicClasses;
  final Map<String, List<SpellDef>> spellsBySchool;
  final Map<String, MonsterTraitDef> monsterTraits;
  final Map<String, DungeonDef> dungeonsById;
  final List<String> dungeonNamePart2;
  final List<String> dungeonNamePart3;
  final Map<int, String> dungeonTypeByRoll;
  final Map<int, String> dungeonTitlePrefixByRoll;
  final Map<String, Map<int, Map<String, List<List<String>>>>> roomPresets;

  NoteQuestRepository({
    required this.coreRules,
    required this.basicRaces,
    required this.basicClasses,
    required this.spellsBySchool,
    required this.monsterTraits,
    required this.dungeonsById,
    required this.dungeonNamePart2,
    required this.dungeonNamePart3,
    required this.dungeonTypeByRoll,
    required this.dungeonTitlePrefixByRoll,
    required this.roomPresets,
  });

  static Future<NoteQuestRepository> loadFromAssets() async {
    final coreStr = await rootBundle.loadString('assets/data/core_rules.json');
    final racesStr = await rootBundle.loadString('assets/data/races.json');
    final classesStr = await rootBundle.loadString('assets/data/classes.json');
    final spellsStr = await rootBundle.loadString('assets/data/spells.json');
    final basicDungeonsStr = await rootBundle.loadString('assets/data/dungeons_basic.json');
    final deadlyDungeonsStr = await rootBundle.loadString('assets/data/dungeons_deadly.json');
    final roomPresetsStr = await rootBundle.loadString('assets/data/room_presets.json');

    return fromJsonStrings(
      coreJson: coreStr,
      racesJson: racesStr,
      classesJson: classesStr,
      spellsJson: spellsStr,
      dungeonsBasicJson: basicDungeonsStr,
      dungeonsDeadlyJson: deadlyDungeonsStr,
      roomPresetsJson: roomPresetsStr,
    );
  }

  static NoteQuestRepository fromJsonStrings({
    required String coreJson,
    required String racesJson,
    required String classesJson,
    required String spellsJson,
    required String dungeonsBasicJson,
    required String dungeonsDeadlyJson,
    String? roomPresetsJson,
  }) {
    final core = jsonDecode(coreJson) as Map<String, dynamic>;
    final races = jsonDecode(racesJson) as Map<String, dynamic>;
    final classes = jsonDecode(classesJson) as Map<String, dynamic>;
    final spells = jsonDecode(spellsJson) as Map<String, dynamic>;
    final basicDungeons = jsonDecode(dungeonsBasicJson) as Map<String, dynamic>;
    final deadlyDungeons = jsonDecode(dungeonsDeadlyJson) as Map<String, dynamic>;

    final basicRaces = ((races['basica'] as Map<String, dynamic>)['entries'] as List<dynamic>)
        .map((e) => RaceDef.fromJson(e as Map<String, dynamic>, 'basica'))
        .toList();

    final basicClasses = ((classes['basicas'] as Map<String, dynamic>)['entries'] as List<dynamic>)
        .map((e) => ClassDef.fromJson(e as Map<String, dynamic>))
        .toList();

    final spellsBySchool = <String, List<SpellDef>>{};
    for (final school in ['basica', 'natureza', 'morte', 'elemental', 'avancada']) {
      final list = ((spells[school] as Map<String, dynamic>)['entries'] as List<dynamic>)
          .map((e) => SpellDef.fromJson(e as Map<String, dynamic>, school))
          .toList();
      spellsBySchool[school] = list;
    }

    final traits = <String, MonsterTraitDef>{};
    for (final t in (core['monster_traits'] as List<dynamic>)) {
      final def = MonsterTraitDef.fromJson(t as Map<String, dynamic>);
      traits[def.name.toLowerCase()] = def;
    }

    final dungeons = <String, DungeonDef>{};
    for (final raw in [
      ...(basicDungeons['dungeons'] as List<dynamic>),
      ...(deadlyDungeons['dungeons'] as List<dynamic>),
    ]) {
      final d = DungeonDef.fromJson(raw as Map<String, dynamic>);
      dungeons[d.id] = d;
    }

    final nameGen = (core['dungeon_name_generator'] as Map<String, dynamic>)['basic'] as Map<String, dynamic>;
    final part1 = nameGen['part1_type'] as List<dynamic>;
    final typeByRoll = <int, String>{};
    final prefixByRoll = <int, String>{};
    for (final p in part1) {
      final m = p as Map<String, dynamic>;
      typeByRoll[m['roll'] as int] = m['dungeon_id'] as String;
      prefixByRoll[m['roll'] as int] = m['text'] as String;
    }
    final part2 = (nameGen['part2'] as List<dynamic>).map((e) => (e as Map<String, dynamic>)['text'] as String).toList();
    final part3 = (nameGen['part3'] as List<dynamic>).map((e) => (e as Map<String, dynamic>)['text'] as String).toList();

    final parsedPresets = <String, Map<int, Map<String, List<List<String>>>>>{};
    if (roomPresetsJson != null && roomPresetsJson.isNotEmpty) {
      final rawPresets = (jsonDecode(roomPresetsJson) as Map<String, dynamic>)['dungeons']
          as Map<String, dynamic>;
      for (final dEntry in rawPresets.entries) {
        final floorMap = <int, Map<String, List<List<String>>>>{};
        for (final fEntry in (dEntry.value as Map<String, dynamic>).entries) {
          final catMap = <String, List<List<String>>>{};
          for (final cEntry in (fEntry.value as Map<String, dynamic>).entries) {
            catMap[cEntry.key] = (cEntry.value as List<dynamic>)
                .map((layout) => (layout as List<dynamic>).map((row) => row as String).toList())
                .toList();
          }
          floorMap[int.parse(fEntry.key)] = catMap;
        }
        parsedPresets[dEntry.key] = floorMap;
      }
    }

    return NoteQuestRepository(
      coreRules: core,
      basicRaces: basicRaces,
      basicClasses: basicClasses,
      spellsBySchool: spellsBySchool,
      monsterTraits: traits,
      dungeonsById: dungeons,
      dungeonNamePart2: part2,
      dungeonNamePart3: part3,
      dungeonTypeByRoll: typeByRoll,
      dungeonTitlePrefixByRoll: prefixByRoll,
      roomPresets: parsedPresets,
    );
  }

  /// Sorteia um dos 24 presets únicos para (dungeonId, andar 1..3, categoria).
  List<String>? randomRoomPreset(
    String dungeonId,
    int depth,
    String category,
    Random rng,
  ) {
    final byDungeon = roomPresets[dungeonId] ?? roomPresets['palacio'];
    if (byDungeon == null) return null;
    final clampedFloor = depth.clamp(1, 3);
    final byFloor = byDungeon[clampedFloor] ?? byDungeon[1];
    final list = byFloor?[category];
    if (list == null || list.isEmpty) return null;
    return list[rng.nextInt(list.length)];
  }

  List<DungeonDef> get basicDungeons =>
      dungeonsById.values.where((d) => d.category == 'basica').toList();

  List<DungeonDef> get allDungeons => dungeonsById.values.toList();

  DungeonDef randomDungeon(Random rng) {
    final list = allDungeons;
    return list[rng.nextInt(list.length)];
  }

  RaceDef raceBy2d6(int roll) =>
      basicRaces.firstWhere((r) => r.rollKey == roll.toString(), orElse: () => basicRaces[5]);

  ClassDef classBy2d6(int roll) =>
      basicClasses.firstWhere((c) => c.roll == roll, orElse: () => basicClasses[5]);

  SpellDef basicSpellBy1d6(int roll) =>
      spellsBySchool['basica']!.firstWhere((s) => s.roll == roll);

  SpellDef? spellById(String id) {
    for (final list in spellsBySchool.values) {
      for (final s in list) {
        if (s.id == id) return s;
      }
    }
    return null;
  }
}
