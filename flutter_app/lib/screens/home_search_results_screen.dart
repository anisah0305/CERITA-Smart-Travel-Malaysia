
import 'package:flutter/material.dart';
import '../core/api_service.dart';
import '../core/travel_theme.dart';
import 'explore_malaysia_screen.dart';
import 'hotel_discovery_screen.dart';

class HomeSearchResultsScreen extends StatefulWidget {
  final String initialQuery;
  final num? tripBudget;

  const HomeSearchResultsScreen({
    super.key,
    required this.initialQuery,
    this.tripBudget,
  });

  @override
  State<HomeSearchResultsScreen> createState() =>
      _HomeSearchResultsScreenState();
}

class _HomeSearchResultsScreenState
    extends State<HomeSearchResultsScreen> {
  late final TextEditingController _controller;
  late final Future<Map<String, dynamic>> _future;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(
      text: widget.initialQuery,
    );
    _future = ApiService.instance.destinationList();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  String field(Map<String, dynamic> item, String key) {
    return (item[key] ?? '').toString().trim();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: TravelColors.background,
      appBar: AppBar(
        title: const Text('Search Malaysia'),
        backgroundColor: TravelColors.background2,
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: TextField(
              controller: _controller,
              style: const TextStyle(color: Colors.white),
              decoration: InputDecoration(
                hintText: 'Search destinations...',
                prefixIcon: const Icon(Icons.search),
                filled: true,
                fillColor: TravelColors.field,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
              onChanged: (_) => setState(() {}),
            ),
          ),

          Expanded(
            child: FutureBuilder<Map<String, dynamic>>(
              future: _future,
              builder: (context, snapshot) {
                if (snapshot.connectionState !=
                    ConnectionState.done) {
                  return const Center(
                    child: CircularProgressIndicator(),
                  );
                }

                if (snapshot.hasError) {
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Text(
                        'Unable to load destinations:\n'
                        '${snapshot.error}',
                        textAlign: TextAlign.center,
                      ),
                    ),
                  );
                }

                final raw =
                    snapshot.data?['destinations'];

                if (raw is! List) {
                  return const Center(
                    child: Text(
                      'Destination data is unavailable.',
                    ),
                  );
                }

                final query =
                    _controller.text.trim().toLowerCase();

                final results = raw
                    .whereType<Map>()
                    .map((item) =>
                        Map<String, dynamic>.from(item))
                    .where((item) {
                      final searchable = [
                        field(item, 'title'),
                        field(item, 'name'),
                        field(item, 'state'),
                        field(item, 'locality'),
                        field(item, 'district_name'),
                        field(item, 'category'),
                        field(item, 'description'),
                      ].join(' ').toLowerCase();

                      return query.isEmpty ||
                          searchable.contains(query);
                    })
                    .toList();

                if (results.isEmpty) {
                  return const Center(
                    child: Text(
                      'No matching destinations found.',
                    ),
                  );
                }

                return ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: results.length,
                  itemBuilder: (context, index) {
                    final place = results[index];

                    final title =
                        field(place, 'title').isNotEmpty
                            ? field(place, 'title')
                            : field(place, 'name');

                    final state = field(place, 'state');
                    final slug = field(place, 'slug');

                    return Card(
                      color: TravelColors.card,
                      margin: const EdgeInsets.only(
                        bottom: 12,
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment:
                              CrossAxisAlignment.start,
                          children: [
                            Text(
                              title,
                              style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                                color: Colors.white,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              state,
                              style: const TextStyle(
                                color: TravelColors.muted,
                              ),
                            ),
                            const SizedBox(height: 10),

                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                OutlinedButton(
                                  onPressed: slug.isEmpty
                                      ? null
                                      : () {
                                          Navigator.push(
                                            context,
                                            MaterialPageRoute<void>(
                                              builder: (_) =>
                                                  DestinationDetailsScreen(
                                                slug: slug,
                                              ),
                                            ),
                                          );
                                        },
                                  child: const Text(
                                    'View Details',
                                  ),
                                ),

                                FilledButton(
                                  onPressed: () {
                                    Navigator.push(
                                      context,
                                      MaterialPageRoute<void>(
                                        builder: (_) =>
                                            HotelDiscoveryScreen(
                                          initialState:
                                              state.isEmpty
                                                  ? null
                                                  : state,
                                          initialDestinationSlug:
                                              slug.isEmpty
                                                  ? null
                                                  : slug,
                                          tripBudget:
                                              widget.tripBudget,
                                        ),
                                      ),
                                    );
                                  },
                                  child: const Text(
                                    'Find Hotels',
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
