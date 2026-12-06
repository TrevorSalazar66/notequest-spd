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
  floorSpecial,
  water,
  pillar,
  bookshelf,
  fountain,
  pedestal,
  doorUnchecked,
  doorLocked,
  doorOpen,
  doorBroken,
  stairsDown,
  stairsUp,
  chest,
  chestOpened,
  trapVisible,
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

/// Mapa 2D por andar estilo Shattered Pixel Dungeon, gerado proceduralmente porta a porta
/// com garantia de saída para o próximo andar (sem dead-ends) e adornos ambientais.
class DungeonGridMap {
  final int width;
  final int height;
  final int depth; // 1, 2 ou 3 (Sala Final)

  late final List<List<TileType>> tiles;
  late final List<List<VisibilityState>> visibility;
  final List<RoomSegment> segments = [];
  final Map<GridPoint, DoorInfo> doors = {};
  final Set<GridPoint> wallTorches = {};
  final Set<GridPoint> usedInteractables = {};
  int _nextSegmentId = 1;

  DungeonGridMap({
    this.width = 55,
    this.height = 55,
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

  bool get hasStairsDown {
    for (var y = 0; y < height; y++) {
      for (var x = 0; x < width; x++) {
        if (tiles[y][x] == TileType.stairsDown) return true;
      }
    }
    return false;
  }

  int get unopenedDoorCount {
    var count = 0;
    for (final d in doors.values) {
      final t = tileAt(d.pos);
      if (t == TileType.doorUnchecked || t == TileType.doorLocked) {
        count++;
      }
    }
    return count;
  }

  bool isWalkable(GridPoint p) {
    final t = tileAt(p);
    return t == TileType.floor ||
        t == TileType.floorSpecial ||
        t == TileType.water ||
        t == TileType.doorOpen ||
        t == TileType.doorBroken ||
        t == TileType.stairsDown ||
        t == TileType.stairsUp ||
        t == TileType.chest ||
        t == TileType.chestOpened ||
        t == TileType.trapVisible ||
        t == TileType.trapTriggered ||
        t == TileType.bossAltar;
  }

  bool isOpaque(GridPoint p) {
    final t = tileAt(p);
    return t == TileType.empty ||
        t == TileType.wall ||
        t == TileType.pillar ||
        t == TileType.bookshelf ||
        t == TileType.doorUnchecked ||
        t == TileType.doorLocked;
  }

  RoomSegment? segmentAt(GridPoint p) {
    for (final s in segments) {
      if (s.contains(p)) return s;
    }
    return null;
  }

  /// Cria o salão inicial do andar no centro do mapa com adornos e tochas de parede.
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
      // Tapete cerimonial no salão do chefe
      for (var y = cy - 2; y <= cy + 2; y++) {
        for (var x = cx - 2; x <= cx + 2; x++) {
          setTile(GridPoint(x, y), TileType.floorSpecial);
        }
      }
      setTile(GridPoint(cx - 3, cy - 3), TileType.pillar);
      setTile(GridPoint(cx + 3, cy - 3), TileType.pillar);
      setTile(GridPoint(cx - 3, cy + 3), TileType.pillar);
      setTile(GridPoint(cx + 3, cy + 3), TileType.pillar);
      setTile(GridPoint(cx, cy + 3), TileType.stairsUp);
      setTile(GridPoint(cx, cy - 1), TileType.bossAltar);
      wallTorches.add(GridPoint(cx - 2, cy - 5));
      wallTorches.add(GridPoint(cx + 2, cy - 5));
      seg.entered = true;
      return seg;
    }

    final seg = _carveRect(cx - 2, cy - 2, 5, 5, SegmentKind.entrance);
    // Tapete central na entrada
    for (var dy = -1; dy <= 1; dy++) {
      for (var dx = -1; dx <= 1; dx++) {
        setTile(GridPoint(cx + dx, cy + dy), TileType.floorSpecial);
      }
    }
    setTile(GridPoint(cx, cy), TileType.stairsUp);
    wallTorches.add(GridPoint(cx - 1, cy - 3));
    wallTorches.add(GridPoint(cx + 1, cy - 3));
    seg.entered = true;

    // 3 portas iniciais para exploração imediata
    _placeDoor(GridPoint(cx, cy - 3), seg.id, const GridPoint(0, -1));
    _placeDoor(GridPoint(cx - 3, cy), seg.id, const GridPoint(-1, 0));
    _placeDoor(GridPoint(cx + 3, cy), seg.id, const GridPoint(1, 0));
    return seg;
  }

  /// Verifica se um retângulo interior está livre (sem invadir outras salas).
  bool _areaIsFree(int rx, int ry, int w, int h) {
    if (rx < 2 || ry < 2 || rx + w > width - 2 || ry + h > height - 2) {
      return false;
    }
    for (var y = ry; y < ry + h; y++) {
      for (var x = rx; x < rx + w; x++) {
        if (tiles[y][x] != TileType.empty) return false;
      }
    }
    return true;
  }

  (int, int) _originBehindDoor(DoorInfo door, int w, int h) {
    if (door.direction.x == 1) {
      return (door.pos.x + 1, door.pos.y - h ~/ 2);
    } else if (door.direction.x == -1) {
      return (door.pos.x - w, door.pos.y - h ~/ 2);
    } else if (door.direction.y == 1) {
      return (door.pos.x - w ~/ 2, door.pos.y + 1);
    } else {
      return (door.pos.x - w ~/ 2, door.pos.y - h);
    }
  }

  /// Escava um novo segmento atrás de uma porta aberta sem sobrepor salas existentes
  /// e garantindo que andares 1 e 2 sempre tenham saída para o próximo nível!
  RoomSegment? carveSegmentBehindDoor(
    DoorInfo door,
    String segmentText,
    Random rng, {
    bool allowStairsDown = true,
  }) {
    final lower = segmentText.toLowerCase();
    // Se esta é a última porta fechada do andar e ainda não existe escadaria de descida,
    // garante que este segmento tenha escadaria para evitar beco sem saída!
    final mustPlaceStairs = allowStairsDown && !hasStairsDown && unopenedDoorCount == 0;

    final isStairs = mustPlaceStairs || lower.contains('escadaria');
    final isCorridor = !isStairs && (lower.contains('corredor') || lower.contains('túnel'));
    final hasPillars = lower.contains('pilar');

    // Lista de tamanhos preferenciais (tenta do maior para o menor até caber sem colisão)
    final sizeCandidates = <(int, int)>[];
    SegmentKind kind;
    if (isStairs) {
      kind = SegmentKind.stairs;
      sizeCandidates.addAll([(3, 3)]);
    } else if (isCorridor) {
      kind = SegmentKind.corridor;
      if (door.direction.x != 0) {
        sizeCandidates.addAll([(7, 3), (5, 3), (3, 3)]);
      } else {
        sizeCandidates.addAll([(3, 7), (3, 5), (3, 3)]);
      }
    } else if (lower.contains('grande') || lower.contains('salão')) {
      kind = SegmentKind.room;
      sizeCandidates.addAll([(7, 7), (5, 5), (3, 3)]);
    } else if (lower.contains('comprid')) {
      kind = SegmentKind.room;
      sizeCandidates.addAll(
        door.direction.x != 0 ? [(7, 5), (5, 5), (3, 3)] : [(5, 7), (5, 5), (3, 3)],
      );
    } else if (lower.contains('pequen')) {
      kind = SegmentKind.room;
      sizeCandidates.addAll([(3, 3)]);
    } else {
      kind = SegmentKind.room;
      sizeCandidates.addAll([(5, 5), (3, 3)]);
    }

    int? chosenRx;
    int? chosenRy;
    int chosenW = 3;
    int chosenH = 3;

    for (final (cw, ch) in sizeCandidates) {
      final (rx, ry) = _originBehindDoor(door, cw, ch);
      if (_areaIsFree(rx, ry, cw, ch)) {
        chosenRx = rx;
        chosenRy = ry;
        chosenW = cw;
        chosenH = ch;
        break;
      }
    }

    // Fallback: se o espaço imediato já estiver ocupado por outro segmento adjacente,
    // conecta a porta diretamente ao piso existente sem criar parede quebrada!
    if (chosenRx == null || chosenRy == null) {
      final behind = door.pos + door.direction;
      if (inBounds(behind)) {
        if (tileAt(behind) == TileType.wall || tileAt(behind) == TileType.empty) {
          setTile(behind, TileType.floor);
        }
        final existing = segmentAt(behind);
        if (existing != null) {
          door.toSegmentId = existing.id;
          if (mustPlaceStairs && !hasStairsDown) {
            setTile(existing.center, TileType.stairsDown);
          }
          return existing;
        }
      }
      // Último recurso: cria uma câmara compacta 3x3
      final (rx, ry) = _originBehindDoor(door, 3, 3);
      chosenRx = rx.clamp(2, width - 5);
      chosenRy = ry.clamp(2, height - 5);
      chosenW = 3;
      chosenH = 3;
    }

    final seg = _carveRect(chosenRx, chosenRy, chosenW, chosenH, kind);
    door.toSegmentId = seg.id;

    // Garante passagem livre imediatamente atrás da porta
    final behind = door.pos + door.direction;
    if (inBounds(behind)) {
      setTile(behind, TileType.floor);
    }

    // Adornos arquitetônicos
    if (hasPillars && chosenW >= 5 && chosenH >= 5) {
      setTile(GridPoint(chosenRx + 1, chosenRy + 1), TileType.pillar);
      setTile(GridPoint(chosenRx + chosenW - 2, chosenRy + 1), TileType.pillar);
      setTile(GridPoint(chosenRx + 1, chosenRy + chosenH - 2), TileType.pillar);
      setTile(GridPoint(chosenRx + chosenW - 2, chosenRy + chosenH - 2), TileType.pillar);
    }

    if (chosenW >= 5 && chosenH >= 5 && !isCorridor) {
      // Tapete central + tocha na parede norte
      for (var y = chosenRy + 1; y < chosenRy + chosenH - 1; y++) {
        for (var x = chosenRx + 1; x < chosenRx + chosenW - 1; x++) {
          if (tileAt(GridPoint(x, y)) == TileType.floor) {
            setTile(GridPoint(x, y), TileType.floorSpecial);
          }
        }
      }
      final northWall = GridPoint(chosenRx + chosenW ~/ 2, chosenRy - 1);
      if (tileAt(northWall) == TileType.wall) {
        wallTorches.add(northWall);
      }
    } else if (rng.nextInt(2) == 0) {
      final northWall = GridPoint(chosenRx + chosenW ~/ 2, chosenRy - 1);
      if (tileAt(northWall) == TileType.wall) {
        wallTorches.add(northWall);
      }
    }

    if (isStairs) {
      setTile(seg.center, TileType.stairsDown);
    }

    // Quantidade de portas novas conforme tabela Segmentos
    var doorCount = 0;
    if (lower.contains('três portas') || lower.contains('3 portas')) {
      doorCount = 3;
    } else if (lower.contains('duas portas') || lower.contains('2 portas')) {
      doorCount = 2;
    } else if (lower.contains('uma porta') || lower.contains('1 porta')) {
      doorCount = 1;
    }

    var placedDoors = 0;
    if (doorCount > 0) {
      placedDoors = _placeOutgoingDoors(seg, door.direction, doorCount, rng);
    }

    // Garantia final anti-softlock: se não restou nenhuma porta fechada no andar inteiro
    // e ainda não existe escadaria para descer, coloca escadaria nesta sala!
    if (allowStairsDown && !hasStairsDown && unopenedDoorCount == 0 && placedDoors == 0) {
      setTile(seg.center, TileType.stairsDown);
    }

    return seg;
  }

  /// Aplica um layout pré-setado ASCII (24 presets por categoria x 3 andares x masmorra),
  /// rotacionando 90 graus automaticamente quando a sala/corredor é vertical.
  void applyPresetLayout(RoomSegment seg, List<String> asciiRows, GridPoint doorDir) {
    if (asciiRows.isEmpty) return;
    final srcH = asciiRows.length;
    final srcW = asciiRows.first.length;

    // Rotaciona 90° se a orientação do segmento (vertical vs horizontal) for oposta à do preset
    final rotate = (seg.height > seg.width && srcW > srcH) ||
        (seg.width > seg.height && srcH > srcW);

    final effW = rotate ? srcH : srcW;
    final effH = rotate ? srcW : srcH;

    for (var ly = 0; ly < seg.height; ly++) {
      for (var lx = 0; lx < seg.width; lx++) {
        final gx = seg.x + lx;
        final gy = seg.y + ly;
        final gp = GridPoint(gx, gy);
        final existing = tileAt(gp);
        // Nunca sobrescreve escadas, baús ou altares
        if (existing == TileType.stairsDown ||
            existing == TileType.stairsUp ||
            existing == TileType.chest ||
            existing == TileType.bossAltar) {
          continue;
        }
        // Mapeia coordenada proporcional se o segmento foi reduzido para caber
        final px = (lx * effW) ~/ seg.width;
        final py = (ly * effH) ~/ seg.height;
        final ch = rotate ? asciiRows[px][srcW - 1 - py] : asciiRows[py][px];

        final mapped = switch (ch) {
          ',' => TileType.floorSpecial,
          '#' => TileType.wall,
          'P' => TileType.pillar,
          'B' => TileType.bookshelf,
          'F' => TileType.fountain,
          'A' => TileType.pedestal,
          _ => TileType.floor,
        };
        setTile(gp, mapped);
      }
    }

    // Garante que os 4 pontos de acesso das bordas (portas) fiquem sempre transitáveis
    final midX = seg.x + seg.width ~/ 2;
    final midY = seg.y + seg.height ~/ 2;
    for (final anchor in [
      GridPoint(midX, seg.y),
      GridPoint(midX, seg.y + seg.height - 1),
      GridPoint(seg.x, midY),
      GridPoint(seg.x + seg.width - 1, midY),
    ]) {
      final t = tileAt(anchor);
      if (t != TileType.stairsDown && t != TileType.stairsUp && t != TileType.chest) {
        if (!isWalkable(anchor)) {
          setTile(anchor, TileType.floor);
        }
      }
    }
  }

  /// Popula terreno tático estilo SPD na sala (poças de água e armadilhas visíveis no chão).
  void addTacticalFeatures(RoomSegment seg, Random rng) {
    if (seg.width < 4 || seg.height < 4) return;
    // 35% chance de 1-2 poças de água táticas (conduzem Relâmpago +50%, apagam Fogo)
    if (rng.nextInt(100) < 35) {
      final px = seg.x + 1 + rng.nextInt(seg.width - 2);
      final py = seg.y + 1 + rng.nextInt(seg.height - 2);
      final p = GridPoint(px, py);
      if (tileAt(p) == TileType.floor) {
        setTile(p, TileType.water);
        final p2 = GridPoint(px + 1, py);
        if (seg.contains(p2) && tileAt(p2) == TileType.floor) {
          setTile(p2, TileType.water);
        }
      }
    }
    // 35% chance de armadilha visível no chão (pode desviar, desarmar ou atrair monstros!)
    if (rng.nextInt(100) < 35) {
      final tx = seg.x + 1 + rng.nextInt(seg.width - 2);
      final ty = seg.y + 1 + rng.nextInt(seg.height - 2);
      final tp = GridPoint(tx, ty);
      if (tileAt(tp) == TileType.floor) {
        setTile(tp, TileType.trapVisible);
      }
    }
  }

  /// Aplica adornos temáticos reais (estantes, fontes, pedestais) conforme o Conteúdo da Sala.
  void applyRoomDecor(RoomSegment room, String contentText) {
    final lower = contentText.toLowerCase();
    final northCenter = GridPoint(room.x + room.width ~/ 2, room.y - 1);

    if (lower.contains('biblioteca') || lower.contains('estante') || lower.contains('livro')) {
      for (var x = room.x; x < room.x + room.width; x++) {
        final wallPos = GridPoint(x, room.y - 1);
        if (tileAt(wallPos) == TileType.wall && !wallTorches.contains(wallPos)) {
          setTile(wallPos, TileType.bookshelf);
        }
      }
    } else if (lower.contains('fonte') || lower.contains('poço') || lower.contains('caldeirão')) {
      if (tileAt(room.center) == TileType.floor || tileAt(room.center) == TileType.floorSpecial) {
        setTile(room.center, TileType.fountain);
      }
    } else if (lower.contains('estátua') || lower.contains('altar') || lower.contains('sarcófago')) {
      if (room.width >= 5 && room.height >= 5) {
        final corner = GridPoint(room.x + 1, room.y + 1);
        if (tileAt(corner) == TileType.floor || tileAt(corner) == TileType.floorSpecial) {
          setTile(corner, TileType.pedestal);
        }
      } else if (tileAt(northCenter) == TileType.wall) {
        wallTorches.add(northCenter);
      }
    }
  }

  RoomSegment _carveRect(
    int rx,
    int ry,
    int w,
    int h,
    SegmentKind kind, {
    bool isBossRoom = false,
  }) {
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
    wallTorches.remove(pos);
    setTile(pos, TileType.doorUnchecked);
    doors[pos] = DoorInfo(
      pos: pos,
      fromSegmentId: fromSegmentId,
      direction: dir,
    );
  }

  int _placeOutgoingDoors(RoomSegment seg, GridPoint incomingDir, int count, Random rng) {
    final candidates = <(GridPoint, GridPoint)>[
      (GridPoint(seg.x + seg.width ~/ 2, seg.y - 1), const GridPoint(0, -1)),
      (GridPoint(seg.x + seg.width ~/ 2, seg.y + seg.height), const GridPoint(0, 1)),
      (GridPoint(seg.x - 1, seg.y + seg.height ~/ 2), const GridPoint(-1, 0)),
      (GridPoint(seg.x + seg.width, seg.y + seg.height ~/ 2), const GridPoint(1, 0)),
    ];

    final backDir = GridPoint(-incomingDir.x, -incomingDir.y);
    candidates.removeWhere((c) => c.$2 == backDir);
    candidates.shuffle(rng);

    var placed = 0;
    for (final (pos, dir) in candidates) {
      if (placed >= count) break;
      final testDoor = DoorInfo(pos: pos, fromSegmentId: seg.id, direction: dir);
      final (rx, ry) = _originBehindDoor(testDoor, 3, 3);
      // Só coloca porta se houver pelo menos 3x3 livres além dela
      if (tileAt(pos) == TileType.wall && _areaIsFree(rx, ry, 3, 3)) {
        _placeDoor(pos, seg.id, dir);
        placed++;
      }
    }
    return placed;
  }
}
