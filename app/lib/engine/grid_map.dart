import 'dart:math';

/// Coordenada discreta no grid 2D (estilo SPD).
class GridPoint {
  final int x;
  final int y;

  const GridPoint(this.x, this.y);

  int manhattanTo(GridPoint other) => (x - other.x).abs() + (y - other.y).abs();
  int chebyshevTo(GridPoint other) => max((x - other.x).abs(), (y - other.y).abs());

  GridPoint operator +(GridPoint other) => GridPoint(x + other.x, y + other.y);

  @override
  bool operator ==(Object other) =>
      identical(this, other) || other is GridPoint && x == other.x && y == other.y;

  @override
  int get hashCode => Object.hash(x, y);

  @override
  String toString() => '($x, $y)';
}

enum TileType {
  empty,
  wall,
  floor,
  pillar,
  doorUnchecked,
  doorLocked,
  doorOpen,
  doorBroken,
  stairsDown,
  stairsUp,
  chest,
  chestOpened,
  trapTriggered,
  bossAltar,
}

enum VisibilityState {
  unseen,
  explored,
  visible,
}

enum SegmentKind {
  entrance,
  corridor,
  room,
  stairs,
  bossRoom,
}

class RoomSegment {
  final int id;
  final SegmentKind kind;
  final int x;
  final int y;
  final int width;
  final int height;
  String? contentText;
  bool canHaveSecret;
  bool secretSearched;
  bool trapDisarmed;
  bool entered;
  bool isBossRoom;

  RoomSegment({
    required this.id,
    required this.kind,
    required this.x,
    required this.y,
    required this.width,
    required this.height,
    this.contentText,
    this.canHaveSecret = false,
    this.secretSearched = false,
    this.trapDisarmed = false,
    this.entered = false,
    this.isBossRoom = false,
  });

  bool contains(GridPoint p) =>
      p.x >= x && p.x < x + width && p.y >= y && p.y < y + height;

  GridPoint get center => GridPoint(x + width ~/ 2, y + height ~/ 2);
}

class DoorInfo {
  final GridPoint pos;
  final int fromSegmentId;
  final GridPoint direction; // (0,-1), (0,1), (-1,0), (1,0)
  int? toSegmentId;

  DoorInfo({
    required this.pos,
    required this.fromSegmentId,
    required this.direction,
    this.toSegmentId,
  });
}

/// Mapa 2D por andar estilo Shattered Pixel Dungeon, gerado proceduralmente porta a porta.
class DungeonGridMap {
  final int width;
  final int height;
  final int depth; // 1, 2 ou 3 (Sala Final)

  late final List<List<TileType>> tiles;
  late final List<List<VisibilityState>> visibility;
  final List<RoomSegment> segments = [];
  final Map<GridPoint, DoorInfo> doors = {};
  int _nextSegmentId = 1;

  DungeonGridMap({
    this.width = 45,
    this.height = 45,
    required this.depth,
  }) {
    tiles = List.generate(height, (_) => List.filled(width, TileType.empty));
    visibility = List.generate(height, (_) => List.filled(width, VisibilityState.unseen));
  }

  bool inBounds(GridPoint p) => p.x >= 0 && p.x < width && p.y >= 0 && p.y < height;

  TileType tileAt(GridPoint p) => inBounds(p) ? tiles[p.y][p.x] : TileType.empty;

  void setTile(GridPoint p, TileType type) {
    if (inBounds(p)) {
      tiles[p.y][p.x] = type;
    }
  }

  bool isWalkable(GridPoint p) {
    final t = tileAt(p);
    return t == TileType.floor ||
        t == TileType.doorOpen ||
        t == TileType.doorBroken ||
        t == TileType.stairsDown ||
        t == TileType.stairsUp ||
        t == TileType.chest ||
        t == TileType.chestOpened ||
        t == TileType.trapTriggered ||
        t == TileType.bossAltar;
  }

  bool isOpaque(GridPoint p) {
    final t = tileAt(p);
    return t == TileType.empty ||
        t == TileType.wall ||
        t == TileType.pillar ||
        t == TileType.doorUnchecked ||
        t == TileType.doorLocked;
  }

  RoomSegment? segmentAt(GridPoint p) {
    for (final s in segments) {
      if (s.contains(p)) return s;
    }
    return null;
  }

  /// Cria o salão inicial do andar no centro do mapa.
  RoomSegment buildEntrance({bool isBossFloor = false}) {
    final cx = width ~/ 2;
    final cy = height ~/ 2;

    if (isBossFloor) {
      final seg = _carveRect(
        cx - 4,
        cy - 4,
        9,
        9,
        SegmentKind.bossRoom,
        isBossRoom: true,
      );
      setTile(GridPoint(cx, cy + 3), TileType.stairsUp);
      setTile(GridPoint(cx, cy - 1), TileType.bossAltar);
      seg.entered = true;
      return seg;
    }

    final seg = _carveRect(cx - 2, cy - 2, 5, 5, SegmentKind.entrance);
    setTile(GridPoint(cx, cy), TileType.stairsUp);
    seg.entered = true;

    // 3 portas iniciais para exploração imediata
    _placeDoor(GridPoint(cx, cy - 3), seg.id, const GridPoint(0, -1));
    _placeDoor(GridPoint(cx - 3, cy), seg.id, const GridPoint(-1, 0));
    _placeDoor(GridPoint(cx + 3, cy), seg.id, const GridPoint(1, 0));
    return seg;
  }

  /// Escava um novo segmento atrás de uma porta aberta de acordo com a descrição da tabela Segmentos.
  RoomSegment? carveSegmentBehindDoor(DoorInfo door, String segmentText, Random rng) {
    final lower = segmentText.toLowerCase();
    final isStairs = lower.contains('escadaria');
    final isCorridor = lower.contains('corredor') || lower.contains('túnel');
    final hasPillars = lower.contains('pilar');

    int w;
    int h;
    SegmentKind kind;

    if (isStairs) {
      kind = SegmentKind.stairs;
      w = 3;
      h = 3;
    } else if (isCorridor) {
      kind = SegmentKind.corridor;
      if (door.direction.x != 0) {
        w = 6;
        h = 3;
      } else {
        w = 3;
        h = 6;
      }
    } else if (lower.contains('grande') || lower.contains('salão')) {
      kind = SegmentKind.room;
      w = 7;
      h = 7;
    } else if (lower.contains('comprid')) {
      kind = SegmentKind.room;
      w = door.direction.x != 0 ? 7 : 5;
      h = door.direction.y != 0 ? 7 : 5;
    } else if (lower.contains('pequen')) {
      kind = SegmentKind.room;
      w = 3;
      h = 3;
    } else {
      kind = SegmentKind.room;
      w = 5;
      h = 5;
    }

    // Calcula origem do retângulo de piso além da porta
    int rx;
    int ry;
    if (door.direction.x == 1) {
      rx = door.pos.x + 1;
      ry = door.pos.y - h ~/ 2;
    } else if (door.direction.x == -1) {
      rx = door.pos.x - w;
      ry = door.pos.y - h ~/ 2;
    } else if (door.direction.y == 1) {
      rx = door.pos.x - w ~/ 2;
      ry = door.pos.y + 1;
    } else {
      rx = door.pos.x - w ~/ 2;
      ry = door.pos.y - h;
    }

    // Garante limites seguros dentro do grid
    rx = rx.clamp(2, width - w - 3);
    ry = ry.clamp(2, height - h - 3);

    final seg = _carveRect(rx, ry, w, h, kind);
    door.toSegmentId = seg.id;

    // Garante que o tile imediatamente atrás da porta é piso
    final behind = door.pos + door.direction;
    if (inBounds(behind)) {
      setTile(behind, TileType.floor);
    }

    if (hasPillars && w >= 5 && h >= 5) {
      setTile(GridPoint(rx + 1, ry + 1), TileType.pillar);
      setTile(GridPoint(rx + w - 2, ry + 1), TileType.pillar);
      setTile(GridPoint(rx + 1, ry + h - 2), TileType.pillar);
      setTile(GridPoint(rx + w - 2, ry + h - 2), TileType.pillar);
    }

    if (isStairs) {
      setTile(seg.center, TileType.stairsDown);
    }

    // Quantidade de portas novas conforme texto da tabela
    var doorCount = 0;
    if (lower.contains('três portas') || lower.contains('3 portas')) {
      doorCount = 3;
    } else if (lower.contains('duas portas') || lower.contains('2 portas')) {
      doorCount = 2;
    } else if (lower.contains('uma porta') || lower.contains('1 porta')) {
      doorCount = 1;
    }

    if (doorCount > 0) {
      _placeOutgoingDoors(seg, door.direction, doorCount, rng);
    }

    return seg;
  }

  RoomSegment _carveRect(
    int rx,
    int ry,
    int w,
    int h,
    SegmentKind kind, {
    bool isBossRoom = false,
  }) {
    // Desenha paredes em volta onde ainda estiver vazio
    for (var y = ry - 1; y <= ry + h; y++) {
      for (var x = rx - 1; x <= rx + w; x++) {
        final p = GridPoint(x, y);
        if (!inBounds(p)) continue;
        if (x == rx - 1 || x == rx + w || y == ry - 1 || y == ry + h) {
          if (tileAt(p) == TileType.empty) {
            setTile(p, TileType.wall);
          }
        } else {
          setTile(p, TileType.floor);
        }
      }
    }

    final seg = RoomSegment(
      id: _nextSegmentId++,
      kind: kind,
      x: rx,
      y: ry,
      width: w,
      height: h,
      isBossRoom: isBossRoom,
    );
    segments.add(seg);
    return seg;
  }

  void _placeDoor(GridPoint pos, int fromSegmentId, GridPoint dir) {
    if (!inBounds(pos)) return;
    setTile(pos, TileType.doorUnchecked);
    doors[pos] = DoorInfo(
      pos: pos,
      fromSegmentId: fromSegmentId,
      direction: dir,
    );
  }

  void _placeOutgoingDoors(RoomSegment seg, GridPoint incomingDir, int count, Random rng) {
    final candidates = <(GridPoint, GridPoint)>[
      (GridPoint(seg.x + seg.width ~/ 2, seg.y - 1), const GridPoint(0, -1)),
      (GridPoint(seg.x + seg.width ~/ 2, seg.y + seg.height), const GridPoint(0, 1)),
      (GridPoint(seg.x - 1, seg.y + seg.height ~/ 2), const GridPoint(-1, 0)),
      (GridPoint(seg.x + seg.width, seg.y + seg.height ~/ 2), const GridPoint(1, 0)),
    ];

    // Remove a parede de onde viemos
    final backDir = GridPoint(-incomingDir.x, -incomingDir.y);
    candidates.removeWhere((c) => c.$2 == backDir);
    candidates.shuffle(rng);

    var placed = 0;
    for (final (pos, dir) in candidates) {
      if (placed >= count) break;
      final beyond = pos + dir;
      if (!inBounds(beyond)) continue;
      // Só coloca porta se houver espaço livre além da parede
      if (tileAt(pos) == TileType.wall && tileAt(beyond) == TileType.empty) {
        _placeDoor(pos, seg.id, dir);
        placed++;
      }
    }
  }
}
