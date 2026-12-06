import 'dart:math';
import 'dart:ui';
import 'package:flame/components.dart';
import 'package:flame/events.dart';
import 'package:flame/game.dart';
import 'package:flutter/painting.dart' show TextPainter, TextSpan, TextStyle, FontWeight, TextDirection;
import '../engine/game_state.dart';
import '../engine/grid_map.dart';

class _ActiveVfx {
  final String vfxKey;
  final GridPoint pos;
  final String? text;
  final Color color;
  double elapsed = 0;
  static const double duration = 0.45;

  _ActiveVfx({
    required this.vfxKey,
    required this.pos,
    required this.text,
    required this.color,
  });

  bool get isDone => elapsed >= duration;
}

class _EntityAnimState {
  Vector2 renderPos;
  bool facingLeft = false;
  double hitFlash = 0;

  _EntityAnimState({required this.renderPos});
}

/// Renderizador 2D em Flame com 9 biomas 16x16 (18 tiles cada), sombras 2.5D,
/// tochas animadas nas paredes, animações fluidas (idle, step-lerp, flip, hit flash)
/// e VFX animados de 4 frames com texto flutuante.
class NoteQuestFlameGame extends FlameGame with TapCallbacks, PanDetector {
  final NoteQuestGameState state;
  static const double tileSize = 48.0;

  Vector2 _cameraCenter = Vector2.zero();
  Vector2 _panOffset = Vector2.zero();
  double zoom = 1.0;
  double _time = 0.0;
  double _shakeTimer = 0.0;
  double _autoWalkTimer = 0.0;
  static const double _autoWalkStepDelay = 0.10;

  late _EntityAnimState _heroAnim;
  final Map<int, _EntityAnimState> _monsterAnims = {};

  bool _assetsLoaded = false;
  final Map<String, List<Sprite>> _biomeTiles = {};
  final Map<String, Sprite> _entitySprites = {};
  final Map<String, Sprite> _dropSprites = {};
  final Map<String, List<Sprite>> _vfxFrames = {};
  final List<_ActiveVfx> _activeVfx = [];
  List<Sprite> _wallTorchFrames = const [];
  late Sprite _chestSprite;
  late Sprite _chestOpenedSprite;
  late Sprite _corpseBagSprite;
  late Sprite _trapVisibleSprite;

  static final Paint _pixelPaint = Paint()..filterQuality = FilterQuality.none;
  static final Paint _exploredPaint = Paint()
    ..filterQuality = FilterQuality.none
    ..colorFilter = const ColorFilter.mode(Color(0x990B0912), BlendMode.srcATop);
  static final Paint _stealthPaint = Paint()
    ..filterQuality = FilterQuality.none
    ..color = const Color(0x99FFFFFF);
  static final Paint _hitFlashPaint = Paint()
    ..filterQuality = FilterQuality.none
    ..colorFilter = const ColorFilter.mode(Color(0xAAFFFFFF), BlendMode.srcATop);
  static final Paint _shadowPaint = Paint()..color = const Color(0x66000000);
  static final Paint _wallDropShadow = Paint()..color = const Color(0x55000000);

  NoteQuestFlameGame({required this.state});

  @override
  Color backgroundColor() => const Color(0xFF0E0C12);

  @override
  Future<void> onLoad() async {
    _heroAnim = _EntityAnimState(
      renderPos: Vector2(state.heroPos.x * tileSize, state.heroPos.y * tileSize),
    );
    await _loadSpriteAssets();
    _snapCameraToHero();
  }

  Future<void> _loadSpriteAssets() async {
    // 1. Carrega todos os 9 biomas padronizados (18 tiles 16x16 = 288x16 cada)
    for (final biome in [
      'city',
      'prison',
      'halls',
      'sewers',
      'caves',
      'temple',
      'labs',
      'abyss',
      'candy',
    ]) {
      final img = await images.load('tiles/biome_$biome.png');
      final list = <Sprite>[];
      final count = (img.width ~/ 16).clamp(12, 18);
      for (var i = 0; i < count; i++) {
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
      'race_fada',
      'race_gnomo',
      'race_pequenino',
      'race_vagaloide',
      'race_rinoceroide',
      'race_homem_gosma',
      'race_meio_dragao',
      'race_povo_gato',
      'race_aboboroide',
      'race_samambro',
      'race_corvino',
      'race_patovsky',
      'race_pandakhan',
      'race_sharkin',
      'race_centauro',
      'race_fungoide',
      'class_clerigo',
      'class_gladiador',
      'class_ferreiro',
      'class_cavaleiro',
      'mob_rat',
      'mob_gnoll',
      'mob_orc',
      'mob_goblin',
      'mob_ogro',
      'mob_minotauro',
      'mob_gargula',
      'mob_mumia',
      'mob_wyvern',
      'mob_troll',
      'mob_crocodilo',
      'mob_escaravelho',
      'mob_barata',
      'mob_cadeira_viva',
      'mob_globulo_branco',
      'mob_bolo_mal_digerido',
      'mob_marshminion',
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
      'boss_medusa',
      'boss_dragao',
      'boss_cao_infernal',
      'boss_kraken',
      'boss_rainha_laminas',
      'boss_rei_louco',
      'boss_deus_sol',
      'boss_bolorde',
    ];
    for (final key in entityKeys) {
      final img = await images.load('sprites/$key.png');
      _entitySprites[key] = Sprite(img);
    }

    // 3. Carrega os 8 VFX animados + Tocha de parede animada (4 frames 16x16 = 64x16)
    for (final vfxKey in [
      'vfx_slash',
      'vfx_fireball',
      'vfx_ice',
      'vfx_lightning',
      'vfx_heal',
      'vfx_poison',
      'vfx_teleport',
      'vfx_death',
    ]) {
      final img = await images.load('vfx/$vfxKey.png');
      _vfxFrames[vfxKey] = [
        for (var i = 0; i < 4; i++)
          Sprite(img, srcPosition: Vector2(i * 16.0, 0), srcSize: Vector2(16, 16)),
      ];
    }

    final torchImg = await images.load('vfx/deco_wall_torch.png');
    _wallTorchFrames = [
      for (var i = 0; i < 4; i++)
        Sprite(torchImg, srcPosition: Vector2(i * 16.0, 0), srcSize: Vector2(16, 16)),
    ];

    // 4. Baús, Armadilha Visível, Mochila de Cadáver & Sprites de Drops 16x16
    _chestSprite = Sprite(await images.load('ui/item_chest.png'));
    _chestOpenedSprite = Sprite(await images.load('ui/item_chest_opened.png'));
    _corpseBagSprite = Sprite(await images.load('ui/item_bag.png'));
    _trapVisibleSprite = Sprite(await images.load('vfx/trap_blade.png'));

    for (final dropAsset in [
      'ui/item_coin.png',
      'ui/item_key.png',
      'ui/item_potion.png',
      'ui/item_provision.png',
      'ui/item_scroll.png',
      'ui/item_sword.png',
      'ui/item_armor.png',
      'ui/item_lantern.png',
      'ui/item_master_key.png',
      'ui/item_crown.png',
      'ui/item_elixir_fury.png',
      'ui/item_elixir_luck.png',
      'ui/item_gem.png',
      'ui/item_bag.png',
      'ui/equip_rapier.png',
      'ui/equip_dagger.png',
      'ui/equip_shortsword.png',
      'ui/equip_axe.png',
      'ui/equip_spear.png',
      'ui/equip_staff.png',
      'ui/equip_sword.png',
      'ui/equip_mace.png',
      'ui/equip_scimitar.png',
      'ui/equip_claw.png',
      'ui/equip_whip.png',
      'ui/equip_longsword.png',
      'ui/equip_battleaxe.png',
      'ui/equip_greatsword.png',
      'ui/equip_hammer.png',
      'ui/equip_glaive.png',
      'ui/equip_greataxe.png',
      'ui/equip_bracers.png',
      'ui/equip_scythe.png',
      'ui/equip_chestplate.png',
      'ui/equip_ring.png',
      'ui/equip_helmet.png',
      'ui/equip_pauldrons.png',
      'ui/equip_boots.png',
      'ui/equip_shovel.png',
      'ui/equip_pickaxe.png',
      'ui/equip_club.png',
      'ui/equip_cleaver.png',
      'ui/equip_candlestick.png',
      'ui/equip_pan.png',
    ]) {
      _dropSprites[dropAsset] = Sprite(await images.load(dropAsset));
    }
    _assetsLoaded = true;
  }

  void adjustZoom(double delta) {
    zoom = (zoom + delta).clamp(0.65, 1.85);
  }

  void recenterCamera() {
    _panOffset = Vector2.zero();
    _snapCameraToHero();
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
    switch (state.race.id) {
      case 'elfo':
        return 'race_elfo';
      case 'anao':
        return 'race_anao';
      case 'fada':
        return 'race_fada';
      case 'gnomo':
        return 'race_gnomo';
      case 'pequenino':
        return 'race_pequenino';
      case 'vagaloide':
        return 'race_vagaloide';
      case 'rinoceroide':
        return 'race_rinoceroide';
      case 'homem_gosma':
        return 'race_homem_gosma';
      case 'meio_dragao':
        return 'race_meio_dragao';
      case 'povo_gato':
        return 'race_povo_gato';
      case 'aboboroide':
        return 'race_aboboroide';
      case 'samambro':
        return 'race_samambro';
      case 'corvino':
        return 'race_corvino';
      case 'patovsky':
        return 'race_patovsky';
      case 'pandakhan':
        return 'race_pandakhan';
      case 'sharkin':
        return 'race_sharkin';
      case 'centauro':
        return 'race_centauro';
      case 'fungoide':
        return 'race_fungoide';
      case 'goblin':
        return 'mob_goblin';
      case 'orc':
        return 'mob_orc';
      case 'ogro':
        return 'mob_ogro';
    }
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
      if (n.contains('medusa')) return 'boss_medusa';
      if (n.contains('lâminas')) return 'boss_rainha_laminas';
      if (n.contains('rei louco')) return 'boss_rei_louco';
      if (n.contains('deus sol')) return 'boss_deus_sol';
      if (n.contains('bolorde')) return 'boss_bolorde';
      if (n.contains('dragão')) return 'boss_dragao';
      if (n.contains('cães infernais') || n.contains('cão infernal')) return 'boss_cao_infernal';
      if (n.contains('kraken')) return 'boss_kraken';
      if (n.contains('minotauro')) return 'mob_minotauro';
      if (n.contains('ogro')) return 'mob_ogro';
      if (n.contains('gárgula')) return 'mob_gargula';
      if (n.contains('aranha')) return 'mob_spider';
      if (n.contains('fantasma') || n.contains('etéreo')) return 'mob_ghost';
      if (n.contains('necromante')) return 'mob_necromancer';
      if (n.contains('fogo') || n.contains('sol')) return 'mob_elemental';
      if (n.contains('escorpião')) return 'mob_scorpio';
      if (n.contains('serpente')) return 'mob_snake';
      if (n.contains('miante')) return 'race_povo_gato';
      if (n.contains('anjo')) return 'mob_anjo';
      return 'mob_boss';
    }
    if (n.contains('rato')) return 'mob_rat';
    if (n.contains('goblin')) return 'mob_goblin';
    if (n.contains('orc')) return 'mob_orc';
    if (n.contains('minotauro')) return 'mob_minotauro';
    if (n.contains('ogro')) return 'mob_ogro';
    if (n.contains('múmia') || n.contains('mumificad')) return 'mob_mumia';
    if (n.contains('esqueleto')) return 'mob_skeleton';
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
    if (n.contains('gárgula')) return 'mob_gargula';
    if (n.contains('estátua')) return 'mob_statue';
    if (n.contains('fung')) return 'race_fungoide';
    if (n.contains('anjo')) return 'mob_anjo';
    if (n.contains('olho')) return 'mob_olho_flutuante';
    if (n.contains('crocodilo')) return 'mob_crocodilo';
    if (n.contains('escaravelho')) return 'mob_escaravelho';
    if (n.contains('barata')) return 'mob_barata';
    if (n.contains('wyvern')) return 'mob_wyvern';
    if (n.contains('troll')) return 'mob_troll';
    if (n.contains('cadeira')) return 'mob_cadeira_viva';
    if (n.contains('glóbulo') || n.contains('globulo')) return 'mob_globulo_branco';
    if (n.contains('bolo')) return 'mob_bolo_mal_digerido';
    if (n.contains('marsh')) return 'mob_marshminion';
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
    _time += dt;
    if (_shakeTimer > 0) _shakeTimer = max(0, _shakeTimer - dt);

    // Auto-walk fluido estilo SPD (segue o caminho A* enquanto seguro)
    if (state.autoWalkPath.isNotEmpty || state.pendingAutoInteractTarget != null) {
      _autoWalkTimer += dt;
      if (_autoWalkTimer >= _autoWalkStepDelay) {
        _autoWalkTimer = 0;
        state.tickAutoWalk();
      }
    } else {
      _autoWalkTimer = 0;
    }

    // Animação suave do Herói (step-lerp + flip direcional)
    final heroTarget = Vector2(state.heroPos.x * tileSize, state.heroPos.y * tileSize);
    final heroDx = heroTarget.x - _heroAnim.renderPos.x;
    if (heroDx.abs() > 2) _heroAnim.facingLeft = heroDx < 0;
    if (_heroAnim.renderPos.distanceTo(heroTarget) > tileSize * 4) {
      _heroAnim.renderPos.setFrom(heroTarget);
    } else {
      _heroAnim.renderPos.lerp(heroTarget, (dt * 14).clamp(0.0, 1.0));
    }
    if (_heroAnim.hitFlash > 0) _heroAnim.hitFlash = max(0, _heroAnim.hitFlash - dt);

    // Animação suave dos Monstros
    final aliveIds = <int>{};
    for (final m in state.aliveMonsters) {
      aliveIds.add(m.id);
      final target = Vector2(m.pos.x * tileSize, m.pos.y * tileSize);
      final anim = _monsterAnims.putIfAbsent(
        m.id,
        () => _EntityAnimState(renderPos: target.clone()),
      );
      final dx = target.x - anim.renderPos.x;
      if (dx.abs() > 2) anim.facingLeft = dx < 0;
      anim.renderPos.lerp(target, (dt * 12).clamp(0.0, 1.0));
      if (anim.hitFlash > 0) anim.hitFlash = max(0, anim.hitFlash - dt);
    }
    _monsterAnims.removeWhere((id, _) => !aliveIds.contains(id));

    // Câmera segue a posição interpolada do herói
    final camTarget = Vector2(
      _heroAnim.renderPos.x + tileSize * 0.5,
      _heroAnim.renderPos.y + tileSize * 0.5,
    );
    _cameraCenter.lerp(camTarget, (dt * 8).clamp(0.0, 1.0));

    // Consome fila de eventos de VFX disparados pelo motor
    for (final ev in state.drainVfx()) {
      _activeVfx.add(
        _ActiveVfx(
          vfxKey: ev.vfxKey,
          pos: ev.pos,
          text: ev.floatingText,
          color: Color(ev.colorArgb),
        ),
      );
      if (ev.vfxKey == 'vfx_slash' || ev.vfxKey == 'vfx_fireball' || ev.vfxKey == 'vfx_death') {
        _shakeTimer = 0.14;
        if (ev.pos == state.heroPos) {
          _heroAnim.hitFlash = 0.18;
        } else {
          for (final m in state.aliveMonsters) {
            if (m.pos == ev.pos) {
              _monsterAnims[m.id]?.hitFlash = 0.18;
            }
          }
        }
      }
    }
    for (final fx in _activeVfx) {
      fx.elapsed += dt;
    }
    _activeVfx.removeWhere((fx) => fx.isDone);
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

  int _floorVariationIndex(int x, int y, int tileCount) {
    if (tileCount < 14) return 0;
    final h = ((x * 73856093) ^ (y * 19349663)) & 0x7fffffff;
    final r = h % 10;
    if (r == 0) return 12;
    if (r == 1) return 13;
    return 0;
  }

  void _renderEntitySprite(
    Canvas canvas,
    Sprite sprite,
    Vector2 pos,
    bool facingLeft,
    double bobOffsetY,
    Paint paint,
  ) {
    // Sombra elíptica no chão para dar volume 2.5D
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(pos.x + tileSize * 0.5, pos.y + tileSize * 0.86),
        width: tileSize * 0.62,
        height: tileSize * 0.22,
      ),
      _shadowPaint,
    );

    canvas.save();
    if (facingLeft) {
      canvas.translate(pos.x + tileSize, pos.y + bobOffsetY);
      canvas.scale(-1, 1);
      sprite.render(canvas, position: Vector2.zero(), size: Vector2.all(tileSize), overridePaint: paint);
    } else {
      sprite.render(
        canvas,
        position: Vector2(pos.x, pos.y + bobOffsetY),
        size: Vector2.all(tileSize),
        overridePaint: paint,
      );
    }
    canvas.restore();
  }

  @override
  void render(Canvas canvas) {
    super.render(canvas);
    if (!_assetsLoaded) return;

    final map = state.currentMap;
    final biomeKey = _biomeForDungeon(state.dungeon.id);
    final tiles = _biomeTiles[biomeKey] ?? _biomeTiles.values.first;

    final shakeX = _shakeTimer > 0 ? sin(_time * 80) * 3.0 : 0.0;
    final shakeY = _shakeTimer > 0 ? cos(_time * 70) * 2.5 : 0.0;

    canvas.save();
    canvas.translate(size.x / 2 + shakeX, size.y / 2 + shakeY);
    canvas.scale(zoom, zoom);
    canvas.translate(-_cameraCenter.x + _panOffset.x, -_cameraCenter.y + _panOffset.y);

    final tileVec = Vector2.all(tileSize);

    // 1. Tiles do mapa + variações orgânicas + sombras 2.5D + Fog of War
    for (var y = 0; y < map.height; y++) {
      for (var x = 0; x < map.width; x++) {
        final vis = map.visibility[y][x];
        if (vis == VisibilityState.unseen) continue;
        final tile = map.tiles[y][x];
        if (tile == TileType.empty) continue;

        final pos = Vector2(x * tileSize, y * tileSize);
        final isVis = vis == VisibilityState.visible;
        final paint = isVis ? _pixelPaint : _exploredPaint;

        final tileIndex = switch (tile) {
          TileType.floor || TileType.water || TileType.trapVisible => _floorVariationIndex(x, y, tiles.length),
          TileType.floorSpecial => 10,
          TileType.wall => 1,
          TileType.pillar => 2,
          TileType.bookshelf => tiles.length > 14 ? 14 : 1,
          TileType.fountain => tiles.length > 15 ? 15 : 9,
          TileType.pedestal => tiles.length > 17 ? 17 : 9,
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

        // Poça de água tática com reflexo animado
        if (tile == TileType.water) {
          final ripple = isVis ? (0.45 + 0.08 * sin(_time * 4 + x + y)) : 0.25;
          canvas.drawRect(
            Rect.fromLTWH(pos.x + 2, pos.y + 2, tileSize - 4, tileSize - 4),
            Paint()..color = Color.fromRGBO(42, 138, 224, ripple),
          );
          if (isVis) {
            canvas.drawRect(
              Rect.fromLTWH(pos.x + 8, pos.y + 10 + sin(_time * 3 + x) * 2, 14, 3),
              Paint()..color = const Color(0x55B3E5FC),
            );
          }
        }

        // Armadilha visível no chão (pode desviar, desarmar ou atrair inimigos!)
        if (tile == TileType.trapVisible) {
          _trapVisibleSprite.render(canvas, position: pos, size: tileVec, overridePaint: paint);
        }

        // Sombra 2.5D projetada pela parede norte sobre pisos
        if (y > 0 && map.isWalkable(GridPoint(x, y))) {
          final above = map.tiles[y - 1][x];
          if (above == TileType.wall || above == TileType.bookshelf) {
            canvas.drawRect(
              Rect.fromLTWH(pos.x, pos.y, tileSize, 8),
              _wallDropShadow,
            );
          }
        }

        if (tile == TileType.chest) {
          _chestSprite.render(canvas, position: pos, size: tileVec, overridePaint: paint);
        } else if (tile == TileType.chestOpened) {
          _chestOpenedSprite.render(canvas, position: pos, size: tileVec, overridePaint: paint);
        }
      }
    }

    // 1.2 Tochas animadas nas paredes com flicker quente
    if (_wallTorchFrames.isNotEmpty) {
      final torchFrame = (_time * 7).floor() % _wallTorchFrames.length;
      for (final tp in map.wallTorches) {
        if (!map.inBounds(tp)) continue;
        if (map.visibility[tp.y][tp.x] != VisibilityState.visible) continue;
        final pos = Vector2(tp.x * tileSize, tp.y * tileSize);
        final flicker = 0.65 + 0.08 * sin(_time * 9 + tp.x * 2.1 + tp.y);
        canvas.drawCircle(
          Offset(pos.x + tileSize * 0.5, pos.y + tileSize * 0.45),
          tileSize * flicker,
          Paint()..color = const Color(0x22FF9800),
        );
        _wallTorchFrames[torchFrame].render(
          canvas,
          position: pos,
          size: tileVec,
          overridePaint: _pixelPaint,
        );
      }
    }

    // 1.3 Preview do caminho A* (trilha de pontos + anel no destino estilo SPD)
    if (state.autoWalkPath.isNotEmpty) {
      final pathPaint = Paint()..color = const Color(0xAAFFCA28);
      for (var i = 0; i < state.autoWalkPath.length; i++) {
        final p = state.autoWalkPath[i];
        final cx = (p.x + 0.5) * tileSize;
        final cy = (p.y + 0.5) * tileSize;
        if (i == state.autoWalkPath.length - 1) {
          canvas.drawCircle(
            Offset(cx, cy),
            tileSize * 0.28,
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 2.5
              ..color = const Color(0xDDFFCA28),
          );
        } else {
          canvas.drawCircle(Offset(cx, cy), 4.0, pathPaint);
        }
      }
    }

    // 1.4 Drops físicos no chão (com brilho de raridade + flutuação estilo SPD)
    for (final drop in state.groundDrops) {
      if (!map.inBounds(drop.pos)) continue;
      final vis = map.visibility[drop.pos.y][drop.pos.x];
      if (vis == VisibilityState.unseen) continue;
      final isVis = vis == VisibilityState.visible;
      final px = drop.pos.x * tileSize;
      final py = drop.pos.y * tileSize;
      final bob = isVis ? sin(_time * 5.0 + drop.id * 1.3) * 2.2 : 0.0;

      // Halo de raridade sob o item
      if (isVis) {
        final glowColor = switch (drop.rarity) {
          'gold' => const Color(0x44FFD54F),
          'magic' => const Color(0x44CE93D8),
          'potion' => const Color(0x44EF5350),
          _ => const Color(0x33B0BEC5),
        };
        canvas.drawCircle(
          Offset(px + tileSize * 0.5, py + tileSize * 0.55),
          tileSize * 0.36,
          Paint()..color = glowColor,
        );
      }

      // Sombra pequena no piso
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(px + tileSize * 0.5, py + tileSize * 0.80),
          width: tileSize * 0.42,
          height: tileSize * 0.14,
        ),
        _shadowPaint,
      );

      final sprite = _dropSprites[drop.iconAsset] ?? _corpseBagSprite;
      sprite.render(
        canvas,
        position: Vector2(px + tileSize * 0.12, py + tileSize * 0.10 + bob),
        size: Vector2.all(tileSize * 0.76),
        overridePaint: isVis ? _pixelPaint : _exploredPaint,
      );
    }

    // 1.5 Cadáveres/mochilas de personagens anteriores neste andar
    for (final c in state.corpsesOnCurrentFloor) {
      if (!map.inBounds(c.pos)) continue;
      if (map.visibility[c.pos.y][c.pos.x] == VisibilityState.unseen) continue;
      final paint = map.visibility[c.pos.y][c.pos.x] == VisibilityState.visible
          ? _pixelPaint
          : _exploredPaint;
      _corpseBagSprite.render(
        canvas,
        position: Vector2(c.pos.x * tileSize, c.pos.y * tileSize),
        size: tileVec,
        overridePaint: paint,
      );
    }

    // 2. Monstros visíveis (com idle bobbing, step-lerp, flip e hit flash)
    for (final m in state.aliveMonsters) {
      if (map.visibility[m.pos.y][m.pos.x] != VisibilityState.visible) continue;
      final anim = _monsterAnims[m.id];
      final pos = anim?.renderPos ?? Vector2(m.pos.x * tileSize, m.pos.y * tileSize);
      final bob = sin(_time * 4.5 + m.id * 1.7) * 1.6;
      final sprite = _entitySprites[_monsterSpriteKey(m)] ?? _entitySprites['mob_gnoll']!;
      final paint = (anim != null && anim.hitFlash > 0) ? _hitFlashPaint : _pixelPaint;

      _renderEntitySprite(canvas, sprite, pos, anim?.facingLeft ?? false, bob, paint);

      final ratio = (m.hp / m.maxHp).clamp(0.0, 1.0);
      canvas.drawRect(
        Rect.fromLTWH(pos.x + 6, pos.y + 1, tileSize - 12, 4),
        Paint()..color = const Color(0xCC120E18),
      );
      canvas.drawRect(
        Rect.fromLTWH(pos.x + 6, pos.y + 1, (tileSize - 12) * ratio, 4),
        Paint()..color = m.isBoss ? const Color(0xFFEA80FC) : const Color(0xFF66BB6A),
      );

      // Indicador "Zzz" flutuante para inimigos dormindo (vulneráveis a Ataque Surpresa!)
      if (m.asleep) {
        final ztp = TextPainter(
          text: const TextSpan(
            text: 'Zzz',
            style: TextStyle(
              color: Color(0xFF81D4FA),
              fontSize: 10,
              fontWeight: FontWeight.bold,
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        ztp.paint(
          canvas,
          Offset(pos.x + tileSize - ztp.width - 2, pos.y - 10 + sin(_time * 3 + m.id) * 2),
        );
      }
    }

    // 3. Herói com halo de tocha pulsante + respiração idle + step-lerp + flip
    final heroPosPx = _heroAnim.renderPos;
    if (state.torches > 0 || state.hasLantern) {
      final pulse = 0.82 + 0.08 * sin(_time * 7.5);
      canvas.drawCircle(
        Offset(heroPosPx.x + tileSize / 2, heroPosPx.y + tileSize / 2),
        tileSize * pulse,
        Paint()..color = const Color(0x28FFA726),
      );
    }
    final heroSprite = _entitySprites[_heroSpriteKey()] ?? _entitySprites['hero_warrior']!;
    final heroBob = sin(_time * 4.2) * 1.5;
    final heroPaint = _heroAnim.hitFlash > 0
        ? _hitFlashPaint
        : (state.stealthActive ? _stealthPaint : _pixelPaint);

    _renderEntitySprite(canvas, heroSprite, heroPosPx, _heroAnim.facingLeft, heroBob, heroPaint);

    // 4. VFX animados (4 frames) + Números flutuantes de dano/cura
    for (final fx in _activeVfx) {
      final frames = _vfxFrames[fx.vfxKey];
      final progress = (fx.elapsed / _ActiveVfx.duration).clamp(0.0, 0.999);
      final fxPos = Vector2(fx.pos.x * tileSize, fx.pos.y * tileSize);
      if (frames != null && frames.isNotEmpty) {
        final idx = (progress * frames.length).floor().clamp(0, frames.length - 1);
        frames[idx].render(canvas, position: fxPos, size: tileVec, overridePaint: _pixelPaint);
      }
      if (fx.text != null) {
        final tp = TextPainter(
          text: TextSpan(
            text: fx.text,
            style: TextStyle(
              color: fx.color,
              fontSize: 13,
              fontWeight: FontWeight.bold,
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        tp.paint(
          canvas,
          Offset(
            fxPos.x + (tileSize - tp.width) / 2,
            fxPos.y - 6 - (progress * 20),
          ),
        );
      }
    }

    canvas.restore();
  }
}
