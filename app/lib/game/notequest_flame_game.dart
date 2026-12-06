import 'dart:async';
import 'dart:math';
import 'dart:ui';
import 'package:flame/components.dart';
import 'package:flame/events.dart';
import 'package:flame/flame.dart';
import 'package:flame/game.dart';
import 'package:flutter/painting.dart' show TextPainter, TextSpan, TextStyle, FontWeight, TextDirection;
import '../engine/game_state.dart';
import '../engine/grid_map.dart';

class _ActiveVfx {
  final String vfxKey;
  final GridPoint pos;
  final TextPainter? textPainter;
  double elapsed = 0;
  static const double duration = 0.45;

  _ActiveVfx({
    required this.vfxKey,
    required this.pos,
    required String? text,
    required Color color,
  }) : textPainter = text != null
            ? (TextPainter(
                text: TextSpan(
                  text: text,
                  style: TextStyle(
                    color: color,
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                textDirection: TextDirection.ltr,
              )..layout())
            : null;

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
  final Set<String> _loadingKeys = {};
  final List<_ActiveVfx> _activeVfx = [];
  List<Sprite> _wallTorchFrames = const [];
  Sprite? _chestSprite;
  Sprite? _chestOpenedSprite;
  Sprite? _corpseBagSprite;
  Sprite? _trapVisibleSprite;

  // Vetores e Paints pré-alocados (ZERO alocações por frame em render())
  static final Vector2 _tileVec = Vector2.all(tileSize);
  static final Vector2 _tileOverlapVec = Vector2.all(tileSize + 0.6);
  static final Vector2 _dropSizeVec = Vector2.all(tileSize * 0.76);
  final Vector2 _tmpPos = Vector2.zero();
  final Vector2 _tmpEntityPos = Vector2.zero();

  static final Paint _pixelPaint = Paint()..filterQuality = FilterQuality.none;
  static final Paint _exploredOverlayPaint = Paint()..color = const Color(0x990B0912);
  static final Paint _stealthPaint = Paint()
    ..filterQuality = FilterQuality.none
    ..color = const Color(0x99FFFFFF);
  static final Paint _hitFlashPaint = Paint()
    ..filterQuality = FilterQuality.none
    ..colorFilter = const ColorFilter.mode(Color(0xAAFFFFFF), BlendMode.srcATop);
  static final Paint _shadowPaint = Paint()..color = const Color(0x66000000);
  static final Paint _wallDropShadow = Paint()..color = const Color(0x55000000);
  static final Paint _waterVisPaint = Paint()..color = const Color(0x782A8AE0);
  static final Paint _waterExpPaint = Paint()..color = const Color(0x402A8AE0);
  static final Paint _waterHighlightPaint = Paint()..color = const Color(0x55B3E5FC);
  static final Paint _torchGlowPaint = Paint()..color = const Color(0x22FF9800);
  static final Paint _heroHaloPaint = Paint()..color = const Color(0x28FFA726);
  static final Paint _pathDotPaint = Paint()..color = const Color(0xAAFFCA28);
  static final Paint _pathRingPaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 2.5
    ..color = const Color(0xDDFFCA28);
  static final Paint _dropGlowGold = Paint()..color = const Color(0x44FFD54F);
  static final Paint _dropGlowMagic = Paint()..color = const Color(0x44CE93D8);
  static final Paint _dropGlowPotion = Paint()..color = const Color(0x44EF5350);
  static final Paint _dropGlowDefault = Paint()..color = const Color(0x33B0BEC5);
  static final Paint _hpBgPaint = Paint()..color = const Color(0xCC120E18);
  static final Paint _hpMobPaint = Paint()..color = const Color(0xFF66BB6A);
  static final Paint _hpBossPaint = Paint()..color = const Color(0xFFEA80FC);

  static final TextPainter _zzzPainter = TextPainter(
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

  Future<void> _loadBiome(String biome) async {
    if (_biomeTiles.containsKey(biome)) return;
    final tag = 'biome:$biome';
    if (!_loadingKeys.add(tag)) return;
    try {
      final img = await Flame.images.load('tiles/biome_$biome.png');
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
    } catch (_) {
      // Falha isolada não bloqueia a renderização
    } finally {
      _loadingKeys.remove(tag);
    }
  }

  Future<void> _loadEntitySprite(String key) async {
    if (_entitySprites.containsKey(key)) return;
    final tag = 'entity:$key';
    if (!_loadingKeys.add(tag)) return;
    try {
      final img = await Flame.images.load('sprites/$key.png');
      _entitySprites[key] = Sprite(img);
    } catch (_) {
      // Fallback automático em render()
    } finally {
      _loadingKeys.remove(tag);
    }
  }

  Future<void> _loadVfx(String vfxKey) async {
    if (_vfxFrames.containsKey(vfxKey)) return;
    final tag = 'vfx:$vfxKey';
    if (!_loadingKeys.add(tag)) return;
    try {
      final img = await Flame.images.load('vfx/$vfxKey.png');
      _vfxFrames[vfxKey] = [
        for (var i = 0; i < 4; i++)
          Sprite(img, srcPosition: Vector2(i * 16.0, 0), srcSize: Vector2(16, 16)),
      ];
    } catch (_) {
      // Ignora falha isolada de VFX
    } finally {
      _loadingKeys.remove(tag);
    }
  }

  Future<void> _loadDropSprite(String dropAsset) async {
    if (_dropSprites.containsKey(dropAsset)) return;
    final tag = 'drop:$dropAsset';
    if (!_loadingKeys.add(tag)) return;
    try {
      final img = await Flame.images.load(dropAsset);
      _dropSprites[dropAsset] = Sprite(img);
    } catch (_) {
      // Fallback para _corpseBagSprite
    } finally {
      _loadingKeys.remove(tag);
    }
  }

  Sprite? _ensureEntitySprite(String key, String fallbackKey) {
    final existing = _entitySprites[key];
    if (existing != null) return existing;
    unawaited(_loadEntitySprite(key));
    return _entitySprites[fallbackKey];
  }

  Sprite? _ensureDropSprite(String dropAsset) {
    final existing = _dropSprites[dropAsset];
    if (existing != null) return existing;
    unawaited(_loadDropSprite(dropAsset));
    return _corpseBagSprite;
  }

  List<Sprite>? _ensureVfxFrames(String vfxKey) {
    final existing = _vfxFrames[vfxKey];
    if (existing != null) return existing;
    unawaited(_loadVfx(vfxKey));
    return null;
  }

  Future<void> _loadSpriteAssets() async {
    // FASE 1 (INSTANTÂNEA - paralelo): carrega apenas o mínimo para o 1º frame (<200ms)
    final initialBiome = _biomeForDungeon(state.dungeon.id);
    final heroKey = _heroSpriteKey();

    await Future.wait([
      _loadBiome(initialBiome),
      _loadEntitySprite(heroKey),
      _loadEntitySprite('hero_warrior'),
      _loadEntitySprite('mob_gnoll'),
      _loadVfx('vfx_slash'),
      _loadVfx('vfx_heal'),
      _loadVfx('vfx_death'),
      Flame.images.load('vfx/deco_wall_torch.png').then<void>((torchImg) {
        _wallTorchFrames = [
          for (var i = 0; i < 4; i++)
            Sprite(torchImg, srcPosition: Vector2(i * 16.0, 0), srcSize: Vector2(16, 16)),
        ];
      }).catchError((_) {}),
      Flame.images.load('ui/item_chest.png').then<void>((img) {
        _chestSprite = Sprite(img);
      }).catchError((_) {}),
      Flame.images.load('ui/item_chest_opened.png').then<void>((img) {
        _chestOpenedSprite = Sprite(img);
      }).catchError((_) {}),
      Flame.images.load('ui/item_bag.png').then<void>((img) {
        _corpseBagSprite = Sprite(img);
      }).catchError((_) {}),
      Flame.images.load('vfx/trap_blade.png').then<void>((img) {
        _trapVisibleSprite = Sprite(img);
      }).catchError((_) {}),
    ]);

    _assetsLoaded = true;

    // FASE 2 (BACKGROUND): pré-carrega os demais VFX e itens comuns sem travar a UI
    unawaited(_preloadSecondaryAssets());
  }

  Future<void> _preloadSecondaryAssets() async {
    await Future.wait([
      _loadVfx('vfx_fireball'),
      _loadVfx('vfx_ice'),
      _loadVfx('vfx_lightning'),
      _loadVfx('vfx_poison'),
      _loadVfx('vfx_teleport'),
      _loadDropSprite('ui/item_coin.png'),
      _loadDropSprite('ui/item_key.png'),
      _loadDropSprite('ui/item_potion.png'),
      _loadDropSprite('ui/item_provision.png'),
      _loadDropSprite('ui/item_scroll.png'),
      _loadDropSprite('ui/item_sword.png'),
      _loadDropSprite('ui/item_armor.png'),
    ]);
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

    if (facingLeft) {
      canvas.save();
      canvas.translate(pos.x + tileSize, pos.y + bobOffsetY);
      canvas.scale(-1, 1);
      sprite.render(canvas, position: Vector2.zero(), size: _tileVec, overridePaint: paint);
      canvas.restore();
    } else {
      _tmpEntityPos.setValues(pos.x, pos.y + bobOffsetY);
      sprite.render(
        canvas,
        position: _tmpEntityPos,
        size: _tileVec,
        overridePaint: paint,
      );
    }
  }

  @override
  void render(Canvas canvas) {
    super.render(canvas);
    if (!_assetsLoaded) return;

    final map = state.currentMap;
    final biomeKey = _biomeForDungeon(state.dungeon.id);
    if (!_biomeTiles.containsKey(biomeKey)) {
      unawaited(_loadBiome(biomeKey));
    }
    if (_biomeTiles.isEmpty) return;
    final tiles = _biomeTiles[biomeKey] ?? _biomeTiles.values.first;

    final shakeX = _shakeTimer > 0 ? sin(_time * 80) * 3.0 : 0.0;
    final shakeY = _shakeTimer > 0 ? cos(_time * 70) * 2.5 : 0.0;

    // Arredondar coordenadas da câmera evita frestas/flickering subpixel entre tiles
    final camX = (_cameraCenter.x - _panOffset.x).roundToDouble();
    final camY = (_cameraCenter.y - _panOffset.y).roundToDouble();
    final halfW = size.x * 0.5;
    final halfH = size.y * 0.5;

    // Frustum culling: renderiza APENAS tiles dentro do viewport (+2 tiles de margem)
    final viewHalfWorldW = (halfW / zoom) + tileSize * 2;
    final viewHalfWorldH = (halfH / zoom) + tileSize * 2;
    final minX = ((camX - viewHalfWorldW) / tileSize).floor().clamp(0, map.width - 1);
    final maxX = ((camX + viewHalfWorldW) / tileSize).ceil().clamp(0, map.width - 1);
    final minY = ((camY - viewHalfWorldH) / tileSize).floor().clamp(0, map.height - 1);
    final maxY = ((camY + viewHalfWorldH) / tileSize).ceil().clamp(0, map.height - 1);

    canvas.save();
    canvas.translate((halfW + shakeX).roundToDouble(), (halfH + shakeY).roundToDouble());
    canvas.scale(zoom, zoom);
    canvas.translate(-camX, -camY);

    // 1. Tiles do mapa (apenas no frustum visível!) + sombras 2.5D + Fog of War rápido
    for (var y = minY; y <= maxY; y++) {
      final visRow = map.visibility[y];
      final tileRow = map.tiles[y];
      final py = y * tileSize;
      for (var x = minX; x <= maxX; x++) {
        final vis = visRow[x];
        if (vis == VisibilityState.unseen) continue;
        final tile = tileRow[x];
        if (tile == TileType.empty) continue;

        final px = x * tileSize;
        _tmpPos.setValues(px, py);
        final isVis = vis == VisibilityState.visible;

        final rawIdx = switch (tile) {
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
        final tileIndex = rawIdx.clamp(0, tiles.length - 1);

        // Desenho com leve overlap (+0.6px) elimina 100% das frestas entre tiles
        tiles[tileIndex].render(
          canvas,
          position: _tmpPos,
          size: _tileOverlapVec,
          overridePaint: _pixelPaint,
        );

        // Poça de água tática com reflexo animado (sem alocar Paint por frame)
        if (tile == TileType.water) {
          canvas.drawRect(
            Rect.fromLTWH(px + 2, py + 2, tileSize - 4, tileSize - 4),
            isVis ? _waterVisPaint : _waterExpPaint,
          );
          if (isVis) {
            canvas.drawRect(
              Rect.fromLTWH(px + 8, py + 10 + sin(_time * 3 + x) * 2, 14, 3),
              _waterHighlightPaint,
            );
          }
        }

        // Armadilha visível no chão
        if (tile == TileType.trapVisible && _trapVisibleSprite != null) {
          _trapVisibleSprite!.render(canvas, position: _tmpPos, size: _tileVec, overridePaint: _pixelPaint);
        }

        // Sombra 2.5D projetada pela parede norte sobre pisos
        if (y > 0 && tile != TileType.wall && tile != TileType.pillar && tile != TileType.bookshelf) {
          final above = map.tiles[y - 1][x];
          if (above == TileType.wall || above == TileType.bookshelf) {
            canvas.drawRect(
              Rect.fromLTWH(px, py, tileSize, 8),
              _wallDropShadow,
            );
          }
        }

        if (tile == TileType.chest && _chestSprite != null) {
          _chestSprite!.render(canvas, position: _tmpPos, size: _tileVec, overridePaint: _pixelPaint);
        } else if (tile == TileType.chestOpened && _chestOpenedSprite != null) {
          _chestOpenedSprite!.render(canvas, position: _tmpPos, size: _tileVec, overridePaint: _pixelPaint);
        }

        // Fog of War leve (1 retângulo translúcido em vez de ColorFilter shader por sprite!)
        if (!isVis) {
          canvas.drawRect(
            Rect.fromLTWH(px, py, tileSize + 0.6, tileSize + 0.6),
            _exploredOverlayPaint,
          );
        }
      }
    }

    // 1.2 Tochas animadas nas paredes com flicker quente (com culling)
    if (_wallTorchFrames.isNotEmpty) {
      final torchFrame = (_time * 7).floor() % _wallTorchFrames.length;
      for (final tp in map.wallTorches) {
        if (tp.x < minX || tp.x > maxX || tp.y < minY || tp.y > maxY) continue;
        if (!map.inBounds(tp)) continue;
        if (map.visibility[tp.y][tp.x] != VisibilityState.visible) continue;
        final px = tp.x * tileSize;
        final py = tp.y * tileSize;
        final flicker = 0.65 + 0.08 * sin(_time * 9 + tp.x * 2.1 + tp.y);
        canvas.drawCircle(
          Offset(px + tileSize * 0.5, py + tileSize * 0.45),
          tileSize * flicker,
          _torchGlowPaint,
        );
        _tmpPos.setValues(px, py);
        _wallTorchFrames[torchFrame].render(
          canvas,
          position: _tmpPos,
          size: _tileVec,
          overridePaint: _pixelPaint,
        );
      }
    }

    // 1.3 Preview do caminho A* (trilha de pontos + anel no destino estilo SPD)
    if (state.autoWalkPath.isNotEmpty) {
      for (var i = 0; i < state.autoWalkPath.length; i++) {
        final p = state.autoWalkPath[i];
        final cx = (p.x + 0.5) * tileSize;
        final cy = (p.y + 0.5) * tileSize;
        if (i == state.autoWalkPath.length - 1) {
          canvas.drawCircle(Offset(cx, cy), tileSize * 0.28, _pathRingPaint);
        } else {
          canvas.drawCircle(Offset(cx, cy), 4.0, _pathDotPaint);
        }
      }
    }

    // 1.4 Drops físicos no chão (com culling + zero alocação)
    for (final drop in state.groundDrops) {
      if (drop.pos.x < minX || drop.pos.x > maxX || drop.pos.y < minY || drop.pos.y > maxY) continue;
      if (!map.inBounds(drop.pos)) continue;
      final vis = map.visibility[drop.pos.y][drop.pos.x];
      if (vis == VisibilityState.unseen) continue;
      final isVis = vis == VisibilityState.visible;
      final px = drop.pos.x * tileSize;
      final py = drop.pos.y * tileSize;
      final bob = isVis ? sin(_time * 5.0 + drop.id * 1.3) * 2.2 : 0.0;

      if (isVis) {
        final glowPaint = switch (drop.rarity) {
          'gold' => _dropGlowGold,
          'magic' => _dropGlowMagic,
          'potion' => _dropGlowPotion,
          _ => _dropGlowDefault,
        };
        canvas.drawCircle(
          Offset(px + tileSize * 0.5, py + tileSize * 0.55),
          tileSize * 0.36,
          glowPaint,
        );
      }

      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(px + tileSize * 0.5, py + tileSize * 0.80),
          width: tileSize * 0.42,
          height: tileSize * 0.14,
        ),
        _shadowPaint,
      );

      final sprite = _ensureDropSprite(drop.iconAsset);
      if (sprite != null) {
        _tmpPos.setValues(px + tileSize * 0.12, py + tileSize * 0.10 + bob);
        sprite.render(
          canvas,
          position: _tmpPos,
          size: _dropSizeVec,
          overridePaint: _pixelPaint,
        );
      }
    }

    // 1.5 Cadáveres/mochilas de personagens anteriores neste andar
    if (_corpseBagSprite != null) {
      for (final c in state.corpsesOnCurrentFloor) {
        if (c.pos.x < minX || c.pos.x > maxX || c.pos.y < minY || c.pos.y > maxY) continue;
        if (!map.inBounds(c.pos)) continue;
        if (map.visibility[c.pos.y][c.pos.x] == VisibilityState.unseen) continue;
        _tmpPos.setValues(c.pos.x * tileSize, c.pos.y * tileSize);
        _corpseBagSprite!.render(
          canvas,
          position: _tmpPos,
          size: _tileVec,
          overridePaint: _pixelPaint,
        );
      }
    }

    // 2. Monstros visíveis (com culling, lazy sprite loading e TextPainter pré-layoutado)
    for (final m in state.aliveMonsters) {
      if (m.pos.x < minX || m.pos.x > maxX || m.pos.y < minY || m.pos.y > maxY) continue;
      if (map.visibility[m.pos.y][m.pos.x] != VisibilityState.visible) continue;
      final anim = _monsterAnims[m.id];
      final pos = anim?.renderPos ?? (_tmpPos..setValues(m.pos.x * tileSize, m.pos.y * tileSize));
      final bob = sin(_time * 4.5 + m.id * 1.7) * 1.6;
      final sprite = _ensureEntitySprite(_monsterSpriteKey(m), 'mob_gnoll');
      if (sprite == null) continue;
      final paint = (anim != null && anim.hitFlash > 0) ? _hitFlashPaint : _pixelPaint;

      _renderEntitySprite(canvas, sprite, pos, anim?.facingLeft ?? false, bob, paint);

      final ratio = (m.hp / m.maxHp).clamp(0.0, 1.0);
      canvas.drawRect(
        Rect.fromLTWH(pos.x + 6, pos.y + 1, tileSize - 12, 4),
        _hpBgPaint,
      );
      canvas.drawRect(
        Rect.fromLTWH(pos.x + 6, pos.y + 1, (tileSize - 12) * ratio, 4),
        m.isBoss ? _hpBossPaint : _hpMobPaint,
      );

      if (m.asleep) {
        _zzzPainter.paint(
          canvas,
          Offset(pos.x + tileSize - _zzzPainter.width - 2, pos.y - 10 + sin(_time * 3 + m.id) * 2),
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
        _heroHaloPaint,
      );
    }
    final heroSprite = _ensureEntitySprite(_heroSpriteKey(), 'hero_warrior');
    if (heroSprite != null) {
      final heroBob = sin(_time * 4.2) * 1.5;
      final heroPaint = _heroAnim.hitFlash > 0
          ? _hitFlashPaint
          : (state.stealthActive ? _stealthPaint : _pixelPaint);

      _renderEntitySprite(canvas, heroSprite, heroPosPx, _heroAnim.facingLeft, heroBob, heroPaint);
    }

    // 4. VFX animados (4 frames) + Números flutuantes cacheados
    for (final fx in _activeVfx) {
      final frames = _ensureVfxFrames(fx.vfxKey);
      final progress = (fx.elapsed / _ActiveVfx.duration).clamp(0.0, 0.999);
      final fxX = fx.pos.x * tileSize;
      final fxY = fx.pos.y * tileSize;
      if (frames != null && frames.isNotEmpty) {
        final idx = (progress * frames.length).floor().clamp(0, frames.length - 1);
        _tmpPos.setValues(fxX, fxY);
        frames[idx].render(canvas, position: _tmpPos, size: _tileVec, overridePaint: _pixelPaint);
      }
      final tp = fx.textPainter;
      if (tp != null) {
        tp.paint(
          canvas,
          Offset(
            fxX + (tileSize - tp.width) / 2,
            fxY - 6 - (progress * 20),
          ),
        );
      }
    }

    canvas.restore();
  }
}
