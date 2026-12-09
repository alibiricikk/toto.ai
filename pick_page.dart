import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'api_service.dart';
import 'models.dart';

const leagues = {
  203: 'Super Lig',
  204: 'TFF 1. Lig',
  39: 'Premier League',
  140: 'La Liga',
  135: 'Serie A',
  78: 'Bundesliga',
  61: 'Ligue 1',
  2: 'Sampiyonlar Ligi',
};

class PickPage extends StatefulWidget {
  final ApiService api;
  final int season;
  final List<Fixture> selected;
  const PickPage(
      {super.key,
      required this.api,
      required this.season,
      required this.selected});

  @override
  State<PickPage> createState() => _PickPageState();
}

class _PickPageState extends State<PickPage> {
  final Map<int, Fixture> chosen = {};
  List<Fixture> available = [];
  int league = 203;
  bool loading = false;
  String? error;

  @override
  void initState() {
    super.initState();
    for (final f in widget.selected) {
      chosen[f.id] = f;
    }
    _load();
  }

  Future<void> _load() async {
    setState(() {
      loading = true;
      error = null;
    });
    try {
      available = await widget.api.upcoming(league, widget.season);
    } catch (e) {
      error = e.toString();
    }
    if (mounted) setState(() => loading = false);
  }

  @override
  Widget build(BuildContext context) {
    final fmt = DateFormat('dd.MM HH:mm');
    return Scaffold(
      appBar: AppBar(
        title: Text('Mac sec (${chosen.length}/15)'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, chosen.values.toList()),
            child: const Text('Kaydet'),
          ),
        ],
      ),
      body: Column(
        children: [
          SizedBox(
            height: 52,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 8),
              children: leagues.entries
                  .map((e) => Padding(
                        padding: const EdgeInsets.all(4),
                        child: ChoiceChip(
                          label: Text(e.value),
                          selected: league == e.key,
                          onSelected: (_) {
                            league = e.key;
                            _load();
                          },
                        ),
                      ))
                  .toList(),
            ),
          ),
          if (loading) const LinearProgressIndicator(),
          if (error != null)
            Padding(
                padding: const EdgeInsets.all(12),
                child: Text(error!, style: const TextStyle(color: Colors.red))),
          Expanded(
            child: ListView(
              children: available
                  .map((f) => CheckboxListTile(
                        value: chosen.containsKey(f.id),
                        title: Text('${f.home} - ${f.away}'),
                        subtitle: Text('${f.league} • ${fmt.format(f.date)}'),
                        onChanged: (v) => setState(() {
                          if (v == true && chosen.length < 15) {
                            chosen[f.id] = f;
                          } else {
                            chosen.remove(f.id);
                          }
                        }),
                      ))
                  .toList(),
            ),
          ),
        ],
      ),
    );
  }
}
