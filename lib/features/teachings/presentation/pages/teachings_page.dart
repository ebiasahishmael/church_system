import 'package:flutter/material.dart';
import '../../data/sermons_service.dart';
import '../../../../shared/widgets/sermon_card.dart';

class TeachingsPage extends StatefulWidget {
  const TeachingsPage({super.key});
  @override
  State<TeachingsPage> createState() => _TeachingsPageState();
}

class _TeachingsPageState extends State<TeachingsPage> {
  final _search = TextEditingController();
  late Future<Map<String, dynamic>> _future;
  int _page = 0;
  String _query = '';
  bool _searching = false;
  @override
  void initState() {
    super.initState();
    _reload();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _reload() {
    _future = SermonsService.load(search: _query, offset: _page * 25);
  }

  void _apply() {
    setState(() {
      _page = 0;
      _query = _search.text.trim();
      _reload();
    });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Sermons & Teachings', style: TextStyle(fontSize: 18)),
      actions: [
        IconButton(
          tooltip: 'Search teachings',
          icon: const Icon(Icons.search),
          onPressed: () => setState(() => _searching = !_searching),
        ),
      ],
    ),
    body: Column(
      children: [
        if (_searching)
          Padding(
            padding: const EdgeInsets.all(16),
            child: TextField(
              controller: _search,
              textInputAction: TextInputAction.search,
              onSubmitted: (_) => _apply(),
              decoration: InputDecoration(
                hintText: 'Search title, description or date',
                suffixIcon: IconButton(
                  onPressed: _apply,
                  icon: const Icon(Icons.search),
                ),
              ),
            ),
          ),
        Expanded(
          child: FutureBuilder<Map<String, dynamic>>(
            future: _future,
            builder: (context, snapshot) {
              if (!snapshot.hasData) {
                return Center(
                  child: snapshot.hasError
                      ? TextButton(
                          onPressed: () => setState(_reload),
                          child: const Text('Could not load sermons. Retry'),
                        )
                      : const CircularProgressIndicator(),
                );
              }
              final rows = List<Map<String, dynamic>>.from(
                snapshot.data!['rows'] as List,
              );
              final total = (snapshot.data!['total'] as num).toInt();
              return ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  if (rows.isEmpty)
                    const Padding(
                      padding: EdgeInsets.all(32),
                      child: Text('No sermons found.'),
                    ),
                  for (final row in rows)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 14),
                      child: SizedBox(
                        height: 190,
                        child: SermonCard(sermon: row),
                      ),
                    ),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      IconButton(
                        onPressed: _page == 0
                            ? null
                            : () => setState(() {
                                _page--;
                                _reload();
                              }),
                        icon: const Icon(Icons.chevron_left),
                      ),
                      Text('Page ${_page + 1}'),
                      IconButton(
                        onPressed: (_page + 1) * 25 >= total
                            ? null
                            : () => setState(() {
                                _page++;
                                _reload();
                              }),
                        icon: const Icon(Icons.chevron_right),
                      ),
                    ],
                  ),
                ],
              );
            },
          ),
        ),
      ],
    ),
  );
}
