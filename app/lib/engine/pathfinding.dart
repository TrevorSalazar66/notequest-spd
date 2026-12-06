import 'grid_map.dart';

/// Pathfinding A* em grid 2D (4 direções ou 8 direções) para movimentação estilo SPD.
class Pathfinding {
  static const List<GridPoint> _dirs4 = [
    GridPoint(0, -1),
    GridPoint(0, 1),
    GridPoint(-1, 0),
    GridPoint(1, 0),
  ];

  /// Retorna a lista de passos de [start] (exclusivo) até [goal] (inclusivo).
  /// Se [allowGoalNonWalkable] for true, permite mirar em uma porta ou monstro adjacente.
  static List<GridPoint> findPath(
    DungeonGridMap map,
    GridPoint start,
    GridPoint goal, {
    Set<GridPoint> blocked = const {},
    bool allowGoalNonWalkable = false,
    int maxSteps = 200,
  }) {
    if (start == goal) return const [];
    if (!map.inBounds(goal)) return const [];
    if (!allowGoalNonWalkable && (!map.isWalkable(goal) || blocked.contains(goal))) {
      return const [];
    }

    final open = <GridPoint>{start};
    final closed = <GridPoint>{};
    final cameFrom = <GridPoint, GridPoint>{};
    final gScore = <GridPoint, int>{start: 0};
    final fScore = <GridPoint, int>{start: start.manhattanTo(goal)};

    var iterations = 0;
    while (open.isNotEmpty && iterations < maxSteps * 4) {
      iterations++;
      GridPoint? current;
      var bestF = 1 << 30;
      for (final p in open) {
        final f = fScore[p] ?? (1 << 30);
        if (f < bestF) {
          bestF = f;
          current = p;
        }
      }
      if (current == null) break;

      if (current == goal) {
        return _reconstruct(cameFrom, current, start);
      }

      open.remove(current);
      closed.add(current);

      for (final d in _dirs4) {
        final next = current + d;
        if (!map.inBounds(next) || closed.contains(next)) continue;

        final isGoal = next == goal;
        if (!isGoal && (!map.isWalkable(next) || blocked.contains(next))) {
          continue;
        }

        final tentativeG = (gScore[current] ?? 0) + 1;
        if (tentativeG < (gScore[next] ?? (1 << 30))) {
          cameFrom[next] = current;
          gScore[next] = tentativeG;
          fScore[next] = tentativeG + next.manhattanTo(goal);
          open.add(next);
        }
      }
    }

    return const [];
  }

  static List<GridPoint> _reconstruct(
    Map<GridPoint, GridPoint> cameFrom,
    GridPoint current,
    GridPoint start,
  ) {
    final path = <GridPoint>[];
    var node = current;
    while (node != start) {
      path.add(node);
      final prev = cameFrom[node];
      if (prev == null) break;
      node = prev;
    }
    return path.reversed.toList();
  }
}
