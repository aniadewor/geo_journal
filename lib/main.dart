import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:geolocator/geolocator.dart';
import 'package:intl/intl.dart';

// ===== API CONFIG =====
const String apiBase = 'http://localhost:3000/entries';

// ===== API CALLS =====
Future<List<Map<String, dynamic>>> fetchRawEntries() async {
  final res = await http.get(Uri.parse(apiBase)).timeout(const Duration(seconds: 8));
  if (res.statusCode != 200) throw Exception("Serwer API nieosiągalny (${res.statusCode})");
  return List<Map<String, dynamic>>.from(jsonDecode(res.body));
}

Future<void> saveEntryToApi(Map<String, dynamic> entry) async {
  final res = await http
      .post(
        Uri.parse(apiBase),
        headers: {"Content-Type": "application/json"},
        body: jsonEncode(entry),
      )
      .timeout(const Duration(seconds: 8));

  if (res.statusCode != 201 && res.statusCode != 200) {
    throw Exception("Błąd zapisu do API (${res.statusCode})");
  }
}

// ===== MODEL =====
class JournalEntry {
  final int? id;
  final String title;
  final String description;
  final String createdAt;
  final double? lat;
  final double? lng;

  JournalEntry({
    this.id,
    required this.title,
    required this.description,
    required this.createdAt,
    this.lat,
    this.lng,
  });

  factory JournalEntry.fromJson(Map<String, dynamic> json) => JournalEntry(
        id: json['id'] as int?,
        title: json['title'] as String? ?? '',
        description: json['description'] as String? ?? '',
        createdAt: json['createdAt'] as String? ?? '',
        lat: (json['lat'] as num?)?.toDouble(),
        lng: (json['lng'] as num?)?.toDouble(),
      );

  Map<String, dynamic> toJson() => {
        'title': title,
        'description': description,
        'createdAt': createdAt,
        'lat': lat,
        'lng': lng,
      };
}

// ===== MAIN APP =====
void main() {
  runApp(const GeoJournalApp());
}

class GeoJournalApp extends StatefulWidget {
  const GeoJournalApp({super.key});
  @override State<GeoJournalApp> createState() => _GeoJournalAppState();
}

class _GeoJournalAppState extends State<GeoJournalApp> {
  ThemeMode themeMode = ThemeMode.system;

  void setTheme(ThemeMode mode) {
    setState(() => themeMode = mode);
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Geo Journal',
      theme: ThemeData(useMaterial3: true),
      darkTheme: ThemeData(useMaterial3: true, brightness: Brightness.dark),
      themeMode: themeMode,
      routes: {
        '/': (_) => const EntriesListScreen(),
        '/add': (_) => const AddEntryScreen(),
        '/settings': (_) => SettingsScreen(onThemeChanged: setTheme, current: themeMode),
      },
    );
  }
}

// ===== SCREEN 1: LISTA =====
class EntriesListScreen extends StatefulWidget {
  const EntriesListScreen({super.key});
  @override State<EntriesListScreen> createState() => _EntriesListScreenState();
}

class _EntriesListScreenState extends State<EntriesListScreen> {
  late Future<List<Map<String, dynamic>>> future;

  @override
  void initState() {
    super.initState();
    future = fetchRawEntries();
  }

  void reload() {
    setState(() {
      future = fetchRawEntries();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Geo Journal'),
        actions: [
          IconButton(
            onPressed: () => Navigator.pushNamed(context, '/settings'),
            icon: const Icon(Icons.settings),
          )
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => Navigator.pushNamed(context, '/add').then((v) {
          if (v == true) reload();
        }),
        child: const Icon(Icons.add),
      ),
      body: FutureBuilder<List<Map<String, dynamic>>>(
        future: future,
        builder: (_, snap) {
          if (snap.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snap.hasError) {
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.wifi_off, size: 40),
                  const SizedBox(height: 8),
                  Text('Błąd: ${snap.error}'),
                  const SizedBox(height: 8),
                  ElevatedButton(onPressed: reload, child: const Text('Ponów')),
                ],
              ),
            );
          }
          final entries = snap.data ?? [];
          if (entries.isEmpty) {
            return const Center(child: Text('Brak wpisów. Dodaj pierwszy!'));
          }
          return ListView.builder(
            itemCount: entries.length,
            itemBuilder: (_, i) {
              final e = entries[i];
              final date = DateTime.tryParse(e['createdAt'] ?? '') ?? DateTime.now();
              final df = DateFormat("yyyy-MM-dd HH:mm");
              final loc = (e['lat'] != null && e['lng'] != null)
                  ? "📍 ${e['lat']}, ${e['lng']}"
                  : "📍 brak GPS";
              return ListTile(
                title: Text(e['title'] ?? ''),
                subtitle: Text("${df.format(date)} • $loc"),
                trailing: const Icon(Icons.chevron_right),
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => EntryDetailScreen(entry: e)),
                  );
                },
              );
            },
          );
        },
      ),
    );
  }
}

// ===== SCREEN 2: SZCZEGÓŁY =====
class EntryDetailScreen extends StatelessWidget {
  final Map<String, dynamic> entry;
  const EntryDetailScreen({super.key, required this.entry});

  @override
  Widget build(BuildContext context) {
    final date = DateTime.tryParse(entry['createdAt'] ?? '') ?? DateTime.now();
    final df = DateFormat("yyyy-MM-dd HH:mm");
    return Scaffold(
      appBar: AppBar(title: const Text('Szczegóły wpisu')),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(entry['title'] ?? '', style: Theme.of(context).textTheme.headlineSmall),
          const SizedBox(height: 8),
          Text("🕒 ${df.format(date)}"),
          const SizedBox(height: 16),
          Text(entry['description'] ?? ''),
          const SizedBox(height: 16),
          const Divider(),
          Text(entry['lat'] != null ? '📍 GPS: ${entry['lat']}, ${entry['lng']}' : '📍 brak GPS'),
        ]),
      ),
    );
  }
}

// ===== SCREEN 3: DODAJ =====
class AddEntryScreen extends StatefulWidget {
  const AddEntryScreen({super.key});
  @override State<AddEntryScreen> createState() => _AddEntryState();
}

class _AddEntryState extends State<AddEntryScreen> {
  final title = TextEditingController();
  final desc = TextEditingController();
  double? lat, lng;
  bool loading = false;
  bool gpsLoading = false;

  Future<void> getGps() async {
    setState(() => gpsLoading = true);
    try {
      await Geolocator.requestPermission();
      final pos = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
        timeLimit: const Duration(seconds: 10),
      );
      setState(() {
        lat = pos.latitude;
        lng = pos.longitude;
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('GPS pobrany ponownie! ✅')));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Błąd GPS: $e')));
      }
    } finally {
      if (mounted) setState(() => gpsLoading = false);
    }
  }

  Future<void> save() async {
    final t = title.text.trim();
    final d = desc.text.trim();
    if (t.isEmpty || d.isEmpty) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Uzupełnij pola')));
      return;
    }
    setState(()=>loading=true);
    try {
      await saveEntryToApi({
        "title": t,
        "description": d,
        "createdAt": DateTime.now().toIso8601String(),
        "lat": lat,
        "lng": lng
      });
      if (!mounted) return;
      Navigator.pop(context, true);
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Wpis zapisany! 🎯')));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Błąd zapisu: $e')));
    } finally {
      if (mounted) setState(()=>loading=false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Dodaj wpis')),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: ListView(
          children: [
            TextField(controller: title, decoration: const InputDecoration(labelText: 'Tytuł')),
            const SizedBox(height: 12),
            TextField(controller: desc, decoration: const InputDecoration(labelText: 'Opis'), minLines: 3, maxLines: 5),
            const SizedBox(height: 16),
            Text('GPS: ${lat ?? "-"}, ${lng ?? "-"}'),
            ElevatedButton.icon(
              onPressed: gpsLoading ? null : getGps,
              icon: const Icon(Icons.my_location),
              label: Text(gpsLoading ? 'Pobieram GPS...' : 'Pobierz GPS'),
            ),
            const SizedBox(height: 20),
            ElevatedButton.icon(
              onPressed: loading ? null : save,
              icon: const Icon(Icons.save),
              label: Text(loading ? 'Zapisuję...' : 'Zapisz'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  void dispose() {
    title.dispose();
    desc.dispose();
    super.dispose();
  }
}

// ===== SCREEN 4: SETTINGS (opcjonalny) =====
class SettingsScreen extends StatelessWidget {
  final ThemeMode current;
  final void Function(ThemeMode) onThemeChanged;
  const SettingsScreen({super.key, required this.onThemeChanged, required this.current});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("Ustawienia")),
      body: Column(
        children: [
          RadioListTile(
            title: const Text("Motyw jasny"),
            value: ThemeMode.light,
            groupValue: current,
            onChanged: (v) => onThemeChanged(v!),
          ),
          RadioListTile(
            title: const Text("Motyw ciemny"),
            value: ThemeMode.dark,
            groupValue: current,
            onChanged: (v) => onThemeChanged(v!),
          ),
          RadioListTile(
            title: const Text("Systemowy"),
            value: ThemeMode.system,
            groupValue: current,
            onChanged: (v) => onThemeChanged(v!),
          ),
        ],
      ),
    );
  }
}
