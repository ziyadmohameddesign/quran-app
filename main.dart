// pubspec: flutter pub add http just_audio
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:just_audio/just_audio.dart';

void main() => runApp(MaterialApp(
      title: 'القرآن الكريم',
      theme: ThemeData(colorSchemeSeed: Colors.green),
      builder: (_, child) =>
          Directionality(textDirection: TextDirection.rtl, child: child!),
      home: const SurahList(),
    ));

Future<Map<String, dynamic>> getJson(String url) async {
  final r = await http.get(Uri.parse(url));
  if (r.statusCode != 200) throw Exception('HTTP ${r.statusCode}');
  return jsonDecode(utf8.decode(r.bodyBytes));
}

Widget loader<T>(Future<T> future, Widget Function(T) build) => FutureBuilder<T>(
      future: future,
      builder: (_, s) {
        if (s.hasError) {
          return const Center(child: Text('تأكد من الإنترنت وحاول تاني'));
        }
        if (!s.hasData) return const Center(child: CircularProgressIndicator());
        return build(s.data as T);
      },
    );

class SurahList extends StatefulWidget {
  const SurahList({super.key});
  @override
  State<SurahList> createState() => _SurahListState();
}

class _SurahListState extends State<SurahList> {
  final data = getJson('https://mp3quran.net/api/v3/suwar?language=ar');

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('القرآن الكريم')),
        body: loader<Map<String, dynamic>>(data, (d) {
          final list = d['suwar'] as List;
          return ListView.builder(
            itemCount: list.length,
            itemBuilder: (context, i) => ListTile(
              leading: CircleAvatar(child: Text('${list[i]['id']}')),
              title: Text(list[i]['name']),
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => SurahPage(list[i]['id'], list[i]['name']),
                ),
              ),
            ),
          );
        }),
      );
}

class SurahPage extends StatefulWidget {
  final int id;
  final String name;
  const SurahPage(this.id, this.name, {super.key});
  @override
  State<SurahPage> createState() => _SurahPageState();
}

class _SurahPageState extends State<SurahPage> {
  final player = AudioPlayer();
  late final text = getJson(
      'https://api.alquran.cloud/v1/surah/${widget.id}/quran-uthmani');
  late final reciters =
      getJson('https://mp3quran.net/api/v3/reciters?language=ar');
  String? url;

  Future<void> play(String newUrl) async {
    setState(() => url = newUrl);
    try {
      await player.setUrl(newUrl);
      player.play();
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('تعذر تشغيل الصوت')));
    }
  }

  @override
  void dispose() {
    player.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(widget.name)),
        body: loader<Map<String, dynamic>>(text, (d) {
          final ayahs = d['data']['ayahs'] as List;
          return SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Text(
              ayahs
                  .map((a) => '${a['text']} ﴿${a['numberInSurah']}﴾')
                  .join(' '),
              textAlign: TextAlign.justify,
              style: const TextStyle(fontSize: 24, height: 2.2),
            ),
          );
        }),
        bottomNavigationBar: SafeArea(
          child: SizedBox(
            height: 72,
            child: loader<Map<String, dynamic>>(reciters, (d) {
              // only reciters who recorded this surah
              final items = <DropdownMenuItem<String>>[];
              final seen = <String>{};
              for (final r in d['reciters']) {
                for (final m in r['moshaf']) {
                  final has = (m['surah_list'] as String)
                      .split(',')
                      .contains('${widget.id}');
                  final u =
                      '${m['server']}${'${widget.id}'.padLeft(3, '0')}.mp3';
                  if (has && seen.add(u)) {
                    items.add(DropdownMenuItem(
                      value: u,
                      child: Text('${r['name']} - ${m['name']}',
                          overflow: TextOverflow.ellipsis),
                    ));
                  }
                }
              }
              return Row(children: [
                const SizedBox(width: 12),
                Expanded(
                  child: DropdownButton<String>(
                    isExpanded: true,
                    hint: const Text('اختار الشيخ'),
                    value: url,
                    items: items,
                    onChanged: (v) => play(v!),
                  ),
                ),
                StreamBuilder<bool>(
                  stream: player.playingStream,
                  builder: (_, s) => IconButton(
                    iconSize: 40,
                    icon: Icon(s.data == true ? Icons.pause : Icons.play_arrow),
                    onPressed: url == null
                        ? null
                        : () => s.data == true ? player.pause() : player.play(),
                  ),
                ),
              ]);
            }),
          ),
        ),
      );
}
