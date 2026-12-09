import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() => runApp(const TotoApp());

class TotoApp extends StatelessWidget {
  const TotoApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Toto AI',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(colorSchemeSeed: Colors.green, useMaterial3: true),
        home: const CouponPage(),
      );
}

const labels = ['1', 'X', '2'];

class MatchRow {
  final home = TextEditingController();
  final away = TextEditingController();
  final o1 = TextEditingController();
  final ox = TextEditingController();
  final o2 = TextEditingController();

  List<TextEditingController> get all => [home, away, o1, ox, o2];

  /// Oranlardan, komisyon payı arındırılmış 1/X/2 olasılıkları.
  List<double>? probs() {
    double? inv(TextEditingController c) {
      final v = double.tryParse(c.text.trim().replaceAll(',', '.'));
      return (v == null || v <= 1.0) ? null : 1 / v;
    }

    final a = inv(o1), b = inv(ox), c = inv(o2);
    if (a == null || b == null || c == null) return null;
    final s = a + b + c;
    return [a / s, b / s, c / s];
  }
}

/// Tek / çift / üçlü seçim (0=1, 1=X, 2=2).
List<int> pick(List<double> p) {
  final idx = [0, 1, 2]..sort((x, y) => p[y].compareTo(p[x]));
  if (p[idx[0]] >= 0.55) return [idx[0]];
  if (p[idx[0]] + p[idx[1]] >= 0.78) return [idx[0], idx[1]]..sort();
  return [0, 1, 2];
}

class CouponPage extends StatefulWidget {
  const CouponPage({super.key});

  @override
  State<CouponPage> createState() => _CouponPageState();
}

class _CouponPageState extends State<CouponPage> {
  final rows = List.generate(15, (_) => MatchRow());

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    for (final r in rows) {
      for (final c in r.all) {
        c.dispose();
      }
    }
    super.dispose();
  }

  Future<void> _load() async {
    final sp = await SharedPreferences.getInstance();
    final raw = sp.getString('rows');
    if (raw == null) return;
    final list = jsonDecode(raw) as List;
    for (var i = 0; i < 15 && i < list.length; i++) {
      final v = (list[i] as List).cast<String>();
      final all = rows[i].all;
      for (var j = 0; j < 5 && j < v.length; j++) {
        all[j].text = v[j];
      }
    }
    if (mounted) setState(() {});
  }

  Future<void> _save() async {
    final sp = await SharedPreferences.getInstance();
    final data = rows.map((r) => r.all.map((c) => c.text).toList()).toList();
    await sp.setString('rows', jsonEncode(data));
  }

  void _changed() {
    setState(() {});
    _save();
  }

  void _reset() {
    for (final r in rows) {
      for (final c in r.all) {
        c.clear();
      }
    }
    _changed();
  }

  @override
  Widget build(BuildContext context) {
    var ready = 0, kolon = 1;
    var hit = 1.0;
    for (final r in rows) {
      final p = r.probs();
      if (p == null) continue;
      final pk = pick(p);
      ready++;
      kolon *= pk.length;
      hit *= pk.fold<double>(0, (s, i) => s + p[i]);
    }
    return Scaffold(
      appBar: AppBar(
        title: const Text('Toto AI'),
        actions: [
          IconButton(
              icon: const Icon(Icons.delete_outline), onPressed: _reset),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 40),
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: Text(ready == 0
                ? 'Maç adlarını ve oranlarını (MS 1, MS 0, MS 2) gir. '
                    'Olasılıklar ve öneriler otomatik hesaplanır.'
                : 'Hazır maç: $ready/15 • Kolon sayısı: $kolon\n'
                    'Hazır maçların hepsinin tutma ihtimali ≈ 1/${(1 / hit).round()}'),
          ),
          for (var i = 0; i < 15; i++) _card(i),
          const Padding(
            padding: EdgeInsets.all(16),
            child: Text(
              'Bu uygulama bahis oranlarından olasılık hesaplar; '
              'sonuç garantisi vermez. Sorumlu oyna.',
              style: TextStyle(fontSize: 12),
              textAlign: TextAlign.center,
            ),
          ),
        ],
      ),
    );
  }

  Widget _field(TextEditingController c, String label, {bool text = false}) =>
      TextField(
        controller: c,
        onChanged: (_) => _changed(),
        keyboardType: text
            ? TextInputType.text
            : const TextInputType.numberWithOptions(decimal: true),
        decoration: InputDecoration(
          labelText: label,
          isDense: true,
          border: const OutlineInputBorder(),
        ),
      );

  Widget _bar(String l, double v, bool top) => Padding(
        padding: const EdgeInsets.only(top: 6),
        child: Row(children: [
          SizedBox(
            width: 20,
            child: Text(l,
                style: TextStyle(
                    fontWeight: top ? FontWeight.bold : FontWeight.normal)),
          ),
          Expanded(child: LinearProgressIndicator(value: v, minHeight: 8)),
          SizedBox(
            width: 48,
            child: Text('${(v * 100).round()}%', textAlign: TextAlign.right),
          ),
        ]),
      );

  Widget _card(int i) {
    final r = rows[i];
    final p = r.probs();
    final pk = p == null ? <int>[] : pick(p);
    final names = pk.map((k) => labels[k]).join('-');
    final tip = pk.length == 1
        ? 'Tek: $names'
        : pk.length == 2
            ? 'Çift: $names'
            : 'Üçlü: 1-X-2';
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Maç ${i + 1}',
                style: const TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            Row(children: [
              Expanded(child: _field(r.home, 'Ev sahibi', text: true)),
              const SizedBox(width: 8),
              Expanded(child: _field(r.away, 'Deplasman', text: true)),
            ]),
            const SizedBox(height: 8),
            Row(children: [
              Expanded(child: _field(r.o1, 'MS 1')),
              const SizedBox(width: 8),
              Expanded(child: _field(r.ox, 'MS 0')),
              const SizedBox(width: 8),
              Expanded(child: _field(r.o2, 'MS 2')),
            ]),
            if (p != null) ...[
              for (var k = 0; k < 3; k++) _bar(labels[k], p[k], pk.contains(k)),
              const SizedBox(height: 8),
              Chip(label: Text(tip)),
            ],
          ],
        ),
      ),
    );
  }
}
