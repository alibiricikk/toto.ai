class Fixture {
  final int id, leagueId, homeId, awayId;
  final String league, home, away;
  final DateTime date;

  Fixture({
    required this.id,
    required this.leagueId,
    required this.league,
    required this.homeId,
    required this.home,
    required this.awayId,
    required this.away,
    required this.date,
  });

  factory Fixture.fromApi(Map<String, dynamic> j) => Fixture(
        id: j['fixture']['id'],
        date: DateTime.parse(j['fixture']['date']).toLocal(),
        leagueId: j['league']['id'],
        league: j['league']['name'],
        homeId: j['teams']['home']['id'],
        home: j['teams']['home']['name'],
        awayId: j['teams']['away']['id'],
        away: j['teams']['away']['name'],
      );

  factory Fixture.fromJson(Map<String, dynamic> j) => Fixture(
        id: j['id'],
        leagueId: j['leagueId'],
        league: j['league'],
        homeId: j['homeId'],
        home: j['home'],
        awayId: j['awayId'],
        away: j['away'],
        date: DateTime.parse(j['date']),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'leagueId': leagueId,
        'league': league,
        'homeId': homeId,
        'home': home,
        'awayId': awayId,
        'away': away,
        'date': date.toIso8601String(),
      };
}

/// Takim basina mac basi gol istatistikleri.
class TeamStat {
  final double homeFor, homeAg, awayFor, awayAg;
  TeamStat(this.homeFor, this.homeAg, this.awayFor, this.awayAg);
}

/// 1 / X / 2 olasiliklari.
class Probs {
  final double h, d, a;
  final String? advice;
  final List<String> homeOut, awayOut;
  Probs(this.h, this.d, this.a,
      {this.advice, this.homeOut = const [], this.awayOut = const []});

  Probs normalized() {
    final s = h + d + a;
    return Probs(h / s, d / s, a / s,
        advice: advice, homeOut: homeOut, awayOut: awayOut);
  }
}
