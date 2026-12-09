import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'api_service.dart';
import 'models.dart';
import 'pick_page.dart';
import 'predictor.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});
  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> with WidgetsBindingObserver {
  List<Fixture> coupon = [];
  final Map<int, Probs> probs = {};
  bool loading = false;
  String? error;
  DateTime? updated;
  Timer? timer;
  String apiKey = '';

  static const refreshEvery = Duration(hours: 6);

  int get season {
    final n = DateTime.now();
    return n.month >= 7 ? n.year : n.year - 1;
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    timer = Timer.periodic(refreshEvery, (_) => refresh());
    _init();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    timer?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed &&
        (updated == null || DateTime.now().difference(updated!) > refreshEvery)) {
      refresh();
    }
  }

  Future<void> _init() async {
    final p = await SharedPreferences.getInstance();
    apiKey = p.getString('apiKey') ?? '';
    final raw = p.getString('coupon');
    if (raw != null) {
      coupon = (jsonDecode(raw) as List)
          .map((e) => Fixture.fromJson(e as Map<String, dynamic>))
          .toList();
    }
    if (mounted) setState(() {});
    if (coupon.isNotEmpty && apiKey.isNotEmpty) refresh();
  }

  Future<void> _saveCoupon() async {
    final p = await SharedPreferences.getInstance();
    await p.setString('coupon', jsonEncode(coupon.map((f) => f.toJson()).toList()));
  }

  Future<void> refresh() async {
    if (apiKey.isEmpty || coupon.isEmpty || loading) return;
    setState(() {
      loading = true;
      error = null;
    });
    try {
      final api = ApiService(apiKey);
      final tables = <int, Map<int, TeamStat>>{};
      for (final id in coupon.map((f) => f.leagueId).toSet()) {
        try {
          tables[id] = await api.standings(id, season);
        } catch (_) {
          tables[id] = {};
        }
      }
      for (final f in coupon) {
        final t = tables[f.leagueId] ?? {};
        final m = Predictor.model(t[f.homeId], t[f.awayId], t);
        Probs? a;
        Probs? o;
        try {
          a = await api.apiPrediction(f.id);
        } catch (_) {}
        try {
          o = await api.odds(f.id);
        } catch (_) {}
        final base = Predictor.blend(m, a, o);
        if (base != null) {
          Probs result = base;
          try {
            final inj = await api.injuries(f.id, f.homeId);
            result = Predictor.applyInjuries(base, inj.home, inj.away);
          } catch (_) {}
          probs[f.id] = result;
        }
      }
      updated = DateTime.now();
    } catch (e) {
      error = e.toString();
    }
    if (mounted) setState(() => loading = false);
  }

  Future<void> _askKey() async {
    final c = TextEditingController(text: apiKey);
    final v = await showDialog<String>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('API-Football anahtari'),
        content: TextField(
            controller: c,
            decoration: const InputDecoration(hintText: 'x-apisports-key')),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, c.text.trim()),
              child: const Text('Kaydet')),
        ],
      ),
    );
    if (v == null) return;
    final p = await SharedPreferences.getInstance();
    await p.setString('apiKey', v);
    setState(() => apiKey = v);
    refresh();
  }

  Future<void> _pick() async {
    if (apiKey.isEmpty) {
      await _askKey();
      if (apiKey.isEmpty) return;
    }
    if (!mounted) return;
    final res = await Navigator.push<List<Fixture>>(
      context,
      MaterialPageRoute(
        builder: (_) => PickPage(
            api: ApiService(apiKey), season: season, selected: coupon),
      ),
    );
    if (res == null) return;
    res.sort((a, b) => a.date.compareTo(b.date));
    setState(() => coupon = res);
    await _saveCoupon();
    refresh();
  }

  @override
  Widget build(BuildContext context) {
    final fmt = DateFormat('dd.MM.yyyy HH:mm');
    return Scaffold(
      appBar: AppBar(
        title: const Text('Toto AI'),
        actions: [
          IconButton(icon: const Icon(Icons.refresh), onPressed: refresh),
          IconButton(icon: const Icon(Icons.key), onPressed: _askKey),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _pick,
        icon: const Icon(Icons.playlist_add),
        label: const Text('Mac sec'),
      ),
      body: Column(
        children: [
          if (loading) const LinearProgressIndicator(),
          if (error != null)
            Padding(
                padding: const EdgeInsets.all(12),
                child: Text(error!, style: const TextStyle(color: Colors.red))),
          if (updated != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text('Son guncelleme: ${fmt.format(updated!)}',
                  style: Theme.of(context).textTheme.bodySmall),
            ),
          Expanded(
            child: coupon.isEmpty
                ? const Center(
                    child: Padding(
                      padding: EdgeInsets.all(24),
                      child: Text(
                          'Henuz mac yok. "Mac sec" ile bu haftanin 15 macini ekle.',
                          textAlign: TextAlign.center),
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.only(bottom: 90),
                    itemCount: coupon.length + 1,
                    itemBuilder: (_, i) =>
                        i == coupon.length ? _footer() : _card(i, coupon[i]),
                  ),
          ),
        ],
      ),
    );
  }

  String _out(List<String> l) => l.isEmpty ? '-' : l.join(', ');

  Widget _footer() => const Padding(
        padding: EdgeInsets.all(16),
        child: Text(
          'Bu uygulama istatistiksel olasilik hesaplar; sonuc garantisi vermez. '
          'Sorumlu oyna.',
          style: TextStyle(fontSize: 12),
          textAlign: TextAlign.center,
        ),
      );

  Widget _card(int i, Fixture f) {
    final p = probs[f.id];
    final top = p == null
        ? ''
        : (p.h >= p.d && p.h >= p.a ? '1' : (p.a >= p.d ? '2' : 'X'));
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('${i + 1}. ${f.home} - ${f.away}',
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
            Text('${f.league} • ${DateFormat('dd.MM HH:mm').format(f.date)}',
                style: Theme.of(context).textTheme.bodySmall),
            if (p == null)
              const Padding(
                  padding: EdgeInsets.only(top: 8),
                  child: Text('Analiz bekleniyor...'))
            else ...[
              _bar('1', p.h, top == '1'),
              _bar('X', p.d, top == 'X'),
              _bar('2', p.a, top == '2'),
              const SizedBox(height: 8),
              Chip(label: Text(Predictor.suggest(p))),
              if (p.advice != null)
                Text(p.advice!, style: Theme.of(context).textTheme.bodySmall),
              if (p.homeOut.isNotEmpty || p.awayOut.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                      'Eksikler\n${f.home}: ${_out(p.homeOut)}\n${f.away}: ${_out(p.awayOut)}',
                      style: Theme.of(context).textTheme.bodySmall),
                ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _bar(String l, double v, bool top) => Padding(
        padding: const EdgeInsets.only(top: 6),
        child: Row(children: [
          SizedBox(
              width: 20,
              child: Text(l,
                  style: TextStyle(
                      fontWeight: top ? FontWeight.bold : FontWeight.normal))),
          Expanded(child: LinearProgressIndicator(value: v, minHeight: 8)),
          SizedBox(
              width: 48,
              child: Text('${(v * 100).round()}%', textAlign: TextAlign.right)),
        ]),
      );
}
