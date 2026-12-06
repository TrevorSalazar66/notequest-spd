import 'dart:math';
import 'grid_map.dart';

/// Campo de Visão (FOV) estilo Shattered Pixel Dungeon com raio de tocha e névoa de guerra.
class FieldOfView {
  /// Recalcula a visibilidade do mapa a partir de [origin] com alcance [radius].
  static void compute(DungeonGridMap map, GridPoint origin, int radius) {
    // Rebaixa tiles visíveis anteriores para "explorados"
    for (var y = 0; y < map.height; y++) {
      for (var x = 0; x < map.width; x++) {
        if (map.visibility[y][x] == VisibilityState.visible) {
          map.visibility[y][x] = VisibilityState.explored;
        }
      }
    }

    if (!map.inBounds(origin)) return;
    map.visibility[origin.y][origin.x] = VisibilityState.visible;

    final minX = max(0, origin.x - radius);
    final maxX = min(map.width - 1, origin.x + radius);
    final minY = max(0, origin.y - radius);
    final maxY = min(map.height - 1, origin.y + radius);

    for (var y = minY; y <= maxY; y++) {
      for (var x = minX; x <= maxX; x++) {
        final dx = x - origin.x;
        final dy = y - origin.y;
        if (dx * dx + dy * dy > radius * radius) continue;

        final target = GridPoint(x, y);
        if (_hasLineOfSight(map, origin, target)) {
          map.visibility[y][x] = VisibilityState.visible;
        }
      }
    }
  }

  static bool _hasLineOfSight(DungeonGridMap map, GridPoint a, GridPoint b) {
    var x0 = a.x;
    var y0 = a.y;
    final x1 = b.x;
    final y1 = b.y;

    final dx = (x1 - x0).abs();
    final dy = (y1 - y0).abs();
    final sx = x0 < x1 ? 1 : -1;
    final sy = y0 < y1 ? 1 : -1;
    var err = dx - dy;

    while (true) {
      if (x0 == x1 && y0 == y1) return true;
      final current = GridPoint(x0, y0);
      if (current != a && map.isOpaque(current)) {
        return false;
      }
      final e2 = 2 * err;
      if (e2 > -dy) {
        err -= dy;
        x0 += sx;
      }
      if (e2 < dx) {
        err += dx;
        y0 += sy;
      }
    }
  }
}
