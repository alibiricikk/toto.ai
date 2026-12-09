import 'dart:convert';
import 'package:http/http.dart' as http;
import 'models.dart';

/// API-Football (api-sports.io) v3 istemcisi.
class ApiService {
  final String key;
  ApiService(this.key);

  static const _base = 'https://v3.football.api-sports.io';

  Future<List<dynamic>> _get(String path, Map<String, String> q) async {
    final uri = Uri.parse('$_base$path').replace(queryParameters: q);
    final r = await http.get(uri, headers: {'x-apisports-key': key});
    if (r.statusCode != 200) {
      throw Exception('API hatasi: ${r.statusCode}');
    }
    final body = jsonDecode(r.body) as Map<String, dynamic>;
    final errors = body['errors'];
    if (errors is Map && errors.isNotEmpty) {
      throw Exception(errors.values.first.toString());
    }
    return (body['response'] as List<dynamic>?) ?? [];
  }

  Future<List<Fixture>> upcoming(int league, int season, {int next = 15}) async {
    final res = await _get('/fixtures', {
      'league': '$league',
      'season': '$season',
      'next': '$next',
    });
    return res.map((e) => Fixture.fromApi(e as Map<String, dynamic>)).toList();
  }

  Future<Map<int, TeamStat>> standings(int league, int season) async {
    final res = await _get('/standings', {'league': '$league', 'season': '$season'});
    final out = <int, TeamStat>{};
    if (res.isEmpty) return out;
    final groups = res[0]['league']['standings'] as List<dynamic>;
    for (final g in groups) {
      for (final t in g as List<dynamic>) {
        double per(Map<String, dynamic> side, String k) {
          final played = (side['played'] ?? 0) as int;
          if (played == 0) return 0;
          return ((side['goals'][k] ?? 0) as int) / played;
        }

        final home = t['home'] as Map<String, dynamic>;
        final away = t['away'] as Map<String, dynamic>;
        out[t['team']['id'] as int] = TeamStat(
          per(home, 'for'),
          per(home, 'against'),
          per(away, 'for'),
          per(away, 'against'),
        );
      }
    }
    return out;
  }

  /// API-Football'un kendi tahmin endpoint'i (yuzde olarak doner).
  Future<Probs?> apiPrediction(int fixtureId) async {
    final res = await _get('/predictions', {'fixture': '$fixtureId'});
    if (res.isEmpty) return null;
    final p = res[0]['predictions'];
    double pct(dynamic s) =>
        double.tryParse(s.toString().replaceAll('%', '')) ?? 0;
    final pr = p['percent'];
    final probs = Probs(pct(pr['home']) / 100, pct(pr['draw']) / 100,
        pct(pr['away']) / 100,
        advice: p['advice']?.toString());
    if (probs.h + probs.d + probs.a == 0) return null;
    return probs.normalized();
  }

  /// Bahis oranlarindan (marji arindirilmis) olasilik; bookmaker ortalamasi.
  Future<Probs?> odds(int fixtureId) async {
    final res = await _get('/odds', {'fixture': '$fixtureId'});
    if (res.isEmpty) return null;
    double sh = 0, sd = 0, sa = 0;
    var n = 0;
    for (final b in (res[0]['bookmakers'] as List<dynamic>? ?? [])) {
      for (final bet in (b['bets'] as List<dynamic>)) {
        if (bet['id'] != 1) continue; // Match Winner
        double h = 0, d = 0, a = 0;
        for (final v in (bet['values'] as List<dynamic>)) {
          final o = double.tryParse(v['odd'].toString()) ?? 0;
          if (o <= 1) continue;
          switch (v['value']) {
            case 'Home':
              h = 1 / o;
              break;
            case 'Draw':
              d = 1 / o;
              break;
            case 'Away':
              a = 1 / o;
              break;
          }
        }
        final s = h + d + a;
        if (h > 0 && d > 0 && a > 0) {
          sh += h / s;
          sd += d / s;
          sa += a / s;
          n++;
        }
      }
    }
    if (n == 0) return null;
    return Probs(sh / n, sd / n, sa / n);
  }

  /// Sakat / cezali oyuncular (ev sahibi, deplasman).
  Future<({List<String> home, List<String> away})> injuries(
      int fixtureId, int homeId) async {
    final res = await _get('/injuries', {'fixture': '$fixtureId'});
    final home = <String>[];
    final away = <String>[];
    final seen = <int>{};
    for (final e in res) {
      final pid = (e['player']['id'] as int?) ?? 0;
      if (!seen.add(pid)) continue;
      final name = e['player']['name'].toString();
      if (e['team']['id'] == homeId) {
        home.add(name);
      } else {
        away.add(name);
      }
    }
    return (home: home, away: away);
  }
}
