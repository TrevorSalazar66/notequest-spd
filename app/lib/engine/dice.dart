import 'dart:math';

/// Rolador de dados compatível com todas as expressões do NoteQuest.
class DiceRoller {
  final Random _rng;

  DiceRoller([int? seed]) : _rng = Random(seed);

  int d6() => _rng.nextInt(6) + 1;

  int rollNd6(int n) {
    var total = 0;
    for (var i = 0; i < n; i++) {
      total += d6();
    }
    return total;
  }

  /// Role dois d6 e descarte o menor (vantagem de Anão, Pequenino, etc.).
  int d6Advantage() => max(d6(), d6());

  /// Avalia expressões como "1d6", "2d6", "1d6-2", "1d6+3", "3", "2d6 x 10".
  /// Retorna também o valor bruto do primeiro dado (importante para triggers de 1 e 6).
  DiceResult evalDetailed(String expr) {
    final clean = expr.toLowerCase().replaceAll(' ', '');
    final multParts = clean.split('x');
    final mult = multParts.length == 2 ? (int.tryParse(multParts[1]) ?? 1) : 1;
    final base = multParts[0];

    final regex = RegExp(r'^(\d*)d(\d+)([+-]\d+)?$');
    final match = regex.firstMatch(base);
    if (match != null) {
      final count = int.tryParse(match.group(1) ?? '') ?? 1;
      final sides = int.parse(match.group(2)!);
      final mod = int.tryParse(match.group(3) ?? '') ?? 0;
      var rawFirst = 0;
      var sum = 0;
      for (var i = 0; i < count; i++) {
        final r = _rng.nextInt(sides) + 1;
        if (i == 0) rawFirst = r;
        sum += r;
      }
      final total = max(0, (sum + mod) * mult);
      return DiceResult(total: total, rawDie: rawFirst);
    }

    final fixed = int.tryParse(base) ?? 0;
    return DiceResult(total: max(0, fixed * mult), rawDie: fixed);
  }

  int eval(String expr) => evalDetailed(expr).total;
}

class DiceResult {
  final int total;
  final int rawDie;

  const DiceResult({required this.total, required this.rawDie});
}
