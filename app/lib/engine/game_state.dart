import 'dart:math';
import 'package:flutter/foundation.dart';
import '../data/item_visuals.dart';
import '../data/models.dart';
import '../data/notequest_repository.dart';
import 'dice.dart';
import 'fov.dart';
import 'grid_map.dart';
import 'pathfinding.dart';
import 'save_storage.dart';

class MonsterEntity {
  final int id;
  final String name;
  final int maxHp;
  int hp;
  final int damage;
  final List<String> traits;
  final bool isBoss;
  GridPoint pos;
  int skipTurns;
  int pendingBonusDamage;
  bool pendingInstantKill;
  bool alerted;
  bool asleep;

  MonsterEntity({
    required this.id,
    required this.name,
    required this.maxHp,
    required this.damage,
    required this.traits,
    required this.pos,
    this.isBoss = false,
    this.skipTurns = 0,
    this.pendingBonusDamage = 0,
    this.pendingInstantKill = false,
    this.alerted = true,
    this.asleep = false,
  }) : hp = maxHp;

  bool get isAlive => hp > 0;

  bool get isRanged {
    final n = name.toLowerCase();
    return n.contains('cultista') ||
        n.contains('anjo sentinela') ||
        n.contains('olho') ||
        n.contains('necromante') ||
        n.contains('lich') ||
        n.contains('xamã');
  }

  bool get isCoward => !isBoss && name.toLowerCase().contains('goblin');

  bool hasTrait(String traitName) =>
      traits.any((t) => t.toLowerCase() == traitName.toLowerCase());
}

class SpellSlot {
  final SpellDef spell;
  int usesRemaining;
  int maxUses;

  SpellSlot({
    required this.spell,
    required this.usesRemaining,
    required this.maxUses,
  });
}

class CemeteryEntry {
  final String heroName;
  final String raceAndClass;
  final String dungeonName;
  final String causeOfDeath;

  const CemeteryEntry({
    required this.heroName,
    required this.raceAndClass,
    required this.dungeonName,
    required this.causeOfDeath,
  });

  Map<String, dynamic> toJson() => {
        'heroName': heroName,
        'raceAndClass': raceAndClass,
        'dungeonName': dungeonName,
        'causeOfDeath': causeOfDeath,
      };

  factory CemeteryEntry.fromJson(Map<String, dynamic> j) => CemeteryEntry(
        heroName: j['heroName'] as String,
        raceAndClass: j['raceAndClass'] as String,
        dungeonName: j['dungeonName'] as String,
        causeOfDeath: j['causeOfDeath'] as String,
      );
}

class CorpseDrop {
  final String heroName;
  final String dungeonId;
  final int depth;
  final GridPoint pos;
  final int coins;
  final WeaponDef weapon;
  final List<BackpackItem> items;

  const CorpseDrop({
    required this.heroName,
    required this.dungeonId,
    required this.depth,
    required this.pos,
    required this.coins,
    required this.weapon,
    required this.items,
  });

  Map<String, dynamic> toJson() => {
        'heroName': heroName,
        'dungeonId': dungeonId,
        'depth': depth,
        'x': pos.x,
        'y': pos.y,
        'coins': coins,
        'weapon': {
          'name': weapon.name,
          'damage': weapon.damage,
          'two_handed': weapon.twoHanded,
          'special': weapon.special,
        },
        'items': items
            .map((i) => {
                  'name': i.name,
                  'description': i.description,
                  'kind': i.kind,
                  'sellValue': i.sellValue,
                })
            .toList(),
      };

  factory CorpseDrop.fromJson(Map<String, dynamic> j) => CorpseDrop(
        heroName: j['heroName'] as String,
        dungeonId: j['dungeonId'] as String,
        depth: j['depth'] as int,
        pos: GridPoint(j['x'] as int, j['y'] as int),
        coins: j['coins'] as int,
        weapon: WeaponDef.fromJson(j['weapon'] as Map<String, dynamic>),
        items: (j['items'] as List<dynamic>)
            .map((e) {
              final m = e as Map<String, dynamic>;
              return BackpackItem(
                name: m['name'] as String,
                description: m['description'] as String,
                kind: m['kind'] as String,
                sellValue: m['sellValue'] as int?,
              );
            })
            .toList(),
      );
}

class PendingDoorChoice {
  final DoorInfo door;
  final String message;

  const PendingDoorChoice({required this.door, required this.message});
}

class RoomEventChoice {
  final String id;
  final String label;
  final bool enabled;

  const RoomEventChoice({
    required this.id,
    required this.label,
    this.enabled = true,
  });
}

class PendingRoomEvent {
  final String eventType; // fountain, pedestal, goblin_merchant, wounded_hero, mimic_chest, shrine
  final String title;
  final String description;
  final String iconAsset;
  final GridPoint? tilePos;
  final List<RoomEventChoice> choices;

  const PendingRoomEvent({
    required this.eventType,
    required this.title,
    required this.description,
    required this.iconAsset,
    this.tilePos,
    required this.choices,
  });
}

class GroundDrop {
  final int id;
  final GridPoint pos;
  final int coins;
  final int keys;
  final BackpackItem? item;
  final String rarity; // common, gold, potion, magic

  const GroundDrop({
    required this.id,
    required this.pos,
    this.coins = 0,
    this.keys = 0,
    this.item,
    this.rarity = 'common',
  });

  String get iconAsset {
    if (coins > 0 && item == null) return 'ui/item_coin.png';
    if (keys > 0 && item == null) return 'ui/item_key.png';
    final it = item;
    if (it == null) return 'ui/item_bag.png';
    return ItemVisuals.itemAsset(it, withPrefix: false);
  }
}

class VisualEffectEvent {
  final String vfxKey; // vfx_slash, vfx_fireball, vfx_ice, vfx_lightning, vfx_heal, vfx_poison, vfx_teleport, vfx_death
  final GridPoint pos;
  final String? floatingText;
  final int colorArgb;

  const VisualEffectEvent({
    required this.vfxKey,
    required this.pos,
    this.floatingText,
    this.colorArgb = 0xFFFFFFFF,
  });
}

enum RunStatus {
  playing,
  inCity,
  victory,
  dead,
}

/// Estado completo de uma run de NoteQuest rodando no motor estilo SPD.
class NoteQuestGameState extends ChangeNotifier {
  static const int maxBackpackSlots = 30; // Grade 5 colunas x 6 linhas (com stack infinito)

  final NoteQuestRepository repo;
  final DiceRoller dice;
  final SaveStorage storage;
  final Random _rng = Random();

  bool hasSavedRun = false;
  final List<CorpseDrop> corpses = [];

  // Herói
  late String heroName;
  late RaceDef race;
  late ClassDef heroClass;
  late int maxHp;
  late int hp;
  int torches = 10;
  int coins = 0;
  int keys = 0;
  bool hasMasterKey = false;
  bool hasLantern = false;
  int armsLost = 0;
  int paralyzedTurns = 0;
  int furyBonusDamage = 0;
  int permanentDamageBonus = 0;
  bool useHornAttack = false;
  bool stealthActive = false;
  bool ignoreNextTrap = false;

  late WeaponDef equippedWeapon;
  final Map<String, ArmorDef> equippedArmor = {};
  final List<SpellSlot> spells = [];
  final List<BackpackItem> backpack = [];

  // Masmorra atual
  late DungeonDef dungeon;
  late String dungeonTitle;
  int currentDepth = 1;
  int dungeonsCleared = 0;
  bool waitingForNextDungeon = false;
  final Map<int, DungeonGridMap> floors = {};
  late DungeonGridMap currentMap;
  late GridPoint heroPos;

  final List<MonsterEntity> monsters = [];
  final List<GroundDrop> groundDrops = [];
  int _nextMonsterId = 1;
  int _nextDropId = 1;

  // Auto-walk estilo SPD (caminho A* seguido automaticamente até parar/encontrar perigo)
  final List<GridPoint> autoWalkPath = [];
  GridPoint? pendingAutoInteractTarget;

  // Fluxo & UI
  RunStatus status = RunStatus.playing;
  String? causeOfDeath;
  PendingDoorChoice? pendingDoorChoice;
  PendingRoomEvent? pendingRoomEvent;
  final List<String> combatLog = [];
  final List<CemeteryEntry> cemetery = [];
  final List<VisualEffectEvent> pendingVfx = [];

  void emitVfx(
    String vfxKey,
    GridPoint pos, {
    String? text,
    int colorArgb = 0xFFFFFFFF,
  }) {
    pendingVfx.add(
      VisualEffectEvent(
        vfxKey: vfxKey,
        pos: pos,
        floatingText: text,
        colorArgb: colorArgb,
      ),
    );
  }

  List<VisualEffectEvent> drainVfx() {
    if (pendingVfx.isEmpty) return const [];
    final copy = List<VisualEffectEvent>.from(pendingVfx);
    pendingVfx.clear();
    return copy;
  }

  NoteQuestGameState({
    required this.repo,
    DiceRoller? dice,
    SaveStorage? storage,
  })  : dice = dice ?? DiceRoller(),
        storage = storage ?? SaveStorage();

  Future<void> loadPersistentMeta() async {
    final savedCemetery = await storage.loadCemetery();
    cemetery
      ..clear()
      ..addAll(savedCemetery.map(CemeteryEntry.fromJson));

    final savedCorpses = await storage.loadCorpses();
    corpses
      ..clear()
      ..addAll(savedCorpses.map(CorpseDrop.fromJson));

    final active = await storage.loadActiveRun();
    hasSavedRun = active != null;
    notifyListeners();
  }

  Future<bool> resumeSavedRun() async {
    final data = await storage.loadActiveRun();
    if (data == null) return false;
    restoreFromSaveJson(data);
    notifyListeners();
    return true;
  }

  Map<String, dynamic> toSaveJson() => {
        'heroName': heroName,
        'raceId': race.id,
        'classId': heroClass.id,
        'dungeonId': dungeon.id,
        'dungeonTitle': dungeonTitle,
        'currentDepth': currentDepth,
        'dungeonsCleared': dungeonsCleared,
        'waitingForNextDungeon': waitingForNextDungeon,
        'maxHp': maxHp,
        'hp': hp,
        'torches': torches,
        'coins': coins,
        'keys': keys,
        'hasMasterKey': hasMasterKey,
        'hasLantern': hasLantern,
        'armsLost': armsLost,
        'status': status.name,
        'weapon': {
          'name': equippedWeapon.name,
          'damage': equippedWeapon.damage,
          'two_handed': equippedWeapon.twoHanded,
          'special': equippedWeapon.special,
        },
        'spells': spells
            .map((s) => {
                  'id': s.spell.id,
                  'uses': s.usesRemaining,
                  'maxUses': s.maxUses,
                })
            .toList(),
        'backpack': backpack
            .map((i) => {
                  'name': i.name,
                  'description': i.description,
                  'kind': i.kind,
                  'sellValue': i.sellValue,
                  'quantity': i.quantity,
                })
            .toList(),
      };

  void restoreFromSaveJson(Map<String, dynamic> data) {
    final r = repo.basicRaces.firstWhere(
      (x) => x.id == data['raceId'],
      orElse: () => repo.basicRaces[5],
    );
    final c = repo.basicClasses.firstWhere(
      (x) => x.id == data['classId'],
      orElse: () => repo.basicClasses[5],
    );
    final d = repo.dungeonsById[data['dungeonId']] ?? repo.basicDungeons.first;

    heroName = (data['heroName'] as String?) ?? 'Aventureiro';
    race = r;
    heroClass = c;
    dungeon = d;
    dungeonTitle = (data['dungeonTitle'] as String?) ?? d.name;
    dungeonsCleared = (data['dungeonsCleared'] as int?) ?? 0;
    waitingForNextDungeon = (data['waitingForNextDungeon'] as bool?) ?? false;
    maxHp = (data['maxHp'] as int?) ?? (r.hp + c.hpBonus);
    hp = (data['hp'] as int?) ?? maxHp;
    torches = (data['torches'] as int?) ?? 10;
    coins = (data['coins'] as int?) ?? 0;
    keys = (data['keys'] as int?) ?? 0;
    hasMasterKey = (data['hasMasterKey'] as bool?) ?? false;
    hasLantern = (data['hasLantern'] as bool?) ?? false;
    armsLost = (data['armsLost'] as int?) ?? 0;
    equippedWeapon = data['weapon'] != null
        ? WeaponDef.fromJson(data['weapon'] as Map<String, dynamic>)
        : c.startingWeapon;

    spells.clear();
    for (final raw in (data['spells'] as List<dynamic>? ?? const [])) {
      final m = raw as Map<String, dynamic>;
      final def = repo.spellById(m['id'] as String);
      if (def != null) {
        spells.add(SpellSlot(
          spell: def,
          usesRemaining: m['uses'] as int,
          maxUses: m['maxUses'] as int,
        ));
      }
    }

    backpack.clear();
    for (final raw in (data['backpack'] as List<dynamic>? ?? const [])) {
      final m = raw as Map<String, dynamic>;
      backpack.add(BackpackItem(
        name: m['name'] as String,
        description: m['description'] as String,
        kind: m['kind'] as String,
        sellValue: m['sellValue'] as int?,
        quantity: (m['quantity'] as int?) ?? 1,
      ));
    }

    status = data['status'] == RunStatus.inCity.name
        ? RunStatus.inCity
        : RunStatus.playing;
    pendingDoorChoice = null;
    causeOfDeath = null;
    combatLog.clear();
    floors.clear();
    monsters.clear();
    _enterFloor((data['currentDepth'] as int?) ?? 1);
    _log('Run restaurada! Bem-vindo de volta a $dungeonTitle (Nível $currentDepth).');
  }

  void _autoSave() {
    if (status == RunStatus.playing || status == RunStatus.inCity) {
      hasSavedRun = true;
      storage.saveActiveRun(toSaveJson());
    } else {
      hasSavedRun = false;
      storage.clearActiveRun();
    }
    storage.saveCemetery(cemetery.map((e) => e.toJson()).toList());
    storage.saveCorpses(corpses.map((e) => e.toJson()).toList());
  }

  bool get currentRoomCanHaveSecret {
    final seg = currentMap.segmentAt(heroPos);
    return seg != null && seg.canHaveSecret && !seg.secretSearched;
  }

  List<CorpseDrop> get corpsesOnCurrentFloor => corpses
      .where((c) => c.dungeonId == dungeon.id && c.depth == currentDepth)
      .toList();

  bool _hasPassiveNamed(String keyword) {
    final kw = keyword.toLowerCase();
    if (equippedWeapon.name.toLowerCase().contains(kw)) return true;
    for (final a in equippedArmor.values) {
      if (a.name.toLowerCase().contains(kw)) return true;
    }
    for (final b in backpack) {
      if (b.name.toLowerCase().contains(kw) || b.description.toLowerCase().contains(kw)) {
        return true;
      }
    }
    return false;
  }

  int get totalArmorHp =>
      equippedArmor.values.fold<int>(0, (acc, a) => acc + a.currentHp);

  List<MonsterEntity> get aliveMonsters =>
      monsters.where((m) => m.isAlive).toList();

  bool get hasActiveCombat => aliveMonsters.any(
        (m) =>
            m.alerted &&
            !m.asleep &&
            currentMap.visibility[m.pos.y][m.pos.x] == VisibilityState.visible,
      );

  /// Inicia uma nova aventura rolando Raça, Classe, Magias e Masmorra pelas tabelas JSON.
  void startNewRun({
    String name = 'Aventureiro',
    RaceDef? fixedRace,
    ClassDef? fixedClass,
    DungeonDef? fixedDungeon,
  }) {
    heroName = name.trim().isEmpty ? 'Aventureiro' : name.trim();
    race = fixedRace ?? repo.raceBy2d6(dice.rollNd6(2));
    heroClass = fixedClass ?? repo.classBy2d6(dice.rollNd6(2));

    maxHp = race.hp + heroClass.hpBonus;
    hp = maxHp;
    torches = 10;
    coins = 0;
    keys = 0;
    hasMasterKey = false;
    hasLantern = false;
    armsLost = 0;
    paralyzedTurns = 0;
    furyBonusDamage = 0;
    permanentDamageBonus = 0;
    useHornAttack = race.id == 'rinoceroide' &&
        (heroClass.startingWeapon.damage.contains('-') || heroClass.startingWeapon.twoHanded);
    stealthActive = false;
    ignoreNextTrap = false;
    equippedWeapon = heroClass.startingWeapon;
    equippedArmor.clear();
    spells.clear();
    backpack.clear();
    combatLog.clear();
    pendingDoorChoice = null;
    pendingRoomEvent = null;
    causeOfDeath = null;
    status = RunStatus.playing;

    _grantStartingSpells();

    // Gera nome e tipo da masmorra (sorteio inclui TODAS as 15 masmorras!)
    dungeonsCleared = 0;
    waitingForNextDungeon = false;
    _enterNewDungeon(fixedDungeon: fixedDungeon, resetLog: true);
    _log('${race.name} ${heroClass.name} (PV: $hp, Arma: ${equippedWeapon.name} ${equippedWeapon.damage}).');
    _log(dungeon.intro);
    _autoSave();
    notifyListeners();
  }

  /// Continua com o MESMO personagem (mantendo PV, equipamento, magias, moedas e mochila)
  /// entrando em uma nova masmorra sorteada dentre todas as 15 (ou escolhida).
  void continueToNextDungeon({DungeonDef? fixedDungeon}) {
    waitingForNextDungeon = false;
    status = RunStatus.playing;
    furyBonusDamage = 0;
    paralyzedTurns = 0;
    stealthActive = false;
    pendingDoorChoice = null;
    _enterNewDungeon(fixedDungeon: fixedDungeon, resetLog: false);
    _log('Nova expedição com $heroName (Masmorras vencidas: $dungeonsCleared)!');
    _log(dungeon.intro);
    _autoSave();
    notifyListeners();
  }

  /// Após vencer a masmorra, vai para a Cidade mantendo o personagem vivo e pronto
  /// para descansar/vender/comprar antes de escolher a próxima masmorra.
  void goToCityAfterVictory() {
    waitingForNextDungeon = true;
    status = RunStatus.inCity;
    _log('Você retornou triunfante à Cidade após conquistar $dungeonTitle!');
    _autoSave();
    notifyListeners();
  }

  void _enterNewDungeon({DungeonDef? fixedDungeon, required bool resetLog}) {
    if (resetLog) combatLog.clear();
    final r2 = dice.d6();
    final r3 = dice.d6();
    dungeon = fixedDungeon ?? repo.randomDungeon(_rng);
    dungeonTitle =
        '${dungeon.name} ${repo.dungeonNamePart2[r2 - 1]} ${repo.dungeonNamePart3[r3 - 1]}';

    floors.clear();
    monsters.clear();
    groundDrops.clear();
    autoWalkPath.clear();
    pendingAutoInteractTarget = null;
    keys = 0; // Chaves comuns não abrem portas de outra masmorra (regra do livro!)
    currentDepth = 1;
    _enterFloor(1);

    _consumeTorch('Você acende uma tocha ao entrar em $dungeonTitle.');
  }

  void _grantStartingSpells() {
    switch (race.id) {
      case 'vagaloide':
        _addSpellById('luz', 3);
      case 'fada':
        for (var i = 0; i < 5; i++) {
          _addRandomBasicSpell();
        }
      case 'gnomo':
        for (var i = 0; i < 3; i++) {
          _addRandomBasicSpell();
        }
      case 'elfo':
        _addRandomBasicSpell();
      case 'meio_dragao':
        _addSpellById('bola_de_fogo', 3);
    }

    if (heroClass.id == 'nobre') {
      _addRandomBasicSpell();
    } else if (heroClass.id == 'estudante') {
      for (var i = 0; i < 3; i++) {
        _addRandomBasicSpell();
      }
    }
  }

  void _addRandomBasicSpell() {
    final s = repo.basicSpellBy1d6(dice.d6());
    _addSpell(s, 1);
  }

  void _addSpellById(String id, int uses) {
    final s = repo.spellById(id);
    if (s != null) _addSpell(s, uses);
  }

  void _addSpell(SpellDef spell, int uses) {
    for (final slot in spells) {
      if (slot.spell.id == spell.id) {
        slot.usesRemaining += uses;
        slot.maxUses += uses;
        return;
      }
    }
    spells.add(SpellSlot(spell: spell, usesRemaining: uses, maxUses: uses));
  }

  void _enterFloor(int depth) {
    currentDepth = depth;
    monsters.clear();
    groundDrops.clear();
    autoWalkPath.clear();
    pendingAutoInteractTarget = null;
    final isBossFloor = dungeon.hasBoss && depth >= 3;
    final map = DungeonGridMap(depth: depth);
    final startSeg = map.buildEntrance(isBossFloor: isBossFloor);
    floors[depth] = map;
    currentMap = map;

    if (isBossFloor) {
      heroPos = GridPoint(startSeg.center.x, startSeg.center.y + 3);
      _spawnBoss(startSeg);
    } else {
      heroPos = startSeg.center;
    }

    _recomputeFov();
  }

  void _spawnBoss(RoomSegment bossSeg) {
    if (dungeon.bosses.isEmpty) {
      // Fallback para masmorras com chefe procedural (ex.: Necrópole)
      final bossHp = 24 + dice.rollNd6(2) * 3;
      final bossDmg = 4 + (dice.d6() ~/ 2);
      _log('SALA FINAL! Um Guardião Ancestral ($bossHp PV; Dano $bossDmg) bloqueia o altar!');
      monsters.add(
        MonsterEntity(
          id: _nextMonsterId++,
          name: 'Guardião de ${dungeon.name}',
          maxHp: bossHp,
          damage: bossDmg,
          traits: const ['Morto-Vivo'],
          pos: bossSeg.center,
          isBoss: true,
        ),
      );
      return;
    }
    final boss = dungeon.bosses.firstWhere(
      (b) => b.roll == dice.d6(),
      orElse: () => dungeon.bosses.first,
    );
    _log('SALA FINAL! ${boss.description}');
    for (var i = 0; i < boss.count; i++) {
      final offset = GridPoint((i % 3) - 1, -1 - (i ~/ 3));
      final p = bossSeg.center + offset;
      monsters.add(
        MonsterEntity(
          id: _nextMonsterId++,
          name: boss.name,
          maxHp: boss.hp,
          damage: boss.damage,
          traits: boss.traits,
          pos: currentMap.isWalkable(p) ? p : bossSeg.center,
          isBoss: true,
        ),
      );
    }
  }

  void _recomputeFov() {
    final radius = torches > 0 || hasLantern ? 6 : 2;
    FieldOfView.compute(currentMap, heroPos, radius);
  }

  /// Cancela qualquer caminhada automática em andamento.
  void cancelAutoWalk() {
    autoWalkPath.clear();
    pendingAutoInteractTarget = null;
  }

  /// Avança 1 passo da fila de auto-walk (chamado pelo loop do Flame a cada ~0.10s).
  /// Para automaticamente se aparecer inimigo visível, porta trancada, armadilha ou morte.
  void tickAutoWalk() {
    if (status != RunStatus.playing || pendingDoorChoice != null || pendingRoomEvent != null) {
      cancelAutoWalk();
      return;
    }
    if (hasActiveCombat && !stealthActive) {
      cancelAutoWalk();
      notifyListeners();
      return;
    }
    if (autoWalkPath.isEmpty) {
      if (pendingAutoInteractTarget != null) {
        final tgt = pendingAutoInteractTarget!;
        pendingAutoInteractTarget = null;
        _tryInteractAt(tgt);
        notifyListeners();
      }
      return;
    }

    final next = autoWalkPath.removeAt(0);
    final nextTile = currentMap.tileAt(next);

    // Se o próximo tile é uma porta fechada ou trancada, interage e para
    if (nextTile == TileType.doorUnchecked || nextTile == TileType.doorLocked) {
      cancelAutoWalk();
      _interactWithDoor(next);
      notifyListeners();
      return;
    }

    // Para antes de pisar em armadilha visível no chão durante auto-walk!
    if (nextTile == TileType.trapVisible) {
      cancelAutoWalk();
      _log('Você avista uma armadilha no chão e para a tempo! Desvie, desarme ou atraia monstros para ela.');
      notifyListeners();
      return;
    }

    // Se algum monstro ocupou o caminho, para imediatamente
    if (_monsterAt(next) != null) {
      cancelAutoWalk();
      notifyListeners();
      return;
    }

    _stepHeroTo(next);

    // Se após o passo apareceu combate ou chegamos ao destino com interação pendente
    if (hasActiveCombat && !stealthActive) {
      cancelAutoWalk();
    } else if (autoWalkPath.isEmpty && pendingAutoInteractTarget != null) {
      final tgt = pendingAutoInteractTarget!;
      pendingAutoInteractTarget = null;
      _tryInteractAt(tgt);
    }
    notifyListeners();
  }

  void _tryInteractAt(GridPoint target) {
    final tile = currentMap.tileAt(target);
    if (tile == TileType.chest && heroPos.chebyshevTo(target) <= 1) {
      _openChest(target);
    } else if (tile == TileType.stairsDown && heroPos.chebyshevTo(target) <= 1) {
      if (!hasActiveCombat) {
        _log('Você desce para o nível ${currentDepth + 1}...');
        _enterFloor(currentDepth + 1);
      }
    }
  }

  /// Interação principal por toque/clique no tile (estilo Shattered Pixel Dungeon):
  /// - Tocar em inimigo adjacente -> ataca
  /// - Tocar em tile/porta/baú/escada distante -> calcula melhor caminho A* e caminha automaticamente!
  void handleTileTap(GridPoint target) {
    if (status != RunStatus.playing || pendingDoorChoice != null || pendingRoomEvent != null) return;
    if (!currentMap.inBounds(target)) return;

    // Se já estava andando automaticamente e o usuário clicou de novo, recalcula ou interrompe
    cancelAutoWalk();

    // 1. Se tocou em um monstro vivo -> atacar se adjacente, ou dar 1 passo em direção a ele
    final targetMonster = _monsterAt(target);
    if (targetMonster != null && targetMonster.isAlive) {
      if (heroPos.chebyshevTo(target) <= 1) {
        _playerAttackMonster(targetMonster);
        notifyListeners();
        return;
      }
      final path = Pathfinding.findPath(
        currentMap,
        heroPos,
        target,
        blocked: _occupiedByMonsters(except: targetMonster.pos),
        allowGoalNonWalkable: true,
      );
      if (path.isNotEmpty) {
        _stepHeroTo(path.first);
        notifyListeners();
      }
      return;
    }

    // 2. Se tocou em porta adjacente -> verificar/abrir imediatamente
    final tile = currentMap.tileAt(target);
    if ((tile == TileType.doorUnchecked || tile == TileType.doorLocked) &&
        heroPos.manhattanTo(target) == 1) {
      _interactWithDoor(target);
      notifyListeners();
      return;
    }

    // 3. Se tocou em baú adjacente ou sob os pés -> abrir baú
    if (tile == TileType.chest && heroPos.chebyshevTo(target) <= 1) {
      _openChest(target);
      notifyListeners();
      return;
    }

    // 3.5 Se tocou em mobília interativa adjacente (Fonte, Estante, Pedestal/Altar)
    if ((tile == TileType.fountain ||
            tile == TileType.bookshelf ||
            tile == TileType.pedestal) &&
        heroPos.chebyshevTo(target) <= 1) {
      _interactWithFurniture(target, tile);
      notifyListeners();
      return;
    }

    // 4. Se tocou na escadaria de descida sob os pés ou adjacente -> descer andar
    if (tile == TileType.stairsDown && heroPos.chebyshevTo(target) <= 1) {
      if (hasActiveCombat) {
        _log('Derrote os monstros visíveis antes de descer a escadaria!');
      } else {
        _log('Você desce para o nível ${currentDepth + 1}...');
        _enterFloor(currentDepth + 1);
      }
      notifyListeners();
      return;
    }

    // 5. Movimento por pathfinding A*:
    // Em combate ativo: 1 passo tático por clique; fora de combate: segue o caminho inteiro automaticamente!
    final isDoorGoal = tile == TileType.doorUnchecked || tile == TileType.doorLocked;
    final path = Pathfinding.findPath(
      currentMap,
      heroPos,
      target,
      blocked: _occupiedByMonsters(),
      allowGoalNonWalkable: isDoorGoal,
    );
    if (path.isEmpty) return;

    if (hasActiveCombat && !stealthActive) {
      final next = path.first;
      final nextTile = currentMap.tileAt(next);
      if (nextTile == TileType.doorUnchecked || nextTile == TileType.doorLocked) {
        _interactWithDoor(next);
      } else {
        _stepHeroTo(next);
      }
    } else {
      // Inicia auto-walk fluido (dá o 1º passo imediatamente e enfileira o restante)
      autoWalkPath.addAll(path);
      if (tile == TileType.chest || tile == TileType.stairsDown) {
        pendingAutoInteractTarget = target;
      }
      tickAutoWalk();
      return;
    }
    notifyListeners();
  }

  /// Move o herói em uma direção cardinal (teclado WASD / setas).
  void moveByDelta(int dx, int dy) {
    handleTileTap(GridPoint(heroPos.x + dx, heroPos.y + dy));
  }

  void _stepHeroTo(GridPoint next) {
    if (paralyzedTurns > 0) {
      paralyzedTurns--;
      _log('Você está paralisado e perde o turno!');
      _monstersTurn();
      return;
    }

    heroPos = next;
    _recomputeFov();

    final tile = currentMap.tileAt(heroPos);
    if (tile == TileType.chest) {
      _openChest(heroPos);
    } else if (tile == TileType.trapVisible) {
      currentMap.setTile(heroPos, TileType.trapTriggered);
      _log('Você pisou na armadilha!');
      _triggerTrap();
    }

    // Acorda monstros dormindo a até 2 tiles se não estiver furtivo
    if (!stealthActive) {
      for (final m in aliveMonsters) {
        if (m.asleep && m.pos.chebyshevTo(heroPos) <= 2) {
          m.asleep = false;
          _log('${m.name} acordou com os seus passos!');
        }
      }
    }

    // Verifica se há cadáver ou drops físicos nesta posição
    _checkCorpsePickup();
    _checkGroundDropPickup();

    if (hasActiveCombat && !stealthActive) {
      _monstersTurn();
    }
    _autoSave();
  }

  void _spawnDrop(
    GridPoint pos, {
    int coins = 0,
    int keys = 0,
    BackpackItem? item,
    String rarity = 'common',
  }) {
    groundDrops.add(
      GroundDrop(
        id: _nextDropId++,
        pos: pos,
        coins: coins,
        keys: keys,
        item: item,
        rarity: rarity,
      ),
    );
  }

  void _checkGroundDropPickup() {
    final here = groundDrops.where((d) => d.pos == heroPos).toList();
    if (here.isEmpty) return;
    for (final drop in here) {
      if (drop.coins > 0) {
        coins += drop.coins;
        emitVfx('vfx_heal', heroPos, text: '+${drop.coins}\$', colorArgb: 0xFFFFCA28);
        _log('Você coletou ${drop.coins} moeda(s) do chão.');
        groundDrops.remove(drop);
      } else if (drop.keys > 0) {
        keys += drop.keys;
        emitVfx('vfx_heal', heroPos, text: '+1 Chave', colorArgb: 0xFF81D4FA);
        _log('Você pegou uma Chave do chão!');
        groundDrops.remove(drop);
      } else if (drop.item != null) {
        final canStack = backpack.any((b) => b.canStackWith(drop.item!));
        if (canStack || backpack.length < maxBackpackSlots) {
          _addToBackpack(drop.item!);
          emitVfx('vfx_heal', heroPos, text: drop.item!.name, colorArgb: 0xFFFFD54F);
          groundDrops.remove(drop);
        } else {
          _log('Mochila cheia ($maxBackpackSlots/$maxBackpackSlots)! ${drop.item!.name} permanece no chão.');
        }
      }
    }
  }

  /// Larga 1 unidade de um item da mochila fisicamente no chão (estilo SPD).
  void dropBackpackItem(int index) {
    if (index < 0 || index >= backpack.length) return;
    final slotItem = backpack[index];
    final dropped = slotItem.singleCopy();
    if (slotItem.quantity > 1) {
      slotItem.quantity--;
    } else {
      backpack.removeAt(index);
    }
    final rarity = dropped.kind == 'magic' || dropped.kind == 'wonder'
        ? 'magic'
        : (dropped.kind == 'potion_hp' || dropped.kind == 'potion_mana' ? 'potion' : 'common');
    _spawnDrop(heroPos, item: dropped, rarity: rarity);
    _log('Você largou ${dropped.name} no chão.');
    _autoSave();
    notifyListeners();
  }

  /// Desequipa uma peça de armadura e devolve para a mochila (estilo SPD).
  void unequipArmor(String slot) {
    final armor = equippedArmor[slot];
    if (armor == null) return;
    final item = BackpackItem(
      name: armor.name,
      description: '${armor.currentHp}/${armor.maxHp} PV (${armor.slot})${armor.special != null ? " • ${armor.special}" : ""}',
      kind: 'armor',
      armor: armor,
    );
    if (!backpack.any((b) => b.canStackWith(item)) && backpack.length >= maxBackpackSlots) {
      _log('Mochila cheia! Não é possível desequipar ${armor.name}.');
      notifyListeners();
      return;
    }
    equippedArmor.remove(slot);
    _addToBackpack(item);
    _log('Desequipou ${armor.name}.');
    _autoSave();
    notifyListeners();
  }

  void _checkCorpsePickup() {
    final idx = corpses.indexWhere(
      (c) => c.dungeonId == dungeon.id && c.depth == currentDepth && c.pos == heroPos,
    );
    if (idx == -1) return;
    final corpse = corpses.removeAt(idx);
    coins += corpse.coins;
    for (final item in corpse.items) {
      _addToBackpack(item);
    }
    emitVfx('vfx_heal', heroPos, text: 'LOOT!', colorArgb: 0xFFFFCA28);
    _log('Você encontrou o cadáver de ${corpse.heroName}! Recuperou ${corpse.coins} moedas e ${corpse.items.length} item(ns).');
    _autoSave();
  }

  void _interactWithDoor(GridPoint doorPos) {
    final door = currentMap.doors[doorPos];
    if (door == null) return;

    final tile = currentMap.tileAt(doorPos);
    if (tile == TileType.doorLocked) {
      pendingDoorChoice = PendingDoorChoice(
        door: door,
        message: 'Esta porta está TRANCADA. Escolha como abrir:',
      );
      return;
    }

    // Regra NoteQuest: Tabela Abrindo uma Porta (1d6)
    final roll = dice.d6();
    if (roll == 1) {
      _log('Porta (1d6 = 1): Você ativou uma ARMADILHA!');
      _triggerTrap();
      if (status == RunStatus.playing) {
        _openDoorAndGenerate(door, broken: false, loud: true);
      }
    } else if (roll == 2 || roll == 3) {
      currentMap.setTile(doorPos, TileType.doorLocked);
      _log('Porta (1d6 = $roll): Trancada!');
      pendingDoorChoice = PendingDoorChoice(
        door: door,
        message: 'A porta está trancada (1d6 = $roll). Como deseja abrir?',
      );
    } else {
      _log('Porta (1d6 = $roll): Destrancada!');
      _openDoorAndGenerate(door, broken: false, loud: false);
    }
  }

  /// Resolve a escolha de porta trancada: 'lockpick', 'break', 'key', ou 'cancel'.
  void resolveLockedDoor(String action) {
    final choice = pendingDoorChoice;
    pendingDoorChoice = null;
    if (choice == null) return;

    if (action == 'cancel') {
      notifyListeners();
      return;
    }

    if (action == 'key' && (keys > 0 || hasMasterKey)) {
      if (!hasMasterKey) keys--;
      _log(hasMasterKey
          ? 'Você usa a Chave-Mestra e destranca a porta silenciosamente.'
          : 'Você usa uma Chave e destranca a porta.');
      _openDoorAndGenerate(choice.door, broken: false, loud: false);
    } else if (action == 'lockpick') {
      if (heroClass.id == 'chaveiro') {
        _log('Chaveiro: você abre a fechadura sem gastar tochas!');
      } else {
        _consumeTorch('Você gasta 1 tocha para abrir a fechadura.');
        if (status != RunStatus.playing) {
          notifyListeners();
          return;
        }
      }
      _openDoorAndGenerate(choice.door, broken: false, loud: false);
    } else if (action == 'break') {
      _log('Você QUEBRA a porta com estrondo! Os monstros atrás dela estão em alerta!');
      if (heroClass.id == 'lenhador' && dice.d6() == 6) {
        torches = min(10, torches + 1);
        _log('Lenhador: você aproveita a madeira da porta (+1 Tocha)!');
      }
      _openDoorAndGenerate(choice.door, broken: true, loud: true);
    }

    notifyListeners();
  }

  void _openDoorAndGenerate(DoorInfo door, {required bool broken, required bool loud}) {
    currentMap.setTile(door.pos, broken ? TileType.doorBroken : TileType.doorOpen);
    stealthActive = false;

    if (door.toSegmentId == null) {
      final fromSeg = currentMap.segments.firstWhere(
        (s) => s.id == door.fromSegmentId,
        orElse: () => currentMap.segments.first,
      );
      final tableKey = switch (fromSeg.kind) {
        SegmentKind.stairs => 'from_stairs',
        SegmentKind.corridor => 'from_corridor',
        _ => 'from_room',
      };
      final segTable = dungeon.segments[tableKey] ?? dungeon.segments.values.first;
      final segRoll = dice.d6();
      final segEntry = segTable.firstWhere(
        (e) => e.roll.matches(segRoll),
        orElse: () => segTable.first,
      );

      final newSeg = currentMap.carveSegmentBehindDoor(
        door,
        segEntry.text,
        _rng,
        allowStairsDown: currentDepth < 3,
      );
      _log('Novo segmento: ${segEntry.text}');

      if (newSeg != null && newSeg.kind != SegmentKind.stairs) {
        final presetCat = _presetCategoryFor(newSeg, segEntry.text);
        final preset = repo.randomRoomPreset(dungeon.id, currentDepth, presetCat, _rng);
        if (preset != null) {
          currentMap.applyPresetLayout(newSeg, preset, door.direction);
        }
        currentMap.addTacticalFeatures(newSeg, _rng);
      }

      if (newSeg != null && newSeg.kind == SegmentKind.room) {
        _populateRoom(newSeg, loud: loud);
        if (!hasActiveCombat && _rng.nextInt(100) < 22) {
          _triggerRandomRoomMiniEvent(newSeg);
        }
      }
    }

    _recomputeFov();
    if (loud && hasActiveCombat) {
      _log('Os monstros atacam primeiro!');
      _monstersTurn();
    }
  }

  String _presetCategoryFor(RoomSegment seg, String segText) {
    if (seg.kind == SegmentKind.corridor) return 'corridor';
    final lower = segText.toLowerCase();
    if (lower.contains('grande') || lower.contains('salão') || (seg.width >= 7 && seg.height >= 7)) {
      return 'large_hall';
    }
    if (lower.contains('comprid') || seg.width >= 7 || seg.height >= 7) {
      return 'long_room';
    }
    if (lower.contains('pequen') || (seg.width <= 3 && seg.height <= 3)) {
      return 'small_room';
    }
    return 'medium_room';
  }

  void _populateRoom(RoomSegment room, {required bool loud}) {
    // 1. Conteúdo (2d6)
    final contentRoll = dice.rollNd6(2);
    final contentEntry = dungeon.content.firstWhere(
      (e) => e.roll.matches(contentRoll),
      orElse: () => dungeon.content.first,
    );
    room.contentText = contentEntry.text;
    room.canHaveSecret = contentEntry.canHaveSecret;
    currentMap.applyRoomDecor(room, contentEntry.text);
    _log('Conteúdo (2d6 = $contentRoll): ${contentEntry.text}');

    final lower = contentEntry.text.toLowerCase();
    if (lower.contains('baú')) {
      currentMap.setTile(room.center, TileType.chest);
    } else if (lower.contains('moedas')) {
      final gained = dice.d6();
      coins += gained;
      _log('Você coleta $gained moedas na sala.');
    } else if (lower.contains('tesouro')) {
      final qty = lower.contains('2d6') ? dice.rollNd6(2) : (lower.contains('1d6') ? dice.d6() : 1);
      for (var i = 0; i < qty; i++) {
        _grantTreasure();
      }
    } else if (lower.contains('pergaminho')) {
      final qty = dice.d6();
      for (var i = 0; i < qty; i++) {
        _addRandomBasicSpell();
      }
      _log('Você encontra $qty pergaminho(s) de Magia Básica!');
    }

    // 2. Monstros (2d6)
    final monsterRoll = dice.rollNd6(2);
    final template = dungeon.monsters.firstWhere(
      (m) => m.roll.matches(monsterRoll),
      orElse: () => dungeon.monsters.first,
    );

    if (template.isNone) {
      _log('Nenhum monstro nesta sala (2d6 = $monsterRoll).');
      return;
    }

    final count = max(1, dice.eval(template.countExpr));
    _log('Inimigos (2d6 = $monsterRoll): $count x ${template.name} (${template.hp} PV; Dano ${template.damage})!');

    for (var i = 0; i < count; i++) {
      final spawnPos = _findFreeTileInRoom(room);
      final startsAsleep = !loud && _rng.nextInt(100) < 35;
      monsters.add(
        MonsterEntity(
          id: _nextMonsterId++,
          name: template.name,
          maxHp: template.hp,
          damage: template.damage,
          traits: template.traits,
          pos: spawnPos,
          alerted: true,
          asleep: startsAsleep,
        ),
      );
    }
  }

  GridPoint _findFreeTileInRoom(RoomSegment room) {
    for (var attempt = 0; attempt < 25; attempt++) {
      final px = room.x + _rng.nextInt(room.width);
      final py = room.y + _rng.nextInt(room.height);
      final p = GridPoint(px, py);
      if (currentMap.isWalkable(p) &&
          p != heroPos &&
          _monsterAt(p) == null) {
        return p;
      }
    }
    return room.center;
  }

  /// Combate corpo-a-corpo do jogador com todas as regras e traços do NoteQuest.
  void _playerAttackMonster(MonsterEntity target) {
    if (paralyzedTurns > 0) {
      paralyzedTurns--;
      _log('Você está paralisado e não pode atacar!');
      _monstersTurn();
      return;
    }

    stealthActive = false;

    // Regra de Chifre do Rinoceróide ou Duas Mãos sem fonte de luz extra
    var damageExpr = equippedWeapon.damage;
    if (race.id == 'rinoceroide' && useHornAttack) {
      damageExpr = '1d6';
    } else if (equippedWeapon.twoHanded && !hasLantern) {
      if (race.id == 'rinoceroide') {
        damageExpr = '1d6';
        _log('Sem lanterna para arma de Duas Mãos — atacando com chifre (1d6)!');
      } else {
        damageExpr = '1d6-2';
        _log('Arma de Duas Mãos sem Lamparina (uma mão segura a tocha)! Ataque improvisado (1d6-2).');
      }
    }

    final roll = dice.evalDetailed(damageExpr);
    var dmg = roll.total + furyBonusDamage + permanentDamageBonus;

    // Ataque Surpresa estilo SPD (inimigo passando pela porta ou dormindo!)
    final targetTile = currentMap.tileAt(target.pos);
    final isSurprise = target.asleep ||
        targetTile == TileType.doorOpen ||
        targetTile == TileType.doorBroken;
    if (isSurprise) {
      target.asleep = false;
      dmg += 2;
      emitVfx('vfx_lightning', target.pos, text: 'SURPRESA +2!', colorArgb: 0xFFFFCA28);
      _log('ATAQUE SURPRESA em ${target.name} (+2 de dano garantido)!');
    }

    // Bônus de classe Coveiro contra Mortos-Vivos
    if (heroClass.id == 'coveiro' && target.hasTrait('Morto-Vivo')) {
      dmg += 2;
    }

    // Efeitos de Itens Mágicos / Maravilhas
    if (_hasPassiveNamed('destruição')) dmg += 2;
    if (_hasPassiveNamed('da força')) dmg += 1;
    if (_hasPassiveNamed('guerra') && target.name.toLowerCase().contains('anjo')) {
      dmg += 2;
    }
    if (_hasPassiveNamed('matador de dragões') &&
        target.name.toLowerCase().contains('dragão')) {
      dmg *= 2;
    }

    // Arma Vorpal (6 no dado = mata na hora!)
    if (_hasPassiveNamed('vorpal') && roll.rawDie == 6) {
      dmg = target.hp;
      _log('VORPAL! Golpe fatal instantâneo em ${target.name}!');
    }

    // Traço: Ponto Fraco (6 no dado = dobro de dano)
    if (target.hasTrait('Ponto Fraco') && roll.rawDie == 6) {
      dmg *= 2;
      _log('CRÍTICO! Ponto Fraco de ${target.name}: dano dobrado!');
    }

    // Traço: Intangível (ignora dano par — exceto Remo do Barqueiro)
    if (target.hasTrait('Intangível') &&
        dmg.isEven &&
        !_hasPassiveNamed('remo do barqueiro')) {
      _log('${target.name} é Intangível e ignora o dano par ($dmg)!');
      dmg = 0;
    }

    // Traço: Corpo de Pedra (ignora dano <= 3)
    if (target.hasTrait('Corpo de Pedra') && dmg <= 3 && dmg > 0) {
      _log('${target.name} (Corpo de Pedra) ignora $dmg de dano!');
      dmg = 0;
    }

    target.hp -= dmg;
    if (_hasPassiveNamed('vampírica') && dmg > 0) {
      hp = min(maxHp, hp + 1);
      emitVfx('vfx_heal', heroPos, text: '+1', colorArgb: 0xFF66BB6A);
    }
    emitVfx(
      'vfx_slash',
      target.pos,
      text: dmg > 0 ? '-$dmg' : '0',
      colorArgb: dmg > 0 ? 0xFFFFD54F : 0xFFB0BEC5,
    );
    _log('Você ataca ${target.name} (dado: ${roll.rawDie}) causando $dmg de dano.');

    // Triggers de "quando cair 1 no dado de dano"
    if (roll.rawDie == 1 && target.isAlive) {
      _triggerMonsterRollOneTraits(target);
    }

    if (!target.isAlive) {
      _handleMonsterDefeated(target);
    }

    if (status == RunStatus.playing) {
      _monstersTurn();
    }
  }

  void _triggerMonsterRollOneTraits(MonsterEntity m) {
    if (m.hasTrait('Explosivo')) {
      final explosionDmg = max(1, m.hp);
      m.hp = 0;
      emitVfx('vfx_fireball', m.pos, text: 'BOOM!', colorArgb: 0xFFFF7043);
      _log('BOOM! ${m.name} explode causando $explosionDmg de dano!');
      _applyDamageToHero(explosionDmg, ignoreArmor: false, source: '${m.name} (Explosão)');
    }
    if (m.hasTrait('Fogo')) {
      m.pendingBonusDamage += 10;
      _log('${m.name} prepara ataque de Fogo (+10 dano no próximo turno)!');
    }
    if (m.hasTrait('Horda')) {
      final seg = currentMap.segmentAt(m.pos);
      final pos = seg != null ? _findFreeTileInRoom(seg) : m.pos;
      monsters.add(MonsterEntity(
        id: _nextMonsterId++,
        name: 'Orc (Horda)',
        maxHp: 6,
        damage: 3,
        traits: const [],
        pos: pos,
      ));
      _log('HORDA! Um Orc (6 PV; Dano 3) entra na sala!');
    }
    if (m.hasTrait('Magia')) {
      final bonus = dice.d6();
      m.pendingBonusDamage += bonus;
      _log('${m.name} conjura Magia (+$bonus de dano no próximo ataque)!');
    }
    if (m.hasTrait('Morte Súbita')) {
      m.pendingInstantKill = true;
      _log('PERIGO! ${m.name} prepara golpe de Morte Súbita!');
    }
    if (m.hasTrait('Necromancia')) {
      final seg = currentMap.segmentAt(m.pos);
      final pos = seg != null ? _findFreeTileInRoom(seg) : m.pos;
      monsters.add(MonsterEntity(
        id: _nextMonsterId++,
        name: 'Esqueleto',
        maxHp: 4,
        damage: 1,
        traits: const ['Morto-Vivo'],
        pos: pos,
      ));
      _log('NECROMANCIA! Surge um Esqueleto (4 PV; Dano 1; Morto-Vivo)!');
    }
    if (m.hasTrait('Regeneração')) {
      m.hp = min(m.maxHp, m.hp + 6);
      _log('${m.name} regenera 6 PV (agora ${m.hp}/${m.maxHp})!');
    }
    if (m.hasTrait('Paralisar')) {
      if (_hasPassiveNamed('rainha aranha')) {
        _log('Armadura da Rainha Aranha: você ignora o efeito Paralisar!');
      } else {
        final turns = dice.d6();
        paralyzedTurns += turns;
        emitVfx('vfx_ice', heroPos, text: 'PARALISADO', colorArgb: 0xFF80DEEA);
        _log('${m.name} te paralisa por $turns turno(s)!');
      }
    }
  }

  void _handleMonsterDefeated(MonsterEntity m) {
    // Traço: Morto-Vivo (1d6 == 1 volta com 1 PV — ignorado por Amuleto dos Mortos)
    if (m.hasTrait('Morto-Vivo') &&
        !_hasPassiveNamed('amuleto dos mortos') &&
        dice.d6() == 1) {
      m.hp = 1;
      _log('${m.name} (Morto-Vivo) se ergue novamente com 1 PV!');
      return;
    }

    _log('${m.name} foi derrotado!');

    // Vantagem Homem-Gosma
    if (race.id == 'homem_gosma') {
      hp = maxHp;
      emitVfx('vfx_heal', heroPos, text: 'ENGOLFAR!', colorArgb: 0xFF66BB6A);
      _log('Homem-Gosma: você engolfa o corpo e recupera todos os PV!');
    }

    // Vantagem Cozinheiro: ganha 1 Provisão por monstro que não seja Morto-Vivo
    if (heroClass.id == 'cozinheiro' && !m.hasTrait('Morto-Vivo')) {
      _addToBackpack(BackpackItem(
        name: 'Provisão',
        description: 'Refeição preparada pelo Cozinheiro. Coma para recuperar +3 PV (ou venda na cidade).',
        kind: 'provision',
        sellValue: 1,
      ));
      _log('Cozinheiro: você preparou +1 Provisão com os restos de ${m.name}!');
    }

    // Traço: Espólios (agora dropa fisicamente no chão estilo SPD!)
    if (m.hasTrait('Espólios')) {
      final r = dice.d6();
      if (r == 6) {
        _log('Espólios (6): ${m.name} deixou cair um Tesouro no chão!');
        _grantTreasure(dropAt: m.pos);
      } else if (r == 5) {
        _spawnDrop(m.pos, keys: 1, rarity: 'magic');
        _log('Espólios (5): ${m.name} deixou cair 1 Chave no chão!');
      } else {
        _spawnDrop(m.pos, coins: 1, rarity: 'gold');
        _log('Espólios ($r): ${m.name} deixou cair 1 moeda no chão.');
      }
    }

    // Vitória se todos os chefes da Sala Final foram derrotados
    if (m.isBoss && aliveMonsters.where((x) => x.isBoss).isEmpty) {
      dungeonsCleared++;
      final lootCount = dice.rollNd6(2);
      _log('VITÓRIA! Chefe derrotado! Você conquista $lootCount Tesouros!');
      for (var i = 0; i < lootCount; i++) {
        _grantTreasure();
      }
      furyBonusDamage = 0;
      status = RunStatus.victory;
      _autoSave();
    } else if (!hasActiveCombat) {
      furyBonusDamage = 0;
    }
  }

  void _monstersTurn() {
    final active = aliveMonsters
        .where((m) =>
            m.alerted &&
            !m.asleep &&
            currentMap.visibility[m.pos.y][m.pos.x] == VisibilityState.visible)
        .toList();

    for (final m in active) {
      if (status != RunStatus.playing) break;
      if (m.skipTurns > 0) {
        m.skipTurns--;
        _log('${m.name} está congelado/atordoado e não ataca.');
        continue;
      }

      // Goblin covarde com 1 PV tenta recuar 1 passo
      if (m.isCoward && m.hp == 1 && m.pos.chebyshevTo(heroPos) <= 2) {
        GridPoint? bestFlee;
        var bestDist = m.pos.manhattanTo(heroPos);
        for (final d in const [GridPoint(0, -1), GridPoint(0, 1), GridPoint(-1, 0), GridPoint(1, 0)]) {
          final np = m.pos + d;
          if (currentMap.isWalkable(np) && np != heroPos && _monsterAt(np) == null) {
            final dist = np.manhattanTo(heroPos);
            if (dist > bestDist) {
              bestDist = dist;
              bestFlee = np;
            }
          }
        }
        if (bestFlee != null) {
          m.pos = bestFlee;
          _checkMonsterSteppedOnTrap(m);
          _log('${m.name} tenta fugir em pânico!');
          continue;
        }
      }

      final dist = m.pos.chebyshevTo(heroPos);
      // Inimigo à distância (Cultista, Anjo Sentinela, Olho, Necromante, Lich)
      if (m.isRanged && dist > 1 && dist <= 4) {
        final dmg = max(1, m.damage);
        emitVfx('vfx_ice', heroPos, text: 'PROJÉTIL', colorArgb: 0xFF80DEEA);
        _applyDamageToHero(dmg, ignoreArmor: m.hasTrait('Veneno'), source: '${m.name} (À Distância)');
        continue;
      }

      if (dist <= 1) {
        if (m.pendingInstantKill) {
          m.pendingInstantKill = false;
          if (_hasPassiveNamed('dos deuses')) {
            _log('Armadura dos Deuses: você ignora Morte Súbita!');
          } else {
            emitVfx('vfx_death', heroPos, text: 'MORTE!', colorArgb: 0xFFE040FB);
            _killHero('Morte Súbita de ${m.name}');
            return;
          }
        }
        var dmg = m.damage + m.pendingBonusDamage;
        if (currentMap.tileAt(m.pos) == TileType.water && m.hasTrait('Fogo')) {
          dmg = m.damage; // Água apaga bônus de fogo!
        }
        m.pendingBonusDamage = 0;
        _applyDamageToHero(
          dmg,
          ignoreArmor: m.hasTrait('Veneno'),
          source: m.name,
        );
      } else {
        // Move 1 passo em direção ao herói (estilo SPD)
        final path = Pathfinding.findPath(
          currentMap,
          m.pos,
          heroPos,
          blocked: _occupiedByMonsters(except: m.pos),
          allowGoalNonWalkable: true,
        );
        if (path.isNotEmpty && path.first != heroPos) {
          m.pos = path.first;
          _checkMonsterSteppedOnTrap(m);
        }
      }
    }
  }

  void _checkMonsterSteppedOnTrap(MonsterEntity m) {
    if (currentMap.tileAt(m.pos) != TileType.trapVisible) return;
    currentMap.setTile(m.pos, TileType.trapTriggered);
    m.hp -= 5;
    emitVfx('vfx_poison', m.pos, text: 'ARMADILHA -5', colorArgb: 0xFF81C784);
    _log('TÁTICO! ${m.name} pisou na armadilha e sofreu 5 de dano!');
    if (!m.isAlive) {
      _handleMonsterDefeated(m);
    }
  }

  /// Interação com mobília da sala (Fonte, Estante de Livros, Pedestal/Altar).
  void _interactWithFurniture(GridPoint pos, TileType type) {
    if (currentMap.usedInteractables.contains(pos)) {
      _log('Você já interagiu com este objeto.');
      return;
    }

    if (type == TileType.bookshelf) {
      currentMap.usedInteractables.add(pos);
      final r = dice.d6();
      if (r >= 5) {
        final spell = repo.basicSpellBy1d6(dice.d6());
        _addToBackpack(BackpackItem(
          name: 'Pergaminho: ${spell.name}',
          description: spell.effect,
          kind: 'scroll',
          scrollSpell: spell,
        ));
        emitVfx('vfx_teleport', pos, text: 'PERGAMINHO!', colorArgb: 0xFF64B5F6);
        _log('Estante: você encontrou um Pergaminho de ${spell.name}!');
      } else if (r >= 3) {
        final seg = currentMap.segmentAt(heroPos);
        if (seg != null && seg.canHaveSecret) {
          emitVfx('vfx_heal', pos, text: 'PISTA!', colorArgb: 0xFFFFCA28);
          _log('Estante: anotações antigas confirmam uma Passagem Secreta nesta sala!');
        } else {
          coins += 2;
          emitVfx('vfx_heal', pos, text: '+2\$', colorArgb: 0xFFFFCA28);
          _log('Estante: você achou 2 moedas escondidas entre livros empoeirados.');
        }
      } else {
        _log('Estante: apenas tomos ilegíveis e pó.');
      }
      _autoSave();
      return;
    }

    if (type == TileType.fountain) {
      pendingRoomEvent = PendingRoomEvent(
        eventType: 'fountain',
        title: dungeon.id == 'laboratorio' ? 'Caldeirão Alquímico' : 'Fonte Cristalina',
        description: dungeon.id == 'laboratorio'
            ? 'Um líquido borbulhante brilha dentro do caldeirão. O que deseja fazer?'
            : 'Água pura e luminosa brota desta fonte antiga. Escolha como usá-la:',
        iconAsset: 'assets/images/ui/item_potion.png',
        tilePos: pos,
        choices: const [
          RoomEventChoice(id: 'drink', label: 'Beber (Cura todos os PV)'),
          RoomEventChoice(id: 'wash', label: 'Lavar Armadura (+3 PV durabilidade)'),
          RoomEventChoice(id: 'leave', label: 'Deixar quieto'),
        ],
      );
      return;
    }

    if (type == TileType.pedestal) {
      pendingRoomEvent = PendingRoomEvent(
        eventType: 'pedestal',
        title: 'Altar Antigo',
        description: 'Uma energia ancestral pulsa sobre este pedestal de pedra.',
        iconAsset: 'assets/images/ui/item_gem.png',
        tilePos: pos,
        choices: [
          RoomEventChoice(
            id: 'offer_gold',
            label: 'Oferecer 10 moedas (+1 Dano Permanente)',
            enabled: coins >= 10,
          ),
          const RoomEventChoice(
            id: 'touch_relic',
            label: 'Tocar na Relíquia (Risco / Tesouro)',
          ),
          const RoomEventChoice(id: 'leave', label: 'Afastar-se'),
        ],
      );
    }
  }

  void _triggerRandomRoomMiniEvent(RoomSegment seg) {
    final roll = _rng.nextInt(4);
    if (roll == 0) {
      pendingRoomEvent = PendingRoomEvent(
        eventType: 'goblin_merchant',
        title: 'Mercador Goblin Escondido',
        description: 'Um goblin mascate sussurra das sombras: "Psiu! Negócio rápido, sem brigas!"',
        iconAsset: 'assets/images/sprites/mob_goblin.png',
        tilePos: seg.center,
        choices: [
          RoomEventChoice(
            id: 'buy_potion',
            label: 'Comprar Poção de Vida (5 moedas)',
            enabled: coins >= 5,
          ),
          RoomEventChoice(
            id: 'buy_scroll',
            label: 'Comprar Pergaminho Mágico (4 moedas)',
            enabled: coins >= 4,
          ),
          const RoomEventChoice(id: 'leave', label: 'Recusar e seguir'),
        ],
      );
    } else if (roll == 1) {
      pendingRoomEvent = PendingRoomEvent(
        eventType: 'wounded_hero',
        title: 'Aventureiro Ferido',
        description: 'Um explorador caído pede ajuda: "Uma tocha... ou uma poção... e te dou meu tesouro!"',
        iconAsset: 'assets/images/sprites/hero_rogue.png',
        tilePos: seg.center,
        choices: [
          RoomEventChoice(
            id: 'help_torch',
            label: 'Doar 1 Tocha (ganha 1 Tesouro)',
            enabled: torches > 2,
          ),
          const RoomEventChoice(id: 'leave', label: 'Seguir em frente'),
        ],
      );
    } else if (roll == 2) {
      pendingRoomEvent = PendingRoomEvent(
        eventType: 'mimic_chest',
        title: 'Baú Suspeito',
        description: 'Um baú ornamentado respira levemente no canto da sala. Pode conter riqueza... ou dentes!',
        iconAsset: 'assets/images/ui/item_chest.png',
        tilePos: seg.center,
        choices: const [
          RoomEventChoice(id: 'open_mimic', label: 'Arriscar e Abrir'),
          RoomEventChoice(id: 'leave', label: 'Ignorar por segurança'),
        ],
      );
    } else {
      pendingRoomEvent = PendingRoomEvent(
        eventType: 'shrine',
        title: 'Santuário Esquecido',
        description: 'Velas acesas sozinhas iluminam uma inscrição sobre sacrifício e vigor.',
        iconAsset: 'assets/images/ui/ui_heart.png',
        tilePos: seg.center,
        choices: [
          RoomEventChoice(
            id: 'blood_pact',
            label: 'Sacrificar 3 PV (+2 PV Máximo Permanente)',
            enabled: hp > 4,
          ),
          const RoomEventChoice(id: 'pray_light', label: 'Rezar pela Luz (+1 Tocha)'),
          const RoomEventChoice(id: 'leave', label: 'Ignorar'),
        ],
      );
    }
  }

  /// Resolve a escolha feita em um modal de mobília interativa ou mini-evento de sala.
  void resolveRoomEvent(String choiceId) {
    final ev = pendingRoomEvent;
    pendingRoomEvent = null;
    if (ev == null) return;

    if (choiceId == 'leave') {
      notifyListeners();
      return;
    }

    if (ev.tilePos != null && (ev.eventType == 'fountain' || ev.eventType == 'pedestal')) {
      currentMap.usedInteractables.add(ev.tilePos!);
    }

    switch (choiceId) {
      case 'drink':
        hp = maxHp;
        emitVfx('vfx_heal', heroPos, text: 'PV CHEIO!', colorArgb: 0xFF66BB6A);
        _log('Você bebeu da fonte e recuperou todos os PV ($hp/$maxHp)!');
      case 'wash':
        if (equippedArmor.isNotEmpty) {
          for (final a in equippedArmor.values) {
            a.currentHp = min(a.maxHp, a.currentHp + 3);
          }
          emitVfx('vfx_ice', heroPos, text: '+ARMADURA', colorArgb: 0xFF64B5F6);
          _log('Águas puras restauraram +3 PV em suas armaduras!');
        } else {
          hp = min(maxHp, hp + 3);
          _log('Sem armadura equipada, você lavou os ferimentos (+3 PV).');
        }
      case 'offer_gold':
        if (coins >= 10) {
          coins -= 10;
          permanentDamageBonus += 1;
          emitVfx('vfx_lightning', heroPos, text: '+1 DANO PERM!', colorArgb: 0xFFFFCA28);
          _log('O Altar aceitou 10 moedas! Você ganhou +1 de dano permanente!');
        }
      case 'touch_relic':
        if (dice.d6() >= 4) {
          _log('A relíquia brilha! Você recebeu um Tesouro do Altar!');
          _grantTreasure(dropAt: heroPos);
        } else {
          _log('A relíquia disparou uma armadilha mágica!');
          _triggerTrap();
        }
      case 'buy_potion':
        if (coins >= 5) {
          coins -= 5;
          _addToBackpack(BackpackItem(
            name: 'Poção de Vida',
            description: 'Recupera todos os PV.',
            kind: 'potion_hp',
          ));
          _log('Mercador Goblin: comprou Poção de Vida (-5 moedas).');
        }
      case 'buy_scroll':
        if (coins >= 4) {
          coins -= 4;
          final spell = repo.basicSpellBy1d6(dice.d6());
          _addToBackpack(BackpackItem(
            name: 'Pergaminho: ${spell.name}',
            description: spell.effect,
            kind: 'scroll',
            scrollSpell: spell,
          ));
          _log('Mercador Goblin: comprou Pergaminho de ${spell.name} (-4 moedas).');
        }
      case 'help_torch':
        if (torches > 2) {
          torches--;
          _log('O aventureiro agradece e te entrega um Tesouro!');
          _grantTreasure();
        }
      case 'open_mimic':
        if (_rng.nextBool()) {
          _log('Era um baú verdadeiro! Você encontrou 2 Tesouros!');
          _grantTreasure();
          _grantTreasure();
        } else {
          final pos = ev.tilePos ?? heroPos;
          monsters.add(MonsterEntity(
            id: _nextMonsterId++,
            name: 'Mímico Faminto',
            maxHp: 12,
            damage: 4,
            traits: const ['Espólios'],
            pos: pos == heroPos ? _findFreeTileInRoom(currentMap.segmentAt(heroPos) ?? currentMap.segments.first) : pos,
          ));
          emitVfx('vfx_death', pos, text: 'MÍMICO!', colorArgb: 0xFFE040FB);
          _log('EMBOSCADA! O baú era um Mímico Faminto (12 PV; Dano 4)!');
        }
      case 'blood_pact':
        if (hp > 4) {
          hp -= 3;
          maxHp += 2;
          emitVfx('vfx_heal', heroPos, text: '+2 PV MÁX', colorArgb: 0xFFFF5252);
          _log('Pacto aceito: -3 PV agora, +2 PV Máximo permanente ($maxHp)!');
        }
      case 'pray_light':
        torches = min(10, torches + 1);
        emitVfx('vfx_heal', heroPos, text: '+1 Tocha', colorArgb: 0xFFFFCA28);
        _log('Uma chama surge no santuário (+1 Tocha).');
    }

    _autoSave();
    notifyListeners();
  }

  void _applyDamageToHero(int amount, {required bool ignoreArmor, required String source}) {
    if (amount <= 0) return;
    var remaining = amount;

    if (!ignoreArmor && equippedArmor.isNotEmpty) {
      final destroyed = <String>[];
      for (final entry in equippedArmor.entries) {
        if (remaining <= 0) break;
        final piece = entry.value;
        if (piece.currentHp <= 0) continue;
        final absorbed = min(piece.currentHp, remaining);
        piece.currentHp -= absorbed;
        remaining -= absorbed;
        if (piece.currentHp <= 0) {
          destroyed.add(entry.key);
          _log('Sua armadura (${piece.name}) foi DESTRUÍDA!');
        }
      }
      for (final k in destroyed) {
        equippedArmor.remove(k);
      }
    }

    if (remaining > 0) {
      hp -= remaining;
      emitVfx(
        ignoreArmor ? 'vfx_poison' : 'vfx_slash',
        heroPos,
        text: '-$remaining',
        colorArgb: ignoreArmor ? 0xFF81C784 : 0xFFEF5350,
      );
      _log('$source causa $remaining de dano${ignoreArmor ? " (Veneno ignora armadura!)" : ""}. PV: ${max(0, hp)}/$maxHp.');
    } else {
      emitVfx('vfx_slash', heroPos, text: 'BLOQ', colorArgb: 0xFF90CAF9);
      _log('Sua armadura absorveu todo o ataque de $source ($amount de dano).');
    }

    if (hp <= 0) {
      _killHero('Morto por $source');
    }
  }

  void _triggerTrap() {
    final seg = currentMap.segmentAt(heroPos);
    if (seg != null && seg.trapDisarmed) {
      _log('As armadilhas desta sala já foram desarmadas!');
      return;
    }
    if (ignoreNextTrap) {
      ignoreNextTrap = false;
      _log('Poção da Sorte: você ignorou a armadilha!');
      return;
    }

    final roll = dice.d6();
    final trap = dungeon.traps.firstWhere(
      (t) => t.roll.matches(roll),
      orElse: () => dungeon.traps.first,
    );
    _log('Armadilha (1d6 = $roll): ${trap.text}');
    final lower = trap.text.toLowerCase();

    if (lower.contains('nada acontece') || lower.contains('click')) return;

    if (lower.contains('lâmina') && lower.contains('teto')) {
      final check = dice.d6();
      if (check == 1) {
        _killHero('Decapitado por lâmina de teto');
      } else if (check == 2) {
        armsLost++;
        _log('Lâmina (1d6 = 2): Você perdeu um braço!');
      } else {
        _log('Lâmina (1d6 = $check): Você escapou por um triz!');
      }
    } else if (lower.contains('fosso') || lower.contains('tocha')) {
      _consumeTorch('Você gasta 1 tocha para sair da armadilha.');
    } else {
      final dmgMatch = RegExp(r'\((\d+)\s*de\s*dano\)').firstMatch(lower);
      if (dmgMatch != null) {
        final dmg = int.parse(dmgMatch.group(1)!);
        _applyDamageToHero(dmg, ignoreArmor: false, source: 'Armadilha');
      }
    }
  }

  void _openChest(GridPoint pos) {
    currentMap.setTile(pos, TileType.chestOpened);
    final d1 = dice.d6();
    final d2 = dice.d6();
    if (d1 == 1 && d2 == 1) {
      _log('Baú (1 e 1): Vazio e ativou uma ARMADILHA!');
      _triggerTrap();
      return;
    }
    var gainedCoins = max(d1, d2);
    if (_hasPassiveNamed('leprechaun')) {
      gainedCoins *= 2;
    }
    final treasures = min(d1, d2);
    coins += gainedCoins;
    emitVfx('vfx_heal', pos, text: '+$gainedCoins\$', colorArgb: 0xFFFFCA28);
    _log('Baú ($d1 e $d2): +$gainedCoins moedas e $treasures Tesouro(s)!');
    for (var i = 0; i < treasures; i++) {
      _grantTreasure();
    }
  }

  void _grantTreasure({GridPoint? dropAt}) {
    final table = dungeon.rewards['tesouro'];
    if (table == null || table.isEmpty) return;
    final r = dice.d6();
    final entry = table.firstWhere((e) => e.roll.matches(r), orElse: () => table.first);
    final text = entry.text;
    final lower = text.toLowerCase();

    if (lower.contains('coluna maravilha')) {
      _grantFromRewardColumn('maravilha', 'wonder', dropAt: dropAt);
      return;
    }
    if (lower.contains('coluna item mágico')) {
      _grantFromRewardColumn('item_magico', 'magic', dropAt: dropAt);
      return;
    }
    if (lower.contains('tabela arma') && dungeon.weapons.isNotEmpty) {
      final w = dungeon.weapons[dice.d6().clamp(1, dungeon.weapons.length) - 1];
      _deliverItem(
        BackpackItem(
          name: w.name,
          description: 'Dano ${w.damage}${w.twoHanded ? " (Duas Mãos)" : ""}',
          kind: 'weapon',
          weapon: w,
        ),
        dropAt: dropAt,
        rarity: 'common',
      );
      return;
    }
    if (lower.contains('poção de vida')) {
      _deliverItem(
        BackpackItem(
          name: 'Poção de Vida',
          description: 'Recupera todos os PV.',
          kind: 'potion_hp',
        ),
        dropAt: dropAt,
        rarity: 'potion',
      );
      return;
    }
    if (lower.contains('poção de magia') || lower.contains('poção de mana')) {
      _deliverItem(
        BackpackItem(
          name: 'Poção de Magia',
          description: 'Recupera todos os usos de Magia.',
          kind: 'potion_mana',
        ),
        dropAt: dropAt,
        rarity: 'potion',
      );
      return;
    }
    if (lower.contains('pergaminho mágico')) {
      final spell = repo.basicSpellBy1d6(dice.d6());
      _deliverItem(
        BackpackItem(
          name: 'Pergaminho: ${spell.name}',
          description: spell.effect,
          kind: 'scroll',
          scrollSpell: spell,
        ),
        dropAt: dropAt,
        rarity: 'magic',
      );
      return;
    }
    if (lower.contains('jóia')) {
      final val = dice.rollNd6(2) * 10;
      _deliverItem(
        BackpackItem(
          name: 'Jóia Valiosa',
          description: 'Vale $val moedas na cidade.',
          kind: 'treasure',
          sellValue: val,
        ),
        dropAt: dropAt,
        rarity: 'gold',
      );
      return;
    }

    _deliverItem(
      BackpackItem(
        name: text.split('(').first.trim(),
        description: text,
        kind: 'treasure',
        sellValue: 3,
      ),
      dropAt: dropAt,
      rarity: 'gold',
    );
  }

  void _grantFromRewardColumn(String col, String kind, {GridPoint? dropAt}) {
    final table = dungeon.rewards[col];
    if (table == null || table.isEmpty) return;
    final entry = table[dice.d6() - 1];
    final lower = entry.text.toLowerCase();

    if (lower.contains('chave mestra')) {
      hasMasterKey = true;
      _log('Maravilha: você encontrou a CHAVE-MESTRA!');
      return;
    }
    if (lower.contains('lamparina')) {
      hasLantern = true;
      _log('Maravilha: você encontrou uma LAMPARINA (mãos livres)!');
      return;
    }
    if (lower.contains('safira da magia')) {
      _addRandomBasicSpell();
      _log('Safira da Magia: você aprendeu uma nova Magia Básica!');
      return;
    }

    // Se for [Armadura] ... ou [Arma] ... gera equipável real com stats!
    if (entry.text.contains('[Armadura]') && dungeon.armors.isNotEmpty) {
      final base = dungeon.armors[dice.d6().clamp(1, dungeon.armors.length) - 1];
      final suffix = entry.text.replaceFirst('[Armadura]', '').split('(').first.trim();
      final fullName = '${base.name} $suffix';
      final armor = ArmorDef(
        name: fullName,
        maxHp: base.maxHp + (lower.contains('+2 pv') ? 2 : (lower.contains('+1 pv') ? 1 : 0)),
        slot: base.slot,
        special: entry.text,
      );
      _deliverItem(
        BackpackItem(
          name: fullName,
          description: entry.text,
          kind: 'armor',
          armor: armor,
        ),
        dropAt: dropAt,
        rarity: 'magic',
      );
      return;
    }
    if (entry.text.contains('[Arma]') && dungeon.weapons.isNotEmpty) {
      final base = dungeon.weapons[dice.d6().clamp(1, dungeon.weapons.length) - 1];
      final suffix = entry.text.replaceFirst('[Arma]', '').split('(').first.trim();
      final fullName = '${base.name} $suffix';
      final weapon = WeaponDef(
        name: fullName,
        damage: base.damage,
        twoHanded: base.twoHanded,
        special: entry.text,
      );
      _deliverItem(
        BackpackItem(
          name: fullName,
          description: '${base.damage} • ${entry.text}',
          kind: 'weapon',
          weapon: weapon,
        ),
        dropAt: dropAt,
        rarity: 'magic',
      );
      return;
    }

    _deliverItem(
      BackpackItem(
        name: entry.text.split('(').first.trim(),
        description: entry.text,
        kind: kind,
      ),
      dropAt: dropAt,
      rarity: 'magic',
    );
  }

  void _deliverItem(BackpackItem item, {GridPoint? dropAt, String rarity = 'common'}) {
    if (dropAt != null) {
      _spawnDrop(dropAt, item: item, rarity: rarity);
      return;
    }
    _addToBackpack(item, rarity: rarity);
  }

  void _addToBackpack(BackpackItem item, {String rarity = 'common'}) {
    // Stack infinito para itens exatamente iguais no mesmo slot!
    for (final existing in backpack) {
      if (existing.canStackWith(item)) {
        existing.quantity += item.quantity;
        _log('Item obtido: ${item.name} (x${existing.quantity}).');
        return;
      }
    }
    if (backpack.length >= maxBackpackSlots) {
      _spawnDrop(heroPos, item: item, rarity: rarity);
      _log('Mochila cheia ($maxBackpackSlots/$maxBackpackSlots)! ${item.name} caiu no chão.');
      return;
    }
    backpack.add(item);
    _log('Item obtido: ${item.name}.');
  }

  void _consumeOneFromBackpack(int index) {
    if (index < 0 || index >= backpack.length) return;
    if (backpack[index].quantity > 1) {
      backpack[index].quantity--;
    } else {
      backpack.removeAt(index);
    }
  }

  /// Habilidade de Classe (Ferreiro): recupera todos os PV das armaduras gastando 1 Tocha.
  void ferreiroRepairArmorWithTorch() {
    if (heroClass.id != 'ferreiro' || status != RunStatus.playing) return;
    if (equippedArmor.isEmpty) {
      _log('Ferreiro: você não tem nenhuma armadura equipada para reparar.');
      notifyListeners();
      return;
    }
    _consumeTorch('Ferreiro: você usa 1 tocha para forjar e reparar suas armaduras!');
    if (status != RunStatus.playing) {
      notifyListeners();
      return;
    }
    for (final a in equippedArmor.values) {
      a.currentHp = a.maxHp;
    }
    emitVfx('vfx_heal', heroPos, text: 'FORJADO!', colorArgb: 0xFFFFB74D);
    _autoSave();
    notifyListeners();
  }

  /// Habilidade Racial (Rinoceróide): alterna entre atacar com o Chifre (1d6) ou a Arma equipada.
  void toggleRhinoHornAttack() {
    if (race.id != 'rinoceroide') return;
    useHornAttack = !useHornAttack;
    _log(useHornAttack
        ? 'Rinoceróide: modo de ataque alterado para Chifre (1d6).'
        : 'Rinoceróide: modo de ataque alterado para ${equippedWeapon.name} (${equippedWeapon.damage}).');
    notifyListeners();
  }

  /// Ação especial: Desarmar Armadilhas na sala atual (1 tocha).
  void disarmTrapsInRoom() {
    if (status != RunStatus.playing) return;
    final seg = currentMap.segmentAt(heroPos);
    if (seg == null) return;
    if (seg.trapDisarmed) {
      _log('As armadilhas desta sala já estão desarmadas.');
      notifyListeners();
      return;
    }
    _consumeTorch('Você desarma as armadilhas da sala (1 tocha).');
    if (status != RunStatus.playing) {
      notifyListeners();
      return;
    }
    seg.trapDisarmed = true;
    emitVfx('vfx_heal', heroPos, text: 'DESARMADO', colorArgb: 0xFF81C784);
    _autoSave();
    notifyListeners();
  }

  /// Ação especial: Procurar Passagem Secreta (1 tocha).
  void searchSecretPassage() {
    if (status != RunStatus.playing) return;
    final seg = currentMap.segmentAt(heroPos);
    if (seg == null || !seg.canHaveSecret || seg.secretSearched) {
      _log('Não há indícios de passagem secreta nesta sala.');
      notifyListeners();
      return;
    }

    _consumeTorch('Você procura passagens secretas (1 tocha)...');
    if (status != RunStatus.playing) {
      notifyListeners();
      return;
    }

    seg.secretSearched = true;
    final roll = race.id == 'anao' ? dice.d6Advantage() : dice.d6();
    final entry = dungeon.secretPassage.firstWhere(
      (e) => e.roll.matches(roll),
      orElse: () => dungeon.secretPassage.first,
    );
    _log('Passagem Secreta (1d6 = $roll): ${entry.text}');

    final lower = entry.text.toLowerCase();
    if (lower.contains('armadilha')) {
      _triggerTrap();
    } else if (lower.contains('baú')) {
      currentMap.setTile(heroPos, TileType.chest);
      _openChest(heroPos);
    } else if (lower.contains('escadaria')) {
      currentMap.setTile(seg.center, TileType.stairsDown);
      _log('Uma escadaria secreta se revelou no centro da sala!');
    }
    notifyListeners();
  }

  /// Ação especial: Mover em Silêncio (1 tocha).
  void attemptStealth() {
    if (status != RunStatus.playing) return;
    final seg = currentMap.segmentAt(heroPos);
    if (seg != null && seg.isBossRoom) {
      _log('Você não pode mover em silêncio na Sala Final!');
      notifyListeners();
      return;
    }
    _consumeTorch('Você tenta Mover em Silêncio (1 tocha)...');
    if (status != RunStatus.playing) {
      notifyListeners();
      return;
    }

    final visibleMonsters = aliveMonsters
        .where((m) => currentMap.visibility[m.pos.y][m.pos.x] == VisibilityState.visible)
        .toList();
    var detected = false;
    for (final _ in visibleMonsters) {
      final r = race.id == 'pequenino' ? dice.d6Advantage() : dice.d6();
      if (r == 1) detected = true;
    }

    if (detected) {
      stealthActive = false;
      _log('Você fez barulho! Os monstros te detectaram e atacam!');
      _monstersTurn();
    } else {
      stealthActive = true;
      _log('Sucesso! Você está oculto nas sombras.');
    }
    notifyListeners();
  }

  /// Conjura uma magia da lista do personagem.
  void castSpell(SpellSlot slot) {
    if (status != RunStatus.playing || slot.usesRemaining <= 0) return;
    slot.usesRemaining--;

    switch (slot.spell.id) {
      case 'cura':
        hp = min(maxHp, hp + 5);
        emitVfx('vfx_heal', heroPos, text: '+5 PV', colorArgb: 0xFF66BB6A);
        _log('Magia Cura: +5 PV ($hp/$maxHp).');
      case 'luz':
        torches = min(10, torches + 1);
        emitVfx('vfx_heal', heroPos, text: '+1 Tocha', colorArgb: 0xFFFFCA28);
        _log('Magia Luz: globo mágico criado (+1 Tocha).');
      case 'teletransporte':
        heroPos = currentMap.segments.first.center;
        _recomputeFov();
        emitVfx('vfx_teleport', heroPos, text: 'TELEPORT', colorArgb: 0xFFCE93D8);
        _log('Magia Teletransporte: você retornou à entrada do andar!');
      case 'raio_de_gelo':
        final target = _nearestVisibleMonster();
        if (target != null) {
          target.hp -= 4;
          target.skipTurns += 1;
          emitVfx('vfx_ice', target.pos, text: '-4 GELO', colorArgb: 0xFF80DEEA);
          _log('Raio de Gelo atinge ${target.name} (4 dano + congelado 1 turno)!');
          if (!target.isAlive) _handleMonsterDefeated(target);
        } else {
          _log('Raio de Gelo disparado no vazio.');
        }
      case 'relampago':
        final target = _nearestVisibleMonster();
        if (target != null) {
          final onWater = currentMap.tileAt(target.pos) == TileType.water;
          final dmg = onWater ? 9 : 6;
          target.hp -= dmg;
          emitVfx('vfx_lightning', target.pos, text: onWater ? '-9 ÁGUA!' : '-6', colorArgb: 0xFFFFEE58);
          _log('Relâmpago atinge ${target.name} causando $dmg de dano${onWater ? " (condutividade na água +50%!)" : ""}!');
          if (!target.isAlive) _handleMonsterDefeated(target);
        }
      case 'bola_de_fogo':
        final targets = aliveMonsters
            .where((m) => currentMap.visibility[m.pos.y][m.pos.x] == VisibilityState.visible)
            .toList();
        _log('Bola de Fogo explode atingindo ${targets.length} inimigo(s) com 5 de dano!');
        for (final t in targets) {
          t.hp -= 5;
          emitVfx('vfx_fireball', t.pos, text: '-5', colorArgb: 0xFFFF7043);
          if (!t.isAlive) _handleMonsterDefeated(t);
        }
      default:
        emitVfx('vfx_teleport', heroPos);
        _log('Você conjura ${slot.spell.name}: ${slot.spell.effect}');
    }

    if (status == RunStatus.playing && hasActiveCombat) {
      _monstersTurn();
    }
    notifyListeners();
  }

  /// Usa ou equipa um item da mochila.
  void useBackpackItem(int index) {
    if (index < 0 || index >= backpack.length) return;
    final item = backpack[index];

    if (item.kind == 'potion_hp') {
      hp = maxHp;
      _consumeOneFromBackpack(index);
      emitVfx('vfx_heal', heroPos, text: 'PV CHEIO', colorArgb: 0xFF66BB6A);
      _log('Você bebeu Poção de Vida e recuperou todos os PV ($hp/$maxHp)!');
    } else if (item.kind == 'provision') {
      hp = min(maxHp, hp + 3);
      _consumeOneFromBackpack(index);
      emitVfx('vfx_heal', heroPos, text: '+3 PV', colorArgb: 0xFF66BB6A);
      _log('Você comeu 1 Provisão e recuperou +3 PV ($hp/$maxHp).');
    } else if (item.kind == 'potion_mana') {
      for (final s in spells) {
        s.usesRemaining = s.maxUses;
      }
      _consumeOneFromBackpack(index);
      emitVfx('vfx_teleport', heroPos, text: 'MANA!', colorArgb: 0xFF80DEEA);
      _log('Você bebeu Poção de Magia e recarregou todas as magias!');
    } else if (item.kind == 'scroll' && item.scrollSpell != null) {
      _addSpell(item.scrollSpell!, 1);
      _consumeOneFromBackpack(index);
      _log('Pergaminho lido: +1 uso de ${item.scrollSpell!.name}!');
    } else if (item.weapon != null) {
      final old = equippedWeapon;
      equippedWeapon = item.weapon!;
      _consumeOneFromBackpack(index);
      _addToBackpack(BackpackItem(
        name: old.name,
        description: 'Dano ${old.damage}${old.special != null ? " • ${old.special}" : ""}',
        kind: 'weapon',
        weapon: old,
      ));
      _log('Equipou ${equippedWeapon.name} (${equippedWeapon.damage}).');
    } else if (item.armor != null) {
      final a = item.armor!;
      final prev = equippedArmor[a.slot];
      equippedArmor[a.slot] = a;
      _consumeOneFromBackpack(index);
      if (prev != null) {
        _addToBackpack(BackpackItem(
          name: prev.name,
          description: '${prev.currentHp}/${prev.maxHp} PV (${prev.slot})${prev.special != null ? " • ${prev.special}" : ""}',
          kind: 'armor',
          armor: prev,
        ));
      }
      _log('Equipou ${a.name} (${a.currentHp} PV).');
    } else if (item.name.toLowerCase().contains('fúria')) {
      furyBonusDamage += 2;
      _consumeOneFromBackpack(index);
      _log('Poção da Fúria: +2 de dano até o final do combate!');
    } else if (item.name.toLowerCase().contains('sorte')) {
      ignoreNextTrap = true;
      _consumeOneFromBackpack(index);
      _log('Poção da Sorte: a próxima armadilha será ignorada!');
    } else {
      _log('${item.name}: ${item.description}');
    }
    _autoSave();
    notifyListeners();
  }

  /// Ir à Cidade (regra: caminho livre / sem combate ativo).
  void travelToCity() {
    if (hasActiveCombat) {
      _log('Derrote ou fuja dos monstros antes de sair para a cidade!');
      notifyListeners();
      return;
    }
    status = RunStatus.inCity;
    _log('Você retornou à Cidade em segurança.');
    notifyListeners();
  }

  void returnToDungeonFromCity() {
    if (waitingForNextDungeon) {
      continueToNextDungeon();
      return;
    }
    status = RunStatus.playing;
    _consumeTorch('Você retorna à masmorra (1 tocha).');
    _autoSave();
    notifyListeners();
  }

  void cityRest() {
    if (coins < 1) return;
    coins--;
    hp = maxHp;
    for (final s in spells) {
      s.usesRemaining = s.maxUses;
    }
    _log('Cidade: você descansou e recuperou PV e Magias (-1 moeda).');
    notifyListeners();
  }

  void cityBuyTorch() {
    if (coins < 1 || torches >= 10) return;
    coins--;
    torches++;
    _log('Cidade: comprou 1 Tocha ($torches/10).');
    notifyListeners();
  }

  void cityRepairArmor() {
    if (coins < 1 || equippedArmor.isEmpty) return;
    coins--;
    for (final a in equippedArmor.values) {
      a.currentHp = a.maxHp;
    }
    _log('Cidade: armadura reparada (-1 moeda).');
    notifyListeners();
  }

  void citySellItem(int index) {
    if (index < 0 || index >= backpack.length) return;
    final item = backpack[index];
    _consumeOneFromBackpack(index);
    var value = item.sellValue ?? (item.kind == 'magic' ? max(1, dice.d6() - 1) : 1);
    if (race.id == 'povo_gato') value *= 2;
    coins += value;
    _log('Cidade: vendeu ${item.name} por $value moeda(s).');
    _autoSave();
    notifyListeners();
  }

  void _consumeTorch(String reason) {
    torches--;
    _log(reason);
    if (torches <= 0 && !hasLantern) {
      if (heroClass.id == 'minerador' && !hasActiveCombat) {
        _log('Minerador: suas tochas acabaram, mas você conhece a saída e escapa para a cidade!');
        torches = 0;
        status = RunStatus.inCity;
        return;
      }
      _killHero('Devorado pela Escuridão (0 tochas)');
    }
  }

  void _killHero(String reason) {
    hp = 0;
    status = RunStatus.dead;
    causeOfDeath = reason;
    _log('VOCÊ MORREU: $reason.');
    corpses.add(
      CorpseDrop(
        heroName: heroName,
        dungeonId: dungeon.id,
        depth: currentDepth,
        pos: heroPos,
        coins: coins,
        weapon: equippedWeapon,
        items: List<BackpackItem>.from(backpack),
      ),
    );
    cemetery.insert(
      0,
      CemeteryEntry(
        heroName: heroName,
        raceAndClass: '${race.name} ${heroClass.name}',
        dungeonName: dungeonTitle,
        causeOfDeath: reason,
      ),
    );
    _autoSave();
  }

  MonsterEntity? _monsterAt(GridPoint p) {
    for (final m in monsters) {
      if (m.isAlive && m.pos == p) return m;
    }
    return null;
  }

  MonsterEntity? _nearestVisibleMonster() {
    MonsterEntity? best;
    var bestDist = 1 << 30;
    for (final m in aliveMonsters) {
      if (currentMap.visibility[m.pos.y][m.pos.x] != VisibilityState.visible) {
        continue;
      }
      final d = heroPos.manhattanTo(m.pos);
      if (d < bestDist) {
        bestDist = d;
        best = m;
      }
    }
    return best;
  }

  Set<GridPoint> _occupiedByMonsters({GridPoint? except}) {
    final set = <GridPoint>{};
    for (final m in aliveMonsters) {
      if (m.pos != except) set.add(m.pos);
    }
    return set;
  }

  void _log(String msg) {
    combatLog.insert(0, msg);
    if (combatLog.length > 80) {
      combatLog.removeLast();
    }
  }
}
