import 'dart:ui';
import 'package:flame/components.dart';
import 'package:flame/events.dart';
import 'package:flame/game.dart';
import '../engine/game_state.dart';
import '../engine/grid_map.dart';

/// Renderizador 2D em Flame com 8 biomas 16x16 reais (FilterQuality.none),
/// névoa de guerra e 53 sprites padronizados no estilo Shattered Pixel Dungeon.
class NoteQuestFlameGame extends FlameGame with TapCallbacks, PanDetector {
  final NoteQuestGameState state;
  static const double tileSize = 48.0;

  Vector2 _cameraCenter = Vector2.zero();
  Vector2 _panOffset = Vector2.zero();
  double zoom = 1.0;

  bool _assetsLoaded = false;
  final Map<String, List<Sprite>> _biomeTiles = {};
  final Map<String, Sprite> _entitySprites = {};
  late Sprite _chestSprite;
  late Sprite _chestOpenedSprite;

  static final Paint _pixelPaint = Paint()..filterQuality = FilterQuality.none;
  static final Paint _exploredPaint = Paint()
    ..filterQuality = FilterQuality.none
    ..colorFilter = const ColorFilter.mode(Color(0x990B0912), BlendMode.srcATop);
  static final Paint _stealthPaint = Paint()
    ..filterQuality = FilterQuality.none
    ..color = const Color(0x99FFFFFF);

  NoteQuestFlameGame({required this.state});

  @override
  Color backgroundColor() => const Color(0xFF0E0C12);

  @override
  Future<void> onLoad() async {
    await _loadSpriteAssets();
    _snapCameraToHero();
  }

  Future<void> _loadSpriteAssets() async {
    // 1. Carrega todos os 8 biomas padronizados (12 tiles 16x16 cada)
    for (final biome in [
      'city',
      'prison',
      'halls',
      'sewers',
      'caves',
      'temple',
      'labs',
      'abyss',
    ]) {
      final img = await images.load('tiles/biome_$biome.png');
      final list = <Sprite>[];
      for (var i = 0; i < 12; i++) {
        list.add(
          Sprite(
            img,
            srcPosition: Vector2(i * 16.0, 0),
            srcSize: Vector2(16, 16),
          ),
        );
      }
      _biomeTiles[biome] = list;
    }

    // 2. Carrega todos os sprites 16x16 de raças, classes, monstros e chefes
    const entityKeys = [
      'hero_warrior',
      'hero_mage',
      'hero_rogue',
      'race_elfo',
      'race_anao',
      'race_homem_gosma',
      'race_meio_dragao',
      'race_povo_gato',
      'class_clerigo',
      'class_gladiador',
      'class_ferreiro',
      'class_cavaleiro',
      'mob_rat',
      'mob_gnoll',
      'mob_goblin',
      'mob_brute',
      'mob_skeleton',
      'mob_bat',
      'mob_spider',
      'mob_golem',
      'mob_slime',
      'mob_ghoul',
      'mob_ghost',
      'mob_imp',
      'mob_snake',
      'mob_scorpio',
      'mob_statue',
      'mob_necromancer',
      'mob_boss',
      'mob_fungus',
      'mob_elemental',
      'mob_cultista',
      'mob_olho_flutuante',
      'mob_sentinela',
      'mob_bandido',
      'mob_barbaro',
      'mob_anjo',
      'mob_verme',
      'boss_deus_rato',
      'boss_pudim_morte',
      'boss_barqueiro',
      'boss_vampiro',
      'boss_vespa_gigante',
      'boss_tentaculo',
      'boss_aberracao',
      'boss_demonio',
      'boss_lich',
      'boss_alquimista',
      'boss_morte',
    ];
    for (final key in entityKeys) {
      final img = await images.load('sprites/$key.png');
      _entitySprites[key] = Sprite(img);
    }

    // 3. Baús 16x16
    _chestSprite = Sprite(await images.load('ui/item_chest.png'));
    _chestOpenedSprite = Sprite(await images.load('ui/item_chest_opened.png'));
    _assetsLoaded = true;
  }

  String _biomeForDungeon(String dungeonId) {
    return switch (dungeonId) {
      'palacio' || 'santuario' => 'city',
      'cripta' || 'tumba' => 'prison',
      'templo' || 'necropole' => 'halls',
      'calabouco' || 'esgotos' => 'sewers',
      'piramide' || 'zigurate' => 'temple',
      'laboratorio' => 'labs',
      'entranhas' || 'mega_masmorra' => 'abyss',
      _ => 'caves',
    };
  }

  String _heroSpriteKey() {
    // Prioriza sprite de raça distinta quando disponível
    switch (state.race.id) {
      case 'elfo':
        return 'race_elfo';
      case 'anao':
        return 'race_anao';
      case 'homem_gosma':
        return 'race_homem_gosma';
      case 'meio_dragao':
        return 'race_meio_dragao';
      case 'povo_gato':
        return 'race_povo_gato';
    }
    // Caso contrário usa sprite pela classe básica
    return switch (state.heroClass.id) {
      'estudante' || 'nobre' => 'hero_mage',
      'chaveiro' || 'mendigo' => 'hero_rogue',
      'ferreiro' => 'class_ferreiro',
      'gladiador' => 'class_gladiador',
      _ => 'hero_warrior',
    };
  }

  String _monsterSpriteKey(MonsterEntity m) {
    final n = m.name.toLowerCase();
    if (m.isBoss) {
      if (n.contains('deus rato')) return 'boss_deus_rato';
      if (n.contains('pudim')) return 'boss_pudim_morte';
      if (n.contains('barqueiro')) return 'boss_barqueiro';
      if (n.contains('vampiro') || n.contains('vampírica')) return 'boss_vampiro';
      if (n.contains('vespa')) return 'boss_vespa_gigante';
      if (n.contains('tentáculo')) return 'boss_tentaculo';
      if (n.contains('aberração') || n.contains('abominação')) return 'boss_aberracao';
      if (n.contains('demônio') || n.contains('bolrag')) return 'boss_demonio';
      if (n.contains('lich')) return 'boss_lich';
      if (n.contains('alquimista')) return 'boss_alquimista';
      if (n.contains('morte') || n.contains('ceifador')) return 'boss_morte';
      if (n.contains('aranha')) return 'mob_spider';
      if (n.contains('fantasma') || n.contains('etéreo')) return 'mob_ghost';
      if (n.contains('necromante')) return 'mob_necromancer';
      if (n.contains('dragão')) return 'race_meio_dragao';
      if (n.contains('fogo') || n.contains('sol')) return 'mob_elemental';
      if (n.contains('escorpião')) return 'mob_scorpio';
      if (n.contains('serpente')) return 'mob_snake';
      if (n.contains('miante')) return 'race_povo_gato';
      if (n.contains('anjo')) return 'mob_anjo';
      return 'mob_boss';
    }
    if (n.contains('rato')) return 'mob_rat';
    if (n.contains('goblin')) return 'mob_goblin';
    if (n.contains('orc')) return 'mob_gnoll';
    if (n.contains('minotauro') || n.contains('ogro')) return 'mob_brute';
    if (n.contains('esqueleto') || n.contains('múmia')) return 'mob_skeleton';
    if (n.contains('morcego')) return 'mob_bat';
    if (n.contains('aranha')) return 'mob_spider';
    if (n.contains('golem')) return 'mob_golem';
    if (n.contains('limo') || n.contains('bolha')) return 'mob_slime';
    if (n.contains('vampiro') || n.contains('carniçal') || n.contains('zumbi')) {
      return 'mob_ghoul';
    }
    if (n.contains('fantasma') || n.contains('alma')) return 'mob_ghost';
    if (n.contains('imp')) return 'mob_imp';
    if (n.contains('cultista')) return 'mob_cultista';
    if (n.contains('serpente')) return 'mob_snake';
    if (n.contains('escorpião')) return 'mob_scorpio';
    if (n.contains('sentinela')) return 'mob_sentinela';
    if (n.contains('gárgula') || n.contains('estátua')) return 'mob_statue';
    if (n.contains('fung')) return 'mob_fungus';
    if (n.contains('anjo')) return 'mob_anjo';
    if (n.contains('olho')) return 'mob_olho_flutuante';
    if (n.contains('verme') || n.contains('lombriga') || n.contains('suga')) {
      return 'mob_verme';
    }
    if (n.contains('bandido')) return 'mob_bandido';
    if (n.contains('fogo')) return 'mob_elemental';
    return 'mob_gnoll';
  }

  void _snapCameraToHero() {
    _cameraCenter = Vector2(
      (state.heroPos.x + 0.5) * tileSize,
      (state.heroPos.y + 0.5) * tileSize,
    );
  }

  @override
  void update(double dt) {
    super.update(dt);
    final target = Vector2(
      (state.heroPos.x + 0.5) * tileSize,
      (state.heroPos.y + 0.5) * tileSize,
    );
    _cameraCenter.lerp(target, (dt * 8).clamp(0.0, 1.0));
  }

  @override
  void onPanUpdate(DragUpdateInfo info) {
    _panOffset += info.delta.global / zoom;
  }

  @override
  void onTapUp(TapUpEvent event) {
    final worldPos = _screenToWorld(event.canvasPosition);
    final gx = (worldPos.x / tileSize).floor();
    final gy = (worldPos.y / tileSize).floor();
    _panOffset = Vector2.zero();
    state.handleTileTap(GridPoint(gx, gy));
  }

  Vector2 _screenToWorld(Vector2 screen) {
    final half = size / 2;
    return ((screen - half) / zoom) + _cameraCenter - _panOffset;
  }

  @override
  void render(Canvas canvas) {
    super.render(canvas);
    if (!_assetsLoaded) return;

    final map = state.currentMap;
    final biomeKey = _biomeForDungeon(state.dungeon.id);
    final tiles = _biomeTiles[biomeKey] ?? _biomeTiles.values.first;

    canvas.save();
    canvas.translate(size.x / 2, size.y / 2);
    canvas.scale(zoom, zoom);
    canvas.translate(-_cameraCenter.x + _panOffset.x, -_cameraCenter.y + _panOffset.y);

    final tileVec = Vector2.all(tileSize);

    // 1. Tiles do mapa + Fog of War
    for (var y = 0; y < map.height; y++) {
      for (var x = 0; x < map.width; x++) {
        final vis = map.visibility[y][x];
        if (vis == VisibilityState.unseen) continue;
        final tile = map.tiles[y][x];
        if (tile == TileType.empty) continue;

        final pos = Vector2(x * tileSize, y * tileSize);
        final paint = vis == VisibilityState.visible ? _pixelPaint : _exploredPaint;

        final tileIndex = switch (tile) {
          TileType.floor => 0,
          TileType.wall => 1,
          TileType.pillar => 2,
          TileType.doorUnchecked => 3,
          TileType.doorLocked => 4,
          TileType.doorOpen => 5,
          TileType.doorBroken => 6,
          TileType.stairsDown => 7,
          TileType.stairsUp => 8,
          TileType.bossAltar => 9,
          TileType.trapTriggered => 11,
          TileType.chest || TileType.chestOpened => 0,
          TileType.empty => 0,
        };

        tiles[tileIndex].render(canvas, position: pos, size: tileVec, overridePaint: paint);

        if (tile == TileType.chest) {
          _chestSprite.render(canvas, position: pos, size: tileVec, overridePaint: paint);
        } else if (tile == TileType.chestOpened) {
          _chestOpenedSprite.render(canvas, position: pos, size: tileVec, overridePaint: paint);
        }
      }
    }

    // 2. Monstros visíveis
    for (final m in state.aliveMonsters) {
      if (map.visibility[m.pos.y][m.pos.x] != VisibilityState.visible) continue;
      final pos = Vector2(m.pos.x * tileSize, m.pos.y * tileSize);
      final sprite = _entitySprites[_monsterSpriteKey(m)] ?? _entitySprites['mob_gnoll']!;
      sprite.render(canvas, position: pos, size: tileVec, overridePaint: _pixelPaint);

      final ratio = (m.hp / m.maxHp).clamp(0.0, 1.0);
      canvas.drawRect(
        Rect.fromLTWH(pos.x + 6, pos.y + 1, tileSize - 12, 4),
        Paint()..color = const Color(0xCC120E18),
      );
      canvas.drawRect(
        Rect.fromLTWH(pos.x + 6, pos.y + 1, (tileSize - 12) * ratio, 4),
        Paint()..color = m.isBoss ? const Color(0xFFEA80FC) : const Color(0xFF66BB6A),
      );
    }

    // 3. Herói + halo de luz da tocha
    final heroPosPx = Vector2(state.heroPos.x * tileSize, state.heroPos.y * tileSize);
    if (state.torches > 0 || state.hasLantern) {
      canvas.drawCircle(
        Offset(heroPosPx.x + tileSize / 2, heroPosPx.y + tileSize / 2),
        tileSize * 0.75,
        Paint()..color = const Color(0x28FFA726),
      );
    }
    final heroSprite = _entitySprites[_heroSpriteKey()] ?? _entitySprites['hero_warrior']!;
    heroSprite.render(
      canvas,
      position: heroPosPx,
      size: tileVec,
      overridePaint: state.stealthActive ? _stealthPaint : _pixelPaint,
    );

    canvas.restore();
  }
}
