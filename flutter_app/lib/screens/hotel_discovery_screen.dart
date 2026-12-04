import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../core/api_service.dart';
import '../core/travel_theme.dart';

// CERITA Lesson 04.1: REAL mapped accommodation inside the application.
// OSM is a third-party map data source, NOT hotel inventory or a booking provider.
// No invented prices, room availability or reservations.
class HotelDiscoveryScreen extends StatefulWidget {
  final String? initialState;
  final String? initialLocality;
  final String? initialDestinationSlug;
  final num? tripBudget;
  const HotelDiscoveryScreen({super.key, this.initialState, this.initialLocality,
    this.initialDestinationSlug, this.tripBudget});
  @override
  State<HotelDiscoveryScreen> createState() => _HotelDiscoveryScreenState();
}

class _HotelDiscoveryScreenState extends State<HotelDiscoveryScreen> {
  static const mint = Color(0xFF57E7D0);
  static const gold = Color(0xFFFFD270);
  static const surface = Color(0xFF102D3F);
  List<Map<String, dynamic>> places = [];
  List<Map<String, dynamic>> hotels = [];
  String? state;
  String? slug;
  String? error;
  bool loadingPlaces = true;
  bool searching = false;
  bool searched = false;
  int adults = 2;
  int rooms = 1;
  DateTime? checkIn;
  DateTime? checkOut;
  String sourceNote = '';
  int searchRadius = 0;

  @override
  void initState() {
    super.initState();
    _loadPlaces();
  }

  Future<void> _loadPlaces() async {
    try {
      final result = await ApiService.instance.destinationList();
      final all = (result['destinations'] as List)
          .map((x) => Map<String, dynamic>.from(x as Map)).toList();
      all.sort((a, b) => (a['title'] ?? '').toString()
          .compareTo((b['title'] ?? '').toString()));
      if (!mounted) return;
      final states = all.map((p) => p['state'].toString()).toSet();
      String? initial = states.contains(widget.initialState)
          ? widget.initialState : null;
      if (initial == null && widget.initialDestinationSlug != null) {
        for (final p in all) {
          if (p['slug'] == widget.initialDestinationSlug) {
            initial = p['state'].toString();
            break;
          }
        }
      }
      String? selectedSlug;
      for (final p in all) {
        if (widget.initialDestinationSlug == p['slug']) {
          selectedSlug = p['slug'].toString();
          break;
        }
      }
      if (selectedSlug == null && initial != null) {
        for (final p in all) {
          final locality = (p['locality'] ?? '').toString().toLowerCase();
          final district = (p['district_name'] ?? '').toString().toLowerCase();
          final target = (widget.initialLocality ?? '').toLowerCase();
          if (p['state'] == initial && target.isNotEmpty &&
              (locality.contains(target) || district.contains(target))) {
            selectedSlug = p['slug'].toString();
            break;
          }
        }
      }
      setState(() {
        places = all;
        state = initial;
        slug = selectedSlug;
        loadingPlaces = false;
      });
    } catch (e) {
      if (mounted) setState(() {
        loadingPlaces = false;
        error = e.toString();
      });
    }
  }

  Future<void> _search() async {
    if (slug == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Choose a destination first.')));
      return;
    }
    setState(() { searching = true; error = null; searched = false; hotels = []; });
    try {
      final result = await ApiService.instance.hotelsNearDestination(slug!);
      if (!mounted) return;
      setState(() {
        hotels = (result['hotels'] as List)
            .map((v) => Map<String, dynamic>.from(v as Map)).toList();
        searchRadius = int.tryParse('${result['radius_km']}') ?? 0;
        sourceNote = (result['warning'] ?? result['notice'] ?? '').toString();
        searched = true;
      });
    } catch (e) {
      if (mounted) setState(() { error = e.toString(); searched = true; });
    } finally {
      if (mounted) setState(() => searching = false);
    }
  }

  Future<void> _pickDate(bool arrival) async {
    final today = DateUtils.dateOnly(DateTime.now());
    final min = arrival ? today : (checkIn?.add(const Duration(days: 1)) ?? today);
    final date = await showDatePicker(
      context: context, firstDate: min,
      lastDate: today.add(const Duration(days: 730)),
      initialDate: min,
    );
    if (date == null || !mounted) return;
    setState(() {
      if (arrival) {
        checkIn = date;
        if (checkOut != null && !checkOut!.isAfter(date)) checkOut = null;
      } else { checkOut = date; }
    });
  }

  Widget _block(String title, Widget child) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(title, style: const TextStyle(color: mint, fontSize: 11,
        fontWeight: FontWeight.w900, letterSpacing: 1.4)),
      const SizedBox(height: 10), child,
    ],
  );

  Widget _pill(String text) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
    decoration: BoxDecoration(borderRadius: BorderRadius.circular(18),
      color: const Color(0xFF153E4D), border: Border.all(color: Colors.white24)),
    child: Text(text, style: const TextStyle(fontSize: 12)),
  );

  String _formatDate(DateTime? d) => d == null ? 'Choose date'
      : '${d.day}/${d.month}/${d.year}';

  Widget _guestButton(String title, int count, VoidCallback less, VoidCallback more) =>
    Container(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(color: surface, borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white24)),
      child: Row(children: [Expanded(child: Text(title)),
        IconButton(onPressed: less, icon: const Icon(Icons.remove_circle_outline)),
        Text('$count', style: const TextStyle(fontWeight: FontWeight.bold)),
        IconButton(onPressed: more, icon: const Icon(Icons.add_circle_outline)),
      ]));

  Widget _hotelCard(Map<String, dynamic> h) {
    final name = (h['name'] ?? 'Unnamed property').toString();
    final type = (h['accommodation_type'] ?? 'lodging').toString()
        .replaceAll('_', ' ');
    final distance = num.tryParse('${h['distance_km']}') ?? 0;
    return Card(color: surface, elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(19),
        side: const BorderSide(color: Color(0xFF315168))),
      child: InkWell(
        borderRadius: BorderRadius.circular(19),
        onTap: () => _showHotel(h),
        child: Padding(padding: const EdgeInsets.all(15),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Container(height: 88, width: double.infinity,
              decoration: BoxDecoration(borderRadius: BorderRadius.circular(13),
                gradient: const LinearGradient(colors: [Color(0xFF2F797C), Color(0xFF0C304B)])),
              child: const Icon(Icons.hotel_rounded, color: gold, size: 37)),
            const SizedBox(height: 11),
            Text(name, maxLines: 2, overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900)),
            const SizedBox(height: 6),
            Text(type.toUpperCase(), style: const TextStyle(color: mint, fontSize: 10,
              letterSpacing: 1.1, fontWeight: FontWeight.w800)),
            const SizedBox(height: 7),
            Text((h['address'] ?? '').toString().isNotEmpty
                  ? h['address'].toString() : 'Address not supplied in map data',
              maxLines: 2, overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: Color(0xFFB0C5CE), fontSize: 12)),
            const Spacer(),
            Row(children: [const Icon(Icons.near_me_outlined, color: gold, size: 16),
              const SizedBox(width: 5),
              Expanded(child: Text('${distance.toStringAsFixed(1)} km (straight line)',
                style: const TextStyle(fontSize: 11))),
              const Icon(Icons.chevron_right_rounded, color: mint),
            ]),
          ])),
      ),
    );
  }

  Future<void> _showHotel(Map<String, dynamic> h) async {
    if (!mounted) return;
    await showModalBottomSheet<void>(context: context, isScrollControlled: true,
      backgroundColor: const Color(0xFF0C2637),
      builder: (sheetContext) => SafeArea(child: Padding(
        padding: const EdgeInsets.all(23),
        child: Column(mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('CERITA / STAY NOTES', style: TextStyle(color: gold,
            letterSpacing: 1.2, fontWeight: FontWeight.w800)),
          const SizedBox(height: 10),
          Text((h['name'] ?? '').toString(), style: const TextStyle(
            fontSize: 24, fontWeight: FontWeight.w900)),
          const SizedBox(height: 13),
          Text('Type: ${(h['accommodation_type'] ?? '').toString().replaceAll('_', ' ')}'),
          const SizedBox(height: 8),
          Text('Address: ${(h['address'] ?? '').toString().isEmpty ? 'Not recorded' : h['address']}'),
          if ((h['phone'] ?? '').toString().isNotEmpty) ...[
            const SizedBox(height: 8), Text('Phone: ${h['phone']}')],
          const SizedBox(height: 12),
          const Text('Room rates, availability and booking are not verified or connected. '
            'This is a mapped accommodation listing, not a reservation.',
            style: TextStyle(color: Color(0xFFC4CED5), height: 1.5)),
          const SizedBox(height: 15),
          OutlinedButton.icon(onPressed: () async {
              final u = Uri.tryParse((h['source_url'] ?? '').toString());
              if (u != null) await launchUrl(u, mode: LaunchMode.externalApplication);
            }, icon: const Icon(Icons.source_outlined),
            label: const Text('View map-data source')),
        ])),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final states = places.map((p) => p['state'].toString()).toSet().toList()..sort();
    final destinations = places.where((p) => p['state'] == state).toList();
    return Scaffold(
      backgroundColor: TravelColors.background,
      appBar: AppBar(backgroundColor: TravelColors.background2,
        title: const Text('CERITA · Find your stay')),
      body: ListView(padding: const EdgeInsets.fromLTRB(16, 20, 16, 55),
        children: [Center(child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1150),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Container(padding: const EdgeInsets.all(25),
              decoration: BoxDecoration(borderRadius: BorderRadius.circular(24),
                gradient: const LinearGradient(colors: [Color(0xFF185360), Color(0xFF0C293B)])),
              child: const Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('THE STAY CHAPTER', style: TextStyle(color: gold,
                  fontSize: 11, fontWeight: FontWeight.w900, letterSpacing: 1.6)),
                SizedBox(height: 9),
                Text('Stay close to your next story', style: TextStyle(
                  fontSize: 28, fontWeight: FontWeight.w900)),
                SizedBox(height: 9),
                Text('Find mapped hotels and guesthouses near Malaysian destinations '
                  'without leaving CERITA.', style: TextStyle(color: Color(0xFFC8DFE5))),
              ])),
            const SizedBox(height: 20),
            _block('STATE / FEDERAL TERRITORY',
              loadingPlaces ? const LinearProgressIndicator() : DropdownButtonFormField<String>(
                key: ValueKey('state-$state'), initialValue: states.contains(state) ? state : null,
                isExpanded: true,
                hint: const Text('Choose a state'),
                items: states.map((s) => DropdownMenuItem(value: s, child: Text(s))).toList(),
                onChanged: (value) => setState(() {
                  state = value; slug = null; hotels = []; searched = false; error = null;
                }),
              )),
            const SizedBox(height: 16),
            _block('DESTINATION / NEARBY ATTRACTION',
              DropdownButtonFormField<String>(
                key: ValueKey('place-$state-$slug'),
                initialValue: destinations.any((p) => p['slug'] == slug) ? slug : null,
                isExpanded: true,
                hint: const Text('Choose a destination'),
                items: destinations.map((p) => DropdownMenuItem(
                  value: p['slug'].toString(),
                  child: Text(p['title'].toString(), overflow: TextOverflow.ellipsis))).toList(),
                onChanged: (value) => setState(() {
                  slug = value; hotels = []; searched = false; error = null;
                }),
              )),
            if (widget.tripBudget != null) ...[
              const SizedBox(height: 12),
              _pill('Your registered total trip budget: RM ${widget.tripBudget!.round()}'),
            ],
            const SizedBox(height: 18),
            const Text('FUTURE RESERVATION DETAILS', style: TextStyle(
              color: gold, fontSize: 11, letterSpacing: 1.4, fontWeight: FontWeight.w900)),
            const SizedBox(height: 7),
            const Text('Dates and guests are for trip planning only. '
              'They do not filter live hotel availability.',
              style: TextStyle(color: Color(0xFFB6C7D0), fontSize: 12)),
            const SizedBox(height: 12),
            Wrap(spacing: 10, runSpacing: 10, children: [
              OutlinedButton.icon(onPressed: () => _pickDate(true),
                icon: const Icon(Icons.calendar_month_outlined),
                label: Text('Check-in: ${_formatDate(checkIn)}')),
              OutlinedButton.icon(onPressed: () => _pickDate(false),
                icon: const Icon(Icons.calendar_month_outlined),
                label: Text('Check-out: ${_formatDate(checkOut)}')),
            ]),
            const SizedBox(height: 14),
            LayoutBuilder(builder: (_, limits) {
              final two = limits.maxWidth > 600;
              final parts = [
                _guestButton('Adults', adults,
                  () => setState(() { if (adults > 1) adults--; }),
                  () => setState(() { if (adults < 8) adults++; })),
                _guestButton('Rooms', rooms,
                  () => setState(() { if (rooms > 1) rooms--; }),
                  () => setState(() { if (rooms < 4) rooms++; })),
              ];
              return two ? Row(children: [Expanded(child: parts[0]),
                const SizedBox(width: 12), Expanded(child: parts[1])])
                : Column(children: [parts[0], const SizedBox(height: 8), parts[1]]);
            }),
            const SizedBox(height: 18),
            FilledButton.icon(onPressed: searching || loadingPlaces || slug == null ? null : _search,
              icon: const Icon(Icons.search_rounded),
              label: Text(searching ? 'Finding real mapped stays...' : 'Find nearby stays'),
              style: FilledButton.styleFrom(backgroundColor: mint,
                foregroundColor: const Color(0xFF062535),
                padding: const EdgeInsets.symmetric(vertical: 19))),
            if (searching) ...[const SizedBox(height: 14),
              const LinearProgressIndicator(color: mint),
              const Text('Checking map records. This may take a little time.',
                style: TextStyle(fontSize: 11, color: Color(0xFFB6C7D0)))],
            if (error != null) ...[
              const SizedBox(height: 16), Text(error!,
                style: const TextStyle(color: Color(0xFFFFAEA6)))],
            if (searched && error == null) ...[
              const SizedBox(height: 26),
              Text('Accommodation options',
                style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 21)),
              const SizedBox(height: 7),
              Text(searchRadius > 0 ? 'Search area: up to $searchRadius km from an approximate destination centre.' : '',
                style: const TextStyle(color: Color(0xFFB4C7D0), fontSize: 12)),
              const SizedBox(height: 14),
              if (hotels.isEmpty) const Padding(padding: EdgeInsets.all(24),
                child: Text('No named mapped accommodation was returned. '
                  'Some remote areas have fewer properties. We will not invent listings.')),
              LayoutBuilder(builder: (_, layout) {
                final cols = layout.maxWidth >= 900 ? 3 : layout.maxWidth >= 530 ? 2 : 1;
                return GridView.builder(shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: cols, mainAxisExtent: 270,
                    crossAxisSpacing: 11, mainAxisSpacing: 11),
                  itemCount: hotels.length,
                  itemBuilder: (_, i) => _hotelCard(hotels[i]));
              }),
              const SizedBox(height: 12),
              const Text('Source: © OpenStreetMap contributors · ODbL. '
                'Accommodation listings are community mapped; operating status, '
                'prices and rooms are not verified. No hotel booking is made.',
                style: TextStyle(color: Color(0xFFA4B8C3), fontSize: 11, height: 1.5)),
              TextButton(onPressed: () => launchUrl(Uri.parse('https://www.openstreetmap.org/copyright')),
                child: const Text('OpenStreetMap licence and attribution')),
            ],
          ]),
        ))],
      ),
    );
  }
}
