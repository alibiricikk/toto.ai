import 'dart:math';
import 'models.dart';

class Predictor {
  static double _poisson(double lambda, int k) {
    double fact = 1;
    for (var i = 2; i <= k; i++) {
      fact *= i;
    }
    return exp(-lambda) * pow(lambda, k) / fact;
  }

  /// Poisson tabanli model: lig ortalamasina gore atak/savunma gucleri.
  static Probs? model(TeamStat? home, TeamStat? away, Map<int, TeamStat> all) {
    if (home == null || away == null || all.isEmpty) return null;
    final avgH =
        all.values.map((t) => t.homeFor).reduce((a, b) => a + b) / all.length;
    final avgA =
        all.values.map((t) => t.awayFor).reduce((a, b) => a + b) / all.length;
    if (avgH == 0 || avgA == 0) return null;

    final double lh =
        (home.homeFor * away.awayAg / avgH).clamp(0.2, 4.0).toDouble();
    final double la =
        (away.awayFor * home.homeAg / avgA).clamp(0.2, 4.0).toDouble();

    double h = 0, d = 0, a = 0;
    for (var i = 0; i <= 8; i++) {
      for (var j = 0; j <= 8; j++) {
        final p = _poisson(lh, i) * _poisson(la, j);
        if (i > j) {
          h += p;
        } else if (i == j) {
          d += p;
        } else {
          a += p;
        }
      }
    }
    return Probs(h, d, a).normalized();
  }

  /// Model, API tahmini ve oran olasiliklarini agirlikli birlestirir.
  static Probs? blend(Probs? m, Probs? api, Probs? odds) {
    final parts = <MapEntry<Probs, double>>[
      if (m != null) MapEntry(m, 0.3),
      if (api != null) MapEntry(api, 0.3),
      if (odds != null) MapEntry(odds, 0.4),
    ];
    if (parts.isEmpty) return null;
    final w = parts.fold<double>(0, (s, e) => s + e.value);
    double h = 0, d = 0, a = 0;
    for (final e in parts) {
      h += e.key.h * e.value / w;
      d += e.key.d * e.value / w;
      a += e.key.a * e.value / w;
    }
    return Probs(h, d, a, advice: api?.advice).normalized();
  }

  /// Eksik oyuncu sayisina gore kucuk, kaba bir duzeltme.
  /// (Oyuncunun onemini bilmedigi icin her eksik ~%1.2 puan kaydirir, en fazla %6.)
  static Probs applyInjuries(
      Probs p, List<String> homeOut, List<String> awayOut) {
    final shift =
        (0.012 * (homeOut.length - awayOut.length)).clamp(-0.06, 0.06).toDouble();
    double h = p.h, d = p.d, a = p.a;
    if (shift > 0) {
      h -= shift;
      a += shift * 0.7;
      d += shift * 0.3;
    } else if (shift < 0) {
      a += shift;
      h += -shift * 0.7;
      d += -shift * 0.3;
    }
    return Probs(max(h, 0.01), max(d, 0.01), max(a, 0.01),
            advice: p.advice, homeOut: homeOut, awayOut: awayOut)
        .normalized();
  }

  /// Tek / cift / uclu oneri.
  static String suggest(Probs p) {
    final s = [
      MapEntry('1', p.h),
      MapEntry('X', p.d),
      MapEntry('2', p.a),
    ]..sort((x, y) => y.value.compareTo(x.value));
    if (s[0].value >= 0.55) return 'Tek: ${s[0].key}';
    if (s[0].value + s[1].value >= 0.78) return 'Cift: ${s[0].key}-${s[1].key}';
    return 'Uclu: 1-X-2';
  }
}
