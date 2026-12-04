import 'home_search_results_screen.dart';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../core/api_service.dart';
import 'explore_malaysia_screen.dart';
import '../core/travel_theme.dart';
import 'smart_trip_planner_screen.dart';
import 'hotel_discovery_screen.dart';
import '../widgets/travel_ui.dart';

/// Lesson 02: CERITA. Malaysia travel passport dashboard.
/// User details and preferences come from GET /api/me (MySQL-backed).
/// The destination catalogue is intentionally local demonstration data.
/// Bookings, AI itinerary generation and cloud-synced saved places are NOT
/// implemented yet.
class HomeDashboardScreen extends StatefulWidget {
  final String name;
  final Future<void> Function() onLogout;

  const HomeDashboardScreen({
    super.key,
    required this.name,
    required this.onLogout,
  });

  @override
  State<HomeDashboardScreen> createState() => _HomeDashboardScreenState();
}

class _Destination {
  final String id;
  final String title;
  final String state;
  final String category;
  final String description;
  final IconData icon;
  final Color accent;
  final List<String> tags;
  final String smallTip;

  const _Destination(this.id, this.title, this.state, this.category,
      this.description, this.icon, this.accent, this.tags, this.smallTip);
}

// Curated EXAMPLE places, not live prices, availability or AI-generated results.
// Tags match the six interest IDs stored by RegisterScreen in MySQL.
const _destinations = <_Destination>[
  _Destination('langkawi', 'Langkawi', 'Kedah', 'Beaches',
      'Discover sandy beaches, island views and peaceful sunset spots.',
      Icons.beach_access_rounded, Color(0xFF4CDCD7),
      ['beach', 'nature', 'photography', 'adventure'], 'Island escape'),
  _Destination('georgetown', 'George Town', 'Penang', 'Culture',
      'Walk through colourful heritage streets and find memorable local food.',
      Icons.account_balance_rounded, Color(0xFFFFCC7B),
      ['culture', 'food', 'photography'], 'Heritage & food'),
  _Destination('cameron', 'Cameron Highlands', 'Pahang', 'Nature',
      'Enjoy cool weather, sweeping green hills and tea garden scenery.',
      Icons.terrain_rounded, Color(0xFF7DE4B2),
      ['nature', 'photography', 'adventure'], 'Highland retreat'),
  _Destination('melaka', 'Melaka City', 'Melaka', 'Culture',
      'Explore historic lanes, museums and picturesque riverside walks.',
      Icons.museum_rounded, Color(0xFFFF9B8A),
      ['culture', 'food', 'photography'], 'History trail'),
  _Destination('kinabalu', 'Kota Kinabalu', 'Sabah', 'Adventure',
      'Experience Sabah’s beautiful landscapes, outdoor fun and island views.',
      Icons.hiking_rounded, Color(0xFF8BC6FF),
      ['adventure', 'nature', 'beach', 'photography'], 'Outdoor discovery'),
  _Destination('kuching', 'Kuching', 'Sarawak', 'Food',
      'Try Sarawak favourites and soak in the city’s welcoming waterfront.',
      Icons.ramen_dining_rounded, Color(0xFFFFB978),
      ['food', 'culture', 'photography'], 'Local flavours'),
  _Destination('kl', 'Kuala Lumpur', 'Kuala Lumpur', 'City',
      'Find iconic city views, diverse neighbourhoods and great places to eat.',
      Icons.location_city_rounded, Color(0xFFBAABFF),
      ['culture', 'food', 'photography'], 'City highlights'),
  _Destination('ipoh', 'Ipoh', 'Perak', 'Food',
      'Explore old-town lanes, local cafés and atmospheric limestone scenery.',
      Icons.restaurant_rounded, Color(0xFFEEC38F),
      ['food', 'culture', 'nature'], 'Weekend favourite'),
];

const _interestTitles = <String, String>{
  'nature': 'Nature', 'food': 'Food', 'culture': 'Culture',
  'beach': 'Beaches', 'adventure': 'Adventure',
  'photography': 'Photography',
};

const _interestIcons = <String, IconData>{
  'nature': Icons.forest_rounded, 'food': Icons.restaurant_rounded,
  'culture': Icons.temple_buddhist_rounded,
  'beach': Icons.beach_access_rounded,
  'adventure': Icons.hiking_rounded,
  'photography': Icons.camera_alt_rounded,
};

// Passport palette. No theme replacement or extra package is required.
const _passportPaper = Color(0xFFFFF4D8);
const _passportInk = Color(0xFF163346);
const _passportOrange = Color(0xFFFF9C70);
const _passportYellow = Color(0xFFFFD66D);
const _passportBlue = Color(0xFF63D5DF);

/// Draws real perforations instead of using a static image asset.
class _PerforationPainter extends CustomPainter {
  final Color color;
  const _PerforationPainter(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1.3
      ..style = PaintingStyle.stroke;
    var x = 0.0;
    while (x < size.width) {
      canvas.drawLine(Offset(x, 0),
          Offset(math.min(x + 5, size.width), 0), paint);
      x += 10;
    }
  }

  @override
  bool shouldRepaint(covariant _PerforationPainter old) => old.color != color;
}

// Decorative artwork drawn directly in Flutter so cards remain pretty offline.
class _TravelIllustration extends StatelessWidget {
  final _Destination place;
  final double height;
  final double radius;
  const _TravelIllustration(this.place, {required this.height, this.radius = 22});

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(radius),
    child: SizedBox(
      width: double.infinity,
      height: height,
      child: Stack(fit: StackFit.expand, children: [
        DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(
          begin: Alignment.topLeft, end: Alignment.bottomRight,
          colors: [place.accent.withOpacity(.55),
            const Color(0xFF124B62), const Color(0xFF071C33)],
        ))),
        CustomPaint(painter: _TravelArtPainter(place.category, place.accent)),
        Positioned(right: 13, top: 13,
          child: Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: const Color(0xCC061725),
              borderRadius: BorderRadius.circular(13),
              border: Border.all(color: Colors.white24),
            ),
            child: Icon(place.icon, color: place.accent, size: 25),
          ),
        ),
        Positioned(left: 14, bottom: 11, child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(color: const Color(0xAA071C28),
            borderRadius: BorderRadius.circular(30)),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.location_on_rounded, size: 12,
              color: TravelColors.mint),
            const SizedBox(width: 4),
            Text(place.state, style: const TextStyle(fontSize: 10,
              color: Colors.white, fontWeight: FontWeight.w700)),
          ]),
        )),
      ]),
    ),
  );
}

class _TravelArtPainter extends CustomPainter {
  final String category;
  final Color accent;
  const _TravelArtPainter(this.category, this.accent);

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final sunPaint = Paint()..color = const Color(0xBBFFF1C9);
    canvas.drawCircle(Offset(w * .26, h * .29), h * .15, sunPaint);
    final haze = Paint()..color = Colors.white.withOpacity(.11);
    canvas.drawOval(Rect.fromLTWH(w * .08, h * .58, w * .9, h * .13), haze);
    if (category == 'Beaches') {
      canvas.drawPath(Path()..moveTo(0, h*.68)
        ..quadraticBezierTo(w*.32,h*.55,w*.61,h*.69)
        ..quadraticBezierTo(w*.8,h*.75,w,h*.63)
        ..lineTo(w,h)..lineTo(0,h)..close(),
        Paint()..color = const Color(0xFF1A9CB4));
      canvas.drawPath(Path()..moveTo(0,h*.80)
        ..quadraticBezierTo(w*.4,h*.72,w,h*.85)
        ..lineTo(w,h)..lineTo(0,h)..close(),
        Paint()..color = const Color(0xFF9DD4BC));
      return;
    }
    final mountain = Path()..moveTo(0,h*.8)
      ..lineTo(w*.2,h*.50)..lineTo(w*.37,h*.71)
      ..lineTo(w*.62,h*.39)..lineTo(w,h*.77)
      ..lineTo(w,h)..lineTo(0,h)..close();
    canvas.drawPath(mountain, Paint()..color = const Color(0xFF19576A));
    final foreground = Path()..moveTo(0,h*.79)
      ..quadraticBezierTo(w*.3,h*.64,w*.52,h*.8)
      ..quadraticBezierTo(w*.72,h*.90,w,h*.71)
      ..lineTo(w,h)..lineTo(0,h)..close();
    canvas.drawPath(foreground, Paint()..color = const Color(0xFF06384A));
    if (category == 'City' || category == 'Culture' || category == 'Food') {
      final building = Paint()..color = const Color(0xBB092335);
      for (var i = 0; i < 9; i++) {
        final x = i * w/8.5;
        final height = h*(.12 + ((i*7)%5)*.044);
        canvas.drawRRect(RRect.fromRectAndRadius(
          Rect.fromLTWH(x,h*.77-height,w*.075,height+h*.23),
          const Radius.circular(2)),building);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _TravelArtPainter oldDelegate) =>
      oldDelegate.category != category || oldDelegate.accent != accent;
}

class _HomeDashboardScreenState extends State<HomeDashboardScreen>
    with SingleTickerProviderStateMixin {
  final TextEditingController _searchController = TextEditingController();
  final Set<String> _savedIds = <String>{};
  final math.Random _random = math.Random();

  int _tab = 0;
  String _category = 'All';
  String _mood = 'all';
  String _search = '';
  Map<String, dynamic> _user = <String, dynamic>{};
  Map<String, dynamic> _preferences = <String, dynamic>{};
  String? _loadError;
  bool _loading = true;
  late final PageController _postcardController;
  late final AnimationController _flightController;
  int _postcardIndex = 0;

  @override
  void initState() {
    super.initState();
    _postcardController = PageController(viewportFraction: .91);
    _flightController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2300),
    )..repeat(reverse: true);
    _loadProfile();
  }

  @override
  void dispose() {
    _searchController.dispose();
    _postcardController.dispose();
    _flightController.dispose();
    super.dispose();
  }

  Future<void> _loadProfile() async {
    setState(() {
      _loading = true;
      _loadError = null;
    });
    try {
      final result = await ApiService.instance.homeData();
      if (!mounted) return;
      setState(() {
        _user = result['user'] is Map
            ? Map<String, dynamic>.from(result['user'] as Map)
            : <String, dynamic>{};
        _preferences = result['preferences'] is Map
            ? Map<String, dynamic>.from(result['preferences'] as Map)
            : <String, dynamic>{};
      });
    } catch (error) {
      if (mounted) setState(() => _loadError = error.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  String get _name {
    final serverName = (_user['name'] ?? '').toString().trim();
    return serverName.isNotEmpty ? serverName : widget.name;
  }

  String get _firstName => _name.trim().split(RegExp(r'\s+')).first;

  List<String> get _interests {
    final raw = _preferences['interests'];
    if (raw == null) return <String>[];
    if (raw is List) {
      return raw.map((value) => value.toString().trim().toLowerCase())
          .where((value) => value.isNotEmpty).toList();
    }
    return raw.toString().split(',').map((value) => value.trim().toLowerCase())
        .where((value) => value.isNotEmpty).toList();
  }

  int? get _budget => num.tryParse(
      (_preferences['budget'] ?? '').toString())?.round();

  int? get _days => int.tryParse(
      (_preferences['duration_days'] ?? '').toString());

  bool get _hasPreferences => _interests.isNotEmpty;

  int _matchCount(_Destination destination) => destination.tags
      .where((tag) => _interests.contains(tag)).length;

  // Explainable interest matching, not AI and not cost/availability claims.
  List<_Destination> get _recommended {
    final items = _destinations.where((place) => _mood == 'all' ||
        place.tags.contains(_mood)).toList();
    if (items.isEmpty) return _destinations.toList();
    items.sort((a, b) {
      final matchOrder = _matchCount(b).compareTo(_matchCount(a));
      if (matchOrder != 0) return matchOrder;
      return _destinations.indexOf(a).compareTo(_destinations.indexOf(b));
    });
    return items;
  }

  _Destination get _featuredPlace => _recommended.isNotEmpty
      ? _recommended.first : _destinations.first;

  String _matchReason(_Destination place) {
    final overlap = place.tags.where((tag) => _interests.contains(tag)).toList();
    if (overlap.isEmpty) return place.smallTip;
    return 'For your ${overlap.map((tag) => _interestTitles[tag] ?? tag).take(2).join(' + ')} interest';
  }

  void _exploreMood(String mood) {
    final category = <String, String>{
      'beach': 'Beaches', 'nature': 'Nature', 'food': 'Food',
      'culture': 'Culture', 'adventure': 'Adventure',
    }[mood];
    setState(() {
      _category = category ?? 'All';
      _search = '';
      _searchController.clear();
      _tab = 1;
    });
  }

  List<_Destination> get _filteredPlaces => _destinations.where((place) {
    final categoryTag = <String, String>{
      'Nature': 'nature', 'Beaches': 'beach',
      'Culture': 'culture', 'Food': 'food', 'Adventure': 'adventure',
    }[_category];
    final matchingCategory = _category == 'All' ||
        place.category == _category ||
        (categoryTag != null && place.tags.contains(categoryTag));
    final text = '${place.title} ${place.state} ${place.category} '
        '${place.description}'.toLowerCase();
    return matchingCategory && text.contains(_search.trim().toLowerCase());
  }).toList();

  // Open the real MySQL-backed destination page from CERITA postcards.
  void _showDetails(_Destination place) {
    const catalogueSlugs = <String, String>{
      'langkawi': 'langkawi',
      'georgetown': 'george-town',
      'cameron': 'cameron-highlands',
      'melaka': 'dutch-square',
      'kinabalu': 'kota-kinabalu-waterfront',
      'kuching': 'kuching-waterfront',
      'kl': 'petronas-twin-towers',
      'ipoh': 'ipoh-old-town',
    };
    final slug = catalogueSlugs[place.id] ?? place.id;
    Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => DestinationDetailsScreen(slug: slug),
    ));
  }

  void _quickAdventure() {
    final choices = _recommended;
    if (choices.isEmpty) return;
    final place = choices[_random.nextInt(choices.length)];
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: TravelColors.background2,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Icon(Icons.auto_awesome_rounded,
            color: _passportYellow, size: 31),
          const SizedBox(height: 8),
          const Text('YOU UNLOCKED A POSTCARD!',
            style: TextStyle(color: _passportYellow,
              fontWeight: FontWeight.w900, letterSpacing: 1.4, fontSize: 12)),
          const SizedBox(height: 15),
          _TravelIllustration(place, height: 158),
          const SizedBox(height: 14),
          Text(place.title, textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w900)),
          const SizedBox(height: 5),
          Text('${place.state} • ${_matchReason(place)}',
            textAlign: TextAlign.center,
            style: const TextStyle(color: TravelColors.muted, fontSize: 12)),
          const SizedBox(height: 17),
          SizedBox(width: double.infinity, child: FilledButton.icon(
            onPressed: () {
              Navigator.of(sheetContext).pop();
              _showDetails(place);
            },
            icon: const Icon(Icons.visibility_rounded),
            label: const Text('Open this postcard'))),
          TextButton(onPressed: () {
            Navigator.of(sheetContext).pop();
            _quickAdventure();
          }, child: const Text('Surprise me again ↻')),
        ]),
      )),
    );
  }

  Widget _art(_Destination place, double height) =>
      _TravelIllustration(place, height: height);

  Widget _placeCard(_Destination place, {bool horizontal = false}) =>
    Material(
      color: TravelColors.card,
      borderRadius: BorderRadius.circular(23),
      child: InkWell(
        onTap: () => _showDetails(place),
        borderRadius: BorderRadius.circular(23),
        child: Container(
          width: horizontal ? 238 : null,
          padding: const EdgeInsets.all(11),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(23),
            border: Border.all(color: TravelColors.border.withOpacity(.8)),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Stack(children: [
                _art(place, horizontal ? 133 : 132),
                Positioned(right: 9, bottom: 8,
                  child: Semantics(label: _savedIds.contains(place.id)
                      ? 'Remove ${place.title} from saved' : 'Save ${place.title}',
                    child: InkWell(
                      onTap: () => setState(() {
                        if (!_savedIds.add(place.id)) _savedIds.remove(place.id);
                      }),
                      borderRadius: BorderRadius.circular(40),
                      child: Container(
                        padding: const EdgeInsets.all(8),
                        decoration: const BoxDecoration(color: Color(0xDE092739),
                          shape: BoxShape.circle),
                        child: Icon(_savedIds.contains(place.id)
                            ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                            size: 19,
                            color: _savedIds.contains(place.id)
                                ? TravelColors.coral : Colors.white),
                      ),
                    ),
                  ),
                ),
              ]),
              const SizedBox(height: 12),
              Row(children: [
                Expanded(child: Text(place.title, maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: TravelColors.white,
                    fontSize: 17, fontWeight: FontWeight.w900))),
                const Icon(Icons.arrow_outward_rounded,
                    color: TravelColors.mint, size: 19),
              ]),
              const SizedBox(height: 5),
              Text(_matchReason(place), maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: TravelColors.muted,
                  fontSize: 11, height: 1.4)),
            ],
          ),
        ),
      ),
    );

  Widget _sectionTitle(String label,
          {VoidCallback? seeAll, String? eyebrow}) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (eyebrow != null) ...[
            Text(eyebrow.toUpperCase(),
              style: const TextStyle(fontSize: 10, letterSpacing: 2.0,
                fontWeight: FontWeight.w800, color: TravelColors.mint)),
            const SizedBox(height: 6),
          ],
          Row(children: [
            Expanded(child: Text(label,
              style: const TextStyle(color: TravelColors.white,
                fontSize: 23, fontWeight: FontWeight.w900))),
            if (seeAll != null)
              TextButton.icon(onPressed: seeAll,
                label: const Text('See all'),
                icon: const Icon(Icons.arrow_forward_rounded, size: 17)),
          ]),
        ]),
      );

  // STORYBOOK HOME. All profile content below still comes from /api/me.
  Widget _home() => RefreshIndicator(
    color: TravelColors.mint,
    onRefresh: _loadProfile,
    child: ListView(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 36),
      children: [
        _topBar(),
        const SizedBox(height: 25),
        _passportGreeting(),
        const SizedBox(height: 18),
        
_homeSearch(),
const SizedBox(height: 18),

// CERITA - Start your journey
Container(
  width: double.infinity,
  padding: const EdgeInsets.all(20),
  decoration: BoxDecoration(
    color: const Color(0xFFFFF3D8),
    borderRadius: BorderRadius.circular(20),
    border: Border.all(
      color: const Color(0xFFFFD270),
      width: 1.5,
    ),
  ),
  child: Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const Text(
        'START YOUR CERITA',
        style: TextStyle(
          color: Color(0xFF176B50),
          fontWeight: FontWeight.bold,
          fontSize: 12,
          letterSpacing: 1,
        ),
      ),
      const SizedBox(height: 8),
      const Text(
        'Find your stay. Plan your story.',
        style: TextStyle(
          color: Color(0xFF102C3A),
          fontSize: 22,
          fontWeight: FontWeight.bold,
        ),
      ),
      const SizedBox(height: 8),
      const Text(
        'Discover hotels within your budget, '
        'then plan activities using your remaining money.',
        style: TextStyle(
          color: Color(0xFF46616B),
          fontSize: 14,
        ),
      ),
      const SizedBox(height: 18),

      // Open existing Smart Trip Planner
      SizedBox(
        width: double.infinity,
        child: FilledButton.icon(
          onPressed: () {
            Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) =>
                    const SmartTripPlannerScreen(),
              ),
            );
          },
          icon: const Icon(Icons.auto_awesome),
          label: const Text('Plan My Smart Trip'),
          style: FilledButton.styleFrom(
            backgroundColor: const Color(0xFF176B50),
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(
              vertical: 17,
            ),
          ),
        ),
      ),

      const SizedBox(height: 10),

      // Open existing Hotel Discovery
      SizedBox(
        width: double.infinity,
        child: OutlinedButton.icon(
          onPressed: () {
            Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => HotelDiscoveryScreen(
                  tripBudget: num.tryParse(
                    (_preferences['budget'] ?? '')
                        .toString(),
                  ),
                ),
              ),
            );
          },
          icon: const Icon(Icons.hotel_outlined),
          label: const Text('Browse Hotels'),
          style: OutlinedButton.styleFrom(
            foregroundColor: const Color(0xFF176B50),
            side: const BorderSide(
              color: Color(0xFF176B50),
            ),
            padding: const EdgeInsets.symmetric(
              vertical: 17,
            ),
          ),
        ),
      ),
    ],
  ),
),

const SizedBox(height: 28),

        _sectionTitle('Postcards for you', eyebrow: 'YOUR NEXT STORY',
          seeAll: () => setState(() => _tab = 1)),
        const Text('Swipe the postcards • tap one to peek inside',
          style: TextStyle(color: TravelColors.muted, fontSize: 12)),
        const SizedBox(height: 15),
        _postcardDeck(),
        const SizedBox(height: 26),
        _passportCard(),
        const SizedBox(height: 29),
        _sectionTitle('Your kind of adventure', eyebrow: 'CHOOSE YOUR VIBE'),
        if (_hasPreferences) ...[
          const Text('These vibes come from what you chose at registration.',
            style: TextStyle(color: TravelColors.muted, fontSize: 12)),
          const SizedBox(height: 11),
          _moodChips(),
          const SizedBox(height: 15),
        ],
        SizedBox(height: 247,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: _recommended.length,
            separatorBuilder: (_, __) => const SizedBox(width: 12),
            itemBuilder: (_, i) => _placeCard(_recommended[i], horizontal: true),
          )),
        const SizedBox(height: 30),
        _stampCollection(),
        const SizedBox(height: 30),
        _sectionTitle('Which Malaysia mood?', eyebrow: 'CHOOSE A PATH'),
        LayoutBuilder(builder: (context, layout) => GridView.count(
          crossAxisCount: 2,
          mainAxisSpacing: 12,
          crossAxisSpacing: 12,
          childAspectRatio: layout.maxWidth < 370 ? 1.42 : 1.75,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          children: [
            _moodTile('Nature', 'Breathe & wander', 'nature',
              Icons.forest_rounded, const Color(0xFF63DEAE)),
            _moodTile('Food', 'Taste local magic', 'food',
              Icons.ramen_dining_rounded, _passportYellow),
            _moodTile('Beaches', 'Sunset chaser', 'beach',
              Icons.beach_access_rounded, _passportBlue),
            _moodTile('Culture', 'Find hidden stories', 'culture',
              Icons.museum_rounded, _passportOrange),
          ],
        )),
        const SizedBox(height: 30),
        _quickAdventureCard(),
        const SizedBox(height: 24),
        const Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(Icons.info_outline_rounded,
            color: TravelColors.muted, size: 16),
          SizedBox(width: 8),
          Expanded(child: Text('Travel postcards are curated examples, not live '
            'prices or AI. Saved stamps last only during this app session.',
            style: TextStyle(color: TravelColors.muted,
              fontSize: 11, height: 1.5))),
        ]),
      ],
    ),
  );

  Widget _passportGreeting() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Row(children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
          decoration: BoxDecoration(
            color: _passportYellow.withOpacity(.12),
            borderRadius: BorderRadius.circular(50),
            border: Border.all(color: _passportYellow.withOpacity(.4))),
          child: const Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(Icons.auto_awesome_rounded, size: 13, color: _passportYellow),
            SizedBox(width: 6),
            Text('YOUR VERY OWN MALAYSIA', style: TextStyle(
              fontSize: 9, fontWeight: FontWeight.w900,
              letterSpacing: 1.3, color: _passportYellow)),
          ]),
        ),
        const Spacer(),
        AnimatedBuilder(animation: _flightController,
          builder: (_, child) => Transform.translate(
            offset: Offset(0, -5 * _flightController.value),
            child: child),
          child: const Icon(Icons.flight_takeoff_rounded,
            color: _passportOrange, size: 29)),
      ]),
      const SizedBox(height: 13),
      Text('Hello, $_firstName! ✨',
        style: const TextStyle(fontSize: 31, height: 1.1,
          fontWeight: FontWeight.w900, color: TravelColors.white)),
      const SizedBox(height: 8),
      const Text('Forget ordinary travel lists. Collect stories, '
        'discover your vibe, and make Malaysia yours.',
        style: TextStyle(color: TravelColors.muted,
          fontSize: 13, height: 1.55)),
    ],
  );

  Widget _postcardDeck() {
    final places = _recommended.take(5).toList();
    final active = _postcardIndex >= places.length ? 0 : _postcardIndex;
    return Column(children: [
      SizedBox(
        height: 304,
        child: PageView.builder(
          controller: _postcardController,
          itemCount: places.length,
          onPageChanged: (index) => setState(() => _postcardIndex = index),
          itemBuilder: (context, index) => Padding(
            padding: const EdgeInsets.only(right: 10),
            child: _postcardTicket(places[index], index + 1, places.length),
          ),
        ),
      ),
      const SizedBox(height: 12),
      Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        for (var i = 0; i < places.length; i++)
          AnimatedContainer(
            duration: const Duration(milliseconds: 240),
            margin: const EdgeInsets.symmetric(horizontal: 3),
            height: 6,
            width: i == active ? 23 : 6,
            decoration: BoxDecoration(
              color: i == active ? _passportYellow : TravelColors.border,
              borderRadius: BorderRadius.circular(20)),
          ),
      ]),
    ]);
  }

  Widget _postcardTicket(_Destination place, int index, int total) =>
    Material(
      color: _passportPaper,
      clipBehavior: Clip.antiAlias,
      borderRadius: BorderRadius.circular(25),
      child: InkWell(
        onTap: () => _showDetails(place),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          SizedBox(height: 213, child: Stack(fit: StackFit.expand, children: [
            if (place.id == 'langkawi')
              Image.network(
                'https://commons.wikimedia.org/wiki/Special:FilePath/Langkawi_beach.jpg?width=1280',
                fit: BoxFit.cover,
                loadingBuilder: (_, child, loading) => loading == null
                  ? child : _TravelIllustration(place, height: 213, radius: 0),
                errorBuilder: (_, __, ___) =>
                  _TravelIllustration(place, height: 213, radius: 0))
            else
              _TravelIllustration(place, height: 213, radius: 0),
            const DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(
              begin: Alignment.topCenter, end: Alignment.bottomCenter,
              colors: [Color(0x99061725), Colors.transparent,
                Color(0x99061725)]))),
            Positioned(top: 15, left: 15, child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
              decoration: BoxDecoration(color: _passportYellow,
                borderRadius: BorderRadius.circular(30)),
              child: Text('POSTCARD  ${index.toString().padLeft(2, '0')} / $total',
                style: const TextStyle(color: _passportInk,
                  fontSize: 9, letterSpacing: 1, fontWeight: FontWeight.w900)))),
            Positioned(right: 15, top: 14, child: Transform.rotate(
              angle: .17,
              child: Container(
                height: 68, width: 68,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: const Color(0xFF144B57).withOpacity(.82),
                  border: Border.all(color: _passportPaper, width: 2)),
                child: Column(mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(place.icon, size: 22, color: _passportYellow),
                    const Text('MALAYSIA', style: TextStyle(fontSize: 7,
                      color: Colors.white, fontWeight: FontWeight.w900)),
                  ]),
              ),
            )),
            Positioned(left: 17, bottom: 14, right: 15, child: Column(
              crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(place.state.toUpperCase(),
                  style: const TextStyle(letterSpacing: 2,
                    fontSize: 10, fontWeight: FontWeight.w900,
                    color: _passportYellow)),
                const SizedBox(height: 3),
                Text(place.title, maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Colors.white,
                    fontSize: 27, fontWeight: FontWeight.w900)),
              ])),
          ])),
          Stack(children: [
            Positioned(left: 0, right: 0, top: 0,
              child: CustomPaint(
                painter: _PerforationPainter(const Color(0xFFB7A98C)),
                child: const SizedBox(height: 1))),
            Padding(padding: const EdgeInsets.fromLTRB(16, 14, 13, 15),
              child: Row(children: [
                Expanded(child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start, children: [
                    const Text('A LITTLE NOTE FOR YOU',
                      style: TextStyle(color: Color(0xFF738076),
                        fontSize: 9, letterSpacing: 1.6,
                        fontWeight: FontWeight.w900)),
                    const SizedBox(height: 7),
                    Text(_matchReason(place), maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: _passportInk,
                        fontSize: 13, fontWeight: FontWeight.w800)),
                    const SizedBox(height: 4),
                    const Text('Tap to open your travel postcard →',
                      style: TextStyle(color: Color(0xFF617784),
                        fontSize: 11)),
                  ],
                )),
                Container(padding: const EdgeInsets.all(11),
                  decoration: BoxDecoration(
                    color: _passportOrange,
                    borderRadius: BorderRadius.circular(13)),
                  child: const Icon(Icons.arrow_outward_rounded,
                    color: _passportInk, size: 19)),
              ]),
            ),
          ]),
        ]),
      ),
    );

  Widget _passportCard() => Material(
    color: _passportPaper,
    borderRadius: BorderRadius.circular(24),
    child: InkWell(
      onTap: _openPreferenceEditor,
      borderRadius: BorderRadius.circular(24),
      child: Container(
        padding: const EdgeInsets.all(19),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: _passportYellow, width: 2)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            const Icon(Icons.style_rounded, size: 22, color: _passportInk),
            const SizedBox(width: 9),
            const Expanded(child: Text('THE TRAVEL PASSPORT',
              style: TextStyle(color: _passportInk, fontSize: 12,
                fontWeight: FontWeight.w900, letterSpacing: 1.2))),
            const Icon(Icons.edit_note_rounded, color: _passportInk),
          ]),
          const SizedBox(height: 11),
          CustomPaint(painter: _PerforationPainter(const Color(0xFFB7A98C)),
            child: const SizedBox(height: 1, width: double.infinity)),
          const SizedBox(height: 15),
          Text(_name.toUpperCase(), maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: _passportInk,
              fontSize: 22, fontWeight: FontWeight.w900)),
          const SizedBox(height: 3),
          const Text('YOUR JOURNEY. YOUR RULES.',
            style: TextStyle(color: Color(0xFF596F76),
              fontSize: 9, fontWeight: FontWeight.w800, letterSpacing: 1.5)),
          const SizedBox(height: 17),
          Wrap(spacing: 8, runSpacing: 8, children: [
            _passportPill(Icons.favorite_rounded,
              _interests.isNotEmpty
                ? _interests.take(2).map((i) => _interestTitles[i] ?? i).join(' + ')
                : 'Choose your vibe'),
            _passportPill(Icons.account_balance_wallet_rounded,
              _budget != null ? 'RM $_budget' : 'Set your budget'),
            _passportPill(Icons.calendar_month_rounded,
              _days != null ? '$_days days' : 'Set trip days'),
          ]),
          const SizedBox(height: 17),
          Row(children: [
            const Icon(Icons.touch_app_rounded, color: _passportInk, size: 15),
            const SizedBox(width: 5),
            const Expanded(child: Text('Tap to change your travel personality',
              style: TextStyle(color: _passportInk,
                fontSize: 11, fontWeight: FontWeight.w800))),
            const Icon(Icons.arrow_forward_ios_rounded,
              color: _passportInk, size: 13),
          ]),
          if (_loading) const Padding(
            padding: EdgeInsets.only(top: 12),
            child: LinearProgressIndicator()),
          if (_loadError != null) Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Row(children: [
              const Expanded(child: Text('Could not refresh account details.',
                style: TextStyle(color: Color(0xFF9C4530), fontSize: 11))),
              TextButton(onPressed: _loadProfile,
                child: const Text('Retry')),
            ])),
        ]),
      ),
    ),
  );

  Widget _passportPill(IconData icon, String text) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
    decoration: BoxDecoration(
      color: const Color(0xFFDFE9D9),
      borderRadius: BorderRadius.circular(11)),
    child: Row(mainAxisSize: MainAxisSize.min, children: [
      Icon(icon, size: 13, color: _passportInk),
      const SizedBox(width: 6),
      Text(text, style: const TextStyle(
        color: _passportInk, fontSize: 11, fontWeight: FontWeight.w900)),
    ]),
  );

  Widget _stampCollection() {
    final places = _destinations
      .where((place) => _savedIds.contains(place.id)).take(4).toList();
    return Material(
      color: const Color(0xFF153848),
      borderRadius: BorderRadius.circular(24),
      child: InkWell(
        onTap: () => setState(() => _tab = 2),
        borderRadius: BorderRadius.circular(24),
        child: Padding(padding: const EdgeInsets.all(19), child: Column(
          crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              const Icon(Icons.stars_rounded, color: _passportYellow),
              const SizedBox(width: 8),
              const Expanded(child: Text('YOUR STAMP COLLECTION',
                style: TextStyle(color: Colors.white, fontSize: 14,
                  fontWeight: FontWeight.w900, letterSpacing: .5))),
              Text('${_savedIds.length} saved', style: const TextStyle(
                color: _passportYellow, fontWeight: FontWeight.w900)),
            ]),
            const SizedBox(height: 9),
            const Text('Save a destination to collect a postcard stamp.',
              style: TextStyle(fontSize: 12, color: TravelColors.muted)),
            const SizedBox(height: 18),
            Row(mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: List.generate(4, (i) {
                final active = i < places.length;
                final place = active ? places[i] : null;
                return Flexible(child: Column(children: [
                  Container(height: 55, width: 55,
                    decoration: BoxDecoration(
                      color: active ? _passportYellow.withOpacity(.15)
                        : Colors.white.withOpacity(.04),
                      shape: BoxShape.circle,
                      border: Border.all(color: active
                        ? _passportYellow : Colors.white24,
                        width: 1.7)),
                    child: Icon(active ? place!.icon : Icons.add_rounded,
                      color: active ? _passportYellow : Colors.white38)),
                  const SizedBox(height: 6),
                  Text(active ? place!.title : 'Empty',
                    textAlign: TextAlign.center,
                    maxLines: 1, overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 10,
                      color: active ? Colors.white : Colors.white38)),
                ]));
              })),
            const SizedBox(height: 12),
            const Align(alignment: Alignment.centerRight,
              child: Text('OPEN COLLECTION  →', style: TextStyle(
                color: _passportYellow, fontSize: 10,
                fontWeight: FontWeight.w900))),
          ],
        )),
      ),
    );
  }

  Widget _topBar() => Row(children: [
    Container(
      height: 45, width: 45,
      decoration: BoxDecoration(
        color: _passportYellow,
        borderRadius: BorderRadius.circular(14)),
      child: const Icon(Icons.explore_rounded, color: _passportInk, size: 28),
    ),
    const SizedBox(width: 11),
    const Expanded(child: Column(
      crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('CERITA.', style: TextStyle(color: TravelColors.white,
          letterSpacing: 1.2, fontSize: 20, fontWeight: FontWeight.w900)),
        Text('a smart travel malaysia experience',
          style: TextStyle(color: TravelColors.muted,
            fontSize: 10, letterSpacing: .3)),
      ])),
    IconButton.filledTonal(
      tooltip: 'Open profile',
      onPressed: () => setState(() => _tab = 4),
      icon: const Icon(Icons.person_pin_circle_outlined,
        color: _passportYellow, size: 26)),
  ]);

  

void _submitHomeSearch(String value) {
  final query = value.trim();

  if (query.isEmpty) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text(
          'Enter a city, state or destination.',
        ),
      ),
    );
    return;
  }

  FocusManager.instance.primaryFocus?.unfocus();

  Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => HomeSearchResultsScreen(
        initialQuery: query,
        tripBudget: _budget,
      ),
    ),
  );
}

Widget _homeSearch() => Material(
  color: TravelColors.field,
  borderRadius: BorderRadius.circular(20),
  child: TextField(
    controller: _searchController,
    textInputAction: TextInputAction.search,
    style: const TextStyle(color: Colors.white),
    decoration: InputDecoration(
      hintText: 'Search destinations, cities or states...',
      prefixIcon: const Icon(
        Icons.search_rounded,
        color: TravelColors.mint,
      ),
      suffixIcon: IconButton(
        tooltip: 'Search destinations',
        icon: const Icon(
          Icons.arrow_forward_rounded,
          color: TravelColors.mint,
        ),
        onPressed: () {
          _submitHomeSearch(_searchController.text);
        },
      ),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(20),
      ),
    ),
    onSubmitted: _submitHomeSearch,
  ),
);

  Widget _heroSpotlight() {
    final place = _featuredPlace;
    final photoIsLangkawi = place.id == 'langkawi';
    return Material(
      color: TravelColors.card,
      borderRadius: BorderRadius.circular(27),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _showDetails(place),
        child: SizedBox(
          height: 306,
          child: Stack(fit: StackFit.expand, children: [
            if (photoIsLangkawi)
              Image.network(
                'https://commons.wikimedia.org/wiki/Special:FilePath/Langkawi_beach.jpg?width=1280',
                fit: BoxFit.cover,
                loadingBuilder: (context, child, progress) =>
                    progress == null ? child : _TravelIllustration(place, height: 306),
                errorBuilder: (_, __, ___) => _TravelIllustration(place, height: 306),
              )
            else
              _TravelIllustration(place, height: 306, radius: 0),
            const DecoratedBox(decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter, end: Alignment.bottomCenter,
                colors: [Color(0x99061725), Color(0x22061725),
                  Color(0xF6061725)],
                stops: [0, .35, 1],
              ),
            )),
            Positioned(left: 19, right: 19, top: 19,
              child: Row(children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
                  decoration: BoxDecoration(
                    color: const Color(0xDD062637),
                    border: Border.all(color: TravelColors.mint.withOpacity(.4)),
                    borderRadius: BorderRadius.circular(24)),
                  child: Text(_hasPreferences ? '✦  PICKED FOR YOU' : '✦  FEATURED ESCAPE',
                    style: const TextStyle(color: TravelColors.mint,
                      letterSpacing: 1.2, fontSize: 10,
                      fontWeight: FontWeight.w900))),
                const Spacer(),
                const Icon(Icons.north_east_rounded,
                  color: Colors.white, size: 24),
              ]),
            ),
            Positioned(bottom: 23, left: 22, right: 22,
              child: Column(crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('${place.state.toUpperCase()}  •  ${place.category.toUpperCase()}',
                    style: const TextStyle(fontSize: 11, letterSpacing: 1.5,
                      fontWeight: FontWeight.w800, color: TravelColors.mint)),
                  const SizedBox(height: 7),
                  Text(place.title,
                    style: const TextStyle(fontSize: 35, height: 1.05,
                      letterSpacing: -.7,
                      color: Colors.white, fontWeight: FontWeight.w900)),
                  const SizedBox(height: 9),
                  Text(_hasPreferences ? _matchReason(place) : place.smallTip,
                    style: const TextStyle(color: Colors.white, fontSize: 13)),
                  const SizedBox(height: 14),
                  Row(children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 15,
                        vertical: 10),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(15),
                        color: TravelColors.mint),
                      child: const Row(mainAxisSize: MainAxisSize.min,
                        children: [
                          Text('Explore this place',
                            style: TextStyle(color: TravelColors.background,
                              fontSize: 12, fontWeight: FontWeight.w900)),
                          SizedBox(width: 8),
                          Icon(Icons.arrow_forward_rounded,
                            color: TravelColors.background, size: 16),
                        ]),
                    ),
                    const Spacer(),
                    if (photoIsLangkawi)
                      const Flexible(child: Text('Photo: Anton Zelenov',
                        textAlign: TextAlign.end,
                        style: TextStyle(color: Colors.white70, fontSize: 9))),
                  ]),
                ]),
            ),
          ]),
        ),
      ),
    );
  }

  Widget _preferenceSummary() {
    if (_loading && _user.isEmpty) {
      return const Padding(padding: EdgeInsets.all(16),
        child: LinearProgressIndicator());
    }
    if (_loadError != null) {
      return Container(
        padding: const EdgeInsets.all(17),
        decoration: BoxDecoration(color: TravelColors.card,
          borderRadius: BorderRadius.circular(19),
          border: Border.all(color: TravelColors.coral.withOpacity(.4))),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Could not load your saved travel profile.',
              style: TextStyle(color: TravelColors.coral,
                fontWeight: FontWeight.w800)),
            const SizedBox(height: 7),
            TextButton.icon(onPressed: _loadProfile,
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('Try again')),
          ]),
      );
    }
    if (!_hasPreferences) {
      return Material(
        color: TravelColors.card,
        borderRadius: BorderRadius.circular(20),
        child: InkWell(
          onTap: _openPreferenceEditor,
          borderRadius: BorderRadius.circular(20),
          child: Padding(padding: const EdgeInsets.all(19),
            child: Row(children: [
              const Icon(Icons.auto_awesome_rounded,
                color: TravelColors.mint, size: 29),
              const SizedBox(width: 13),
              const Expanded(child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Make this journey yours',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900)),
                  SizedBox(height: 5),
                  Text('Set your travel interests, budget and trip length.',
                    style: TextStyle(color: TravelColors.muted, fontSize: 12)),
                ])),
              const Icon(Icons.chevron_right_rounded, color: TravelColors.mint),
            ]),
          ),
        ),
      );
    }
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 15, 12, 15),
      decoration: BoxDecoration(
        border: Border.all(color: TravelColors.border),
        borderRadius: BorderRadius.circular(23),
        gradient: const LinearGradient(colors: [Color(0xFF153D48),
          Color(0xFF102D3C)]),
      ),
      child: Row(children: [
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Row(children: [
              Icon(Icons.auto_awesome_rounded,
                color: TravelColors.mint, size: 15),
              SizedBox(width: 7),
              Text('YOUR TRAVEL DNA', style: TextStyle(
                color: TravelColors.mint, fontWeight: FontWeight.w900,
                fontSize: 10, letterSpacing: 1.6)),
            ]),
            const SizedBox(height: 12),
            Wrap(spacing: 9, runSpacing: 9, children: [
              _statTag(Icons.interests_rounded,
                '${_interests.length} interest${_interests.length == 1 ? '' : 's'}'),
              _statTag(Icons.account_balance_wallet_outlined,
                _budget != null ? 'RM $_budget budget' : 'Budget not set'),
              _statTag(Icons.calendar_month_rounded,
                _days != null ? '$_days day trip' : 'Days not set'),
            ]),
          ],
        )),
        IconButton(
          tooltip: 'Edit my travel preferences',
          onPressed: _openPreferenceEditor,
          icon: const Icon(Icons.edit_outlined,
            color: TravelColors.mint, size: 23),
        ),
      ]),
    );
  }

  Widget _statTag(IconData icon, String text) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
    decoration: BoxDecoration(
      color: Colors.white.withOpacity(.08),
      borderRadius: BorderRadius.circular(12)),
    child: Row(mainAxisSize: MainAxisSize.min, children: [
      Icon(icon, size: 14, color: TravelColors.mint),
      const SizedBox(width: 5),
      Text(text, style: const TextStyle(fontWeight: FontWeight.w700,
        color: Colors.white, fontSize: 11)),
    ]),
  );

  Widget _moodChips() => SizedBox(
    height: 39,
    child: ListView(scrollDirection: Axis.horizontal, children: [
      _moodChip('all', 'For you'),
      ..._interests.map((id) => _moodChip(id, _interestTitles[id] ?? id)),
    ]),
  );

  Widget _moodChip(String id, String title) => Padding(
    padding: const EdgeInsets.only(right: 8),
    child: ChoiceChip(
      label: Row(mainAxisSize: MainAxisSize.min, children: [
        if (id != 'all') ...[
          Icon(_interestIcons[id] ?? Icons.explore_rounded,
            size: 14, color: _mood == id
              ? TravelColors.background : TravelColors.mint),
          const SizedBox(width: 5),
        ],
        Text(title),
      ]),
      selected: _mood == id,
      selectedColor: TravelColors.mint,
      labelStyle: TextStyle(fontSize: 11, fontWeight: FontWeight.w800,
        color: _mood == id ? TravelColors.background : TravelColors.white),
      side: const BorderSide(color: TravelColors.border),
      onSelected: (_) {
        setState(() { _mood = id; _postcardIndex = 0; });
        if (_postcardController.hasClients) {
          _postcardController.animateToPage(0,
            duration: const Duration(milliseconds: 260),
            curve: Curves.easeOutCubic);
        }
      },
    ),
  );

  Widget _moodTile(String title, String subtitle, String id,
      IconData icon, Color accent) => Material(
    color: TravelColors.card,
    borderRadius: BorderRadius.circular(20),
    child: InkWell(
      onTap: () => _exploreMood(id),
      borderRadius: BorderRadius.circular(20),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          border: Border.all(color: TravelColors.border),
          borderRadius: BorderRadius.circular(20)),
        child: Stack(children: [
          Align(alignment: Alignment.topRight,
            child: Icon(icon, size: 51, color: accent.withOpacity(.24))),
          Column(crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              Icon(icon, size: 22, color: accent),
              const SizedBox(height: 10),
              Text(title, style: const TextStyle(fontSize: 16,
                fontWeight: FontWeight.w900)),
              const SizedBox(height: 2),
              Text(subtitle, maxLines: 1, overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 10,
                  color: TravelColors.muted)),
            ]),
        ]),
      ),
    ),
  );

  Widget _quickAdventureCard() => Container(
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(24),
      gradient: const LinearGradient(colors: [Color(0xFF116374),
        Color(0xFF104052), Color(0xFF0F3241)]),
      border: Border.all(color: TravelColors.turquoise.withOpacity(.43)),
    ),
    child: Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: _quickAdventure,
        borderRadius: BorderRadius.circular(24),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Row(children: [
            Container(
              height: 67, width: 67,
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(.11),
                borderRadius: BorderRadius.circular(20)),
              child: const Icon(Icons.casino_rounded,
                size: 37, color: TravelColors.mint)),
            const SizedBox(width: 15),
            const Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('LET FATE PICK A POSTCARD',
                  style: TextStyle(color: TravelColors.mint, fontSize: 9,
                    letterSpacing: 1.6, fontWeight: FontWeight.w900)),
                SizedBox(height: 5),
                Text('Shake up my trip!', style: TextStyle(fontSize: 20,
                  fontWeight: FontWeight.w900)),
                SizedBox(height: 6),
                Text('Reveal a mystery Malaysian escape.',
                  style: TextStyle(fontSize: 11,
                    color: Color(0xFFD4E9EC))),
              ])),
            const Icon(Icons.arrow_forward_rounded,
              color: TravelColors.mint, size: 22),
          ]),
        ),
      ),
    ),
  );

  Widget _actionTile(IconData icon, String title, String subtitle,
      VoidCallback onTap) => Material(
    color: TravelColors.card,
    borderRadius: BorderRadius.circular(18),
    child: InkWell(
      onTap: onTap, borderRadius: BorderRadius.circular(18),
      child: Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          border: Border.all(color: TravelColors.border),
          borderRadius: BorderRadius.circular(18)),
        child: Row(children: [
          Icon(icon, color: TravelColors.mint, size: 29),
          const SizedBox(width: 15),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: const TextStyle(fontWeight: FontWeight.w800)),
              const SizedBox(height: 3),
              Text(subtitle, style: const TextStyle(
                color: TravelColors.muted, fontSize: 12)),
            ])),
          const Icon(Icons.chevron_right_rounded,
            color: TravelColors.muted),
        ]),
      ),
    ),
  );

  Widget _profileWarning() => Padding(
    padding: const EdgeInsets.only(bottom: 16),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Text('Could not load saved preferences.',
        style: TextStyle(color: TravelColors.coral)),
      TextButton(onPressed: _loadProfile, child: const Text('Try again')),
    ]),
  );

  // LESSON 03: dynamic catalogue from MySQL, 16 areas, 48 destinations.
  Widget _explore() => ExploreMalaysiaScreen(
    initialSearch: _search,
    initialCategory: _category,
    interests: _interests,
  );

  Widget _saved() {
    final saved = _destinations.where((place) => _savedIds.contains(place.id)).toList();
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 21, 20, 32),
      children: [
        _pageHeader('My postcard stamps', 'Places you saved this session.'),
        const SizedBox(height: 12),
        const Text('Saved places are only kept until you close or restart the app. '
            'MySQL syncing will be added later.',
          style: TextStyle(fontSize: 12,
            color: TravelColors.muted, height: 1.5)),
        const SizedBox(height: 25),
        if (saved.isEmpty)
          _emptyState(Icons.favorite_border_rounded,
              'No saved places yet',
              'Open a destination and tap Save this place.',
              () => setState(() => _tab = 1), 'Browse destinations')
        else
          ...saved.map((place) => Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: _actionTile(place.icon, place.title,
                '${place.state} • ${place.category}',
                () => _showDetails(place)),
          )),
      ],
    );
  }

  Widget _trips() => ListView(
    padding: const EdgeInsets.fromLTRB(20, 21, 20, 32),
    children: [
      _pageHeader('My Trips', 'Your journey, your way.'),
      // Lesson 05: Smart Trip Planner - hotels first, then budget-aware itinerary.
      const SizedBox(height: 14),
      Card(child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('CERITA SMART PLAN',
            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800)),
          const SizedBox(height: 8),
          const Text('Compare hotels within your nightly cap, then build a budget-based itinerary.'),
          const SizedBox(height: 12),
          SizedBox(width: double.infinity, child: FilledButton.icon(
            onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(
              builder: (_) => const SmartTripPlannerScreen(),
            )),
            icon: const Icon(Icons.auto_awesome),
            label: const Text('Plan my smart trip'),
          )),
        ]),
      )),

      // Lesson 04: Find hotels (external search; no in-app reservations).
      const SizedBox(height: 20),
      _actionTile(
        Icons.hotel_rounded,
        'Find your stay',
        'Search accommodation by Malaysian state, dates and guests',
        () => Navigator.of(context).push(MaterialPageRoute<void>(
          builder: (_) => HotelDiscoveryScreen(
            tripBudget: num.tryParse((_preferences['budget'] ?? '').toString()),
          ),
        )),
      ),
      const SizedBox(height: 14),
      const SizedBox(height: 65),
      _emptyState(Icons.route_rounded, 'Itinerary planner is coming next',
          'Lesson 03 will build trip generation, itinerary editing, '
          'and ExploreQuest. No bookings or itineraries are stored yet.',
          () => setState(() => _tab = 1), 'Explore destinations'),
    ],
  );

  Widget _profile() {
    final email = (_user['email'] ?? '—').toString();
    final budget = num.tryParse((_preferences['budget'] ?? '').toString());
    final days = int.tryParse((_preferences['duration_days'] ?? '').toString());
    return RefreshIndicator(
      onRefresh: _loadProfile,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 21, 20, 32),
        children: [
          _pageHeader('My Profile', 'Your travel profile from MySQL.'),
          const SizedBox(height: 24),
          Container(
            padding: const EdgeInsets.all(21),
            decoration: BoxDecoration(
              color: TravelColors.card,
              border: Border.all(color: TravelColors.border),
              borderRadius: BorderRadius.circular(22)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const CircleAvatar(radius: 30,
                backgroundColor: TravelColors.background2,
                child: Icon(Icons.person_rounded,
                    color: TravelColors.mint, size: 33)),
              const SizedBox(height: 14),
              Text(_name, style: const TextStyle(
                fontWeight: FontWeight.w900, fontSize: 22)),
              const SizedBox(height: 6),
              Text(email, style: const TextStyle(
                color: TravelColors.muted)),
              const SizedBox(height: 24),
              const Text('MY TRAVEL PREFERENCES', style: TextStyle(
                fontSize: 11, color: TravelColors.mint,
                fontWeight: FontWeight.w800, letterSpacing: 1.2)),
              const SizedBox(height: 15),
              _profileLine('Budget', budget != null && budget > 0
                  ? 'RM ${budget.toStringAsFixed(0)}' : 'Not set'),
              _profileLine('Trip duration', days != null && days > 0
                  ? '$days days' : 'Not set'),
              const SizedBox(height: 9),
              const Text('Interests', style: TextStyle(
                color: TravelColors.muted, fontSize: 12)),
              const SizedBox(height: 8),
              if (_interests.isEmpty)
                const Text('No interests saved yet.')
              else
                Wrap(spacing: 8, runSpacing: 7,
                  children: _interests.map((interest) => Chip(
                    label: Text(interest[0].toUpperCase() + interest.substring(1)),
                  )).toList()),
            ]),
          ),
          if (_loading) const Padding(padding: EdgeInsets.all(20),
            child: LinearProgressIndicator()),
          if (_loadError != null) Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: _profileWarning()),
          const SizedBox(height: 20),
          FilledButton.icon(
            onPressed: _openPreferenceEditor,
            icon: const Icon(Icons.tune_rounded),
            label: const Text('Edit travel preferences'),
          ),
          const SizedBox(height: 15),
          OutlinedButton.icon(
            onPressed: _confirmLogout,
            icon: const Icon(Icons.logout_rounded),
            label: const Text('Log out'),
            style: OutlinedButton.styleFrom(
              foregroundColor: TravelColors.mint,
              side: const BorderSide(color: TravelColors.border),
              minimumSize: const Size.fromHeight(52)),
          ),
        ],
      ),
    );
  }

  Widget _profileLine(String title, String value) => Padding(
    padding: const EdgeInsets.only(bottom: 15),
    child: Row(children: [
      Expanded(child: Text(title,
        style: const TextStyle(color: TravelColors.muted))),
      Text(value, style: const TextStyle(fontWeight: FontWeight.w800)),
    ]),
  );

  Widget _pageHeader(String title, String subtitle) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(title, style: const TextStyle(fontSize: 30,
        color: TravelColors.white, fontWeight: FontWeight.w900)),
      const SizedBox(height: 6),
      Text(subtitle, style: const TextStyle(
        color: TravelColors.muted, fontSize: 14)),
    ],
  );

  Widget _emptyState(IconData icon, String title, String description,
      VoidCallback action, String actionLabel) => Center(
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 450),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(26),
        decoration: BoxDecoration(
          color: TravelColors.card,
          border: Border.all(color: TravelColors.border),
          borderRadius: BorderRadius.circular(22)),
        child: Column(children: [
          Icon(icon, size: 55, color: TravelColors.mint),
          const SizedBox(height: 14),
          Text(title, textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w900)),
          const SizedBox(height: 12),
          Text(description, textAlign: TextAlign.center,
            style: const TextStyle(color: TravelColors.muted, height: 1.5)),
          const SizedBox(height: 23),
          FilledButton(onPressed: action, child: Text(actionLabel)),
        ]),
      ),
    ),
  );

  // The same PUT /api/preferences used during registration updates MySQL.
  // Refreshing GET /api/me immediately updates the Home and Profile tabs.
  Future<void> _openPreferenceEditor() async {
    final selected = _interests.toSet();
    double budget = (_budget ?? 600).toDouble().clamp(100.0, 10000.0).toDouble();
    int days = (_days ?? 3).clamp(1, 7).toInt();
    bool saving = false;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: TravelColors.background2,
      builder: (sheetContext) => StatefulBuilder(
        builder: (sheetContext, refreshSheet) => SafeArea(
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(23, 12, 23,
                MediaQuery.of(sheetContext).viewInsets.bottom + 28),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Make it your journey',
                  style: TextStyle(fontWeight: FontWeight.w900, fontSize: 25)),
                const SizedBox(height: 7),
                const Text('These choices will be saved to your account and '
                  'used to update your recommendations.',
                  style: TextStyle(color: TravelColors.muted, height: 1.5,
                    fontSize: 13)),
                const SizedBox(height: 22),
                const Text('WHAT DO YOU LOVE?',
                  style: TextStyle(color: TravelColors.mint,
                    letterSpacing: 1.6, fontSize: 11,
                    fontWeight: FontWeight.w900)),
                const SizedBox(height: 12),
                Wrap(spacing: 8, runSpacing: 6, children: [
                  for (final entry in _interestTitles.entries)
                    FilterChip(
                      label: Text(entry.value),
                      avatar: Icon(_interestIcons[entry.key], size: 17,
                        color: selected.contains(entry.key)
                            ? TravelColors.background : TravelColors.mint),
                      selected: selected.contains(entry.key),
                      selectedColor: TravelColors.mint,
                      labelStyle: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: selected.contains(entry.key)
                          ? TravelColors.background : TravelColors.white),
                      onSelected: saving ? null : (isSelected) => refreshSheet(() {
                        if (isSelected) {
                          selected.add(entry.key);
                        } else {
                          selected.remove(entry.key);
                        }
                      }),
                    ),
                ]),
                const SizedBox(height: 24),
                Row(children: [
                  const Icon(Icons.account_balance_wallet_outlined,
                    color: TravelColors.mint),
                  const SizedBox(width: 9),
                  const Expanded(child: Text('Typical trip budget',
                    style: TextStyle(fontWeight: FontWeight.w800))),
                  Text('RM ${budget.round()}', style: const TextStyle(
                    color: TravelColors.mint, fontWeight: FontWeight.w900)),
                ]),
                Slider(
                  value: budget,
                  min: 100, max: 10000, divisions: 99,
                  activeColor: TravelColors.mint,
                  onChanged: saving ? null : (value) => refreshSheet(() {
                    budget = value;
                  }),
                ),
                const SizedBox(height: 10),
                Row(children: [
                  const Icon(Icons.calendar_month_rounded,
                    color: TravelColors.mint),
                  const SizedBox(width: 9),
                  const Expanded(child: Text('Typical trip duration',
                    style: TextStyle(fontWeight: FontWeight.w800))),
                  IconButton.filledTonal(
                    tooltip: 'Reduce trip length',
                    onPressed: saving || days <= 1
                      ? null : () => refreshSheet(() => days--),
                    icon: const Icon(Icons.remove_rounded)),
                  Padding(padding: const EdgeInsets.symmetric(horizontal: 9),
                    child: Text('$days days', style: const TextStyle(
                      color: TravelColors.mint,
                      fontWeight: FontWeight.w900))),
                  IconButton.filledTonal(
                    tooltip: 'Increase trip length',
                    onPressed: saving || days >= 7
                      ? null : () => refreshSheet(() => days++),
                    icon: const Icon(Icons.add_rounded)),
                ]),
                const SizedBox(height: 22),
                SizedBox(width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: saving || selected.isEmpty ? null : () async {
                      refreshSheet(() => saving = true);
                      try {
                        await ApiService.instance.savePreferences(
                          interests: selected.toList(),
                          budget: budget,
                          days: days,
                        );
                        if (!sheetContext.mounted) return;
                        Navigator.of(sheetContext).pop();
                        setState(() => _mood = 'all');
                        await _loadProfile();
                        if (mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content:
                              Text('Travel preferences updated!')));
                        }
                      } catch (error) {
                        if (sheetContext.mounted) {
                          refreshSheet(() => saving = false);
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text('Could not save: $error')));
                        }
                      }
                    },
                    icon: saving
                      ? const SizedBox(width: 18, height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2))
                      : const Icon(Icons.check_circle_outline_rounded),
                    label: Text(saving ? 'Saving...' : 'Save my travel preferences'),
                  ),
                ),
                if (selected.isEmpty)
                  const Padding(padding: EdgeInsets.only(top: 11),
                    child: Text('Choose at least one interest.',
                      style: TextStyle(color: TravelColors.coral))),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _confirmLogout() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Log out?'),
        content: const Text('You can sign in again with your account.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Log out')),
        ],
      ),
    );
    if (confirmed == true && mounted) await widget.onLogout();
  }

  @override
Widget build(BuildContext context) => Scaffold(
  body: GlowBackground(
    child: SafeArea(
      child: IndexedStack(
        index: _tab,
        children: [
          _home(),
          _explore(),
          _saved(),
          _trips(),
          _profile(),
        ],
      ),
    ),
  ),

  bottomNavigationBar: NavigationBar(
    height: 73,
    backgroundColor: TravelColors.background2,
    indicatorColor: TravelColors.card,
    selectedIndex: _tab,
    onDestinationSelected: (index) =>
        setState(() => _tab = index),
    labelBehavior:
        NavigationDestinationLabelBehavior.alwaysShow,
    destinations: const [
      NavigationDestination(
        icon: Icon(Icons.home_outlined),
        selectedIcon: Icon(Icons.home_rounded),
        label: 'Home',
      ),
      NavigationDestination(
        icon: Icon(Icons.explore_outlined),
        selectedIcon: Icon(Icons.explore_rounded),
        label: 'Explore',
      ),
      NavigationDestination(
        icon: Icon(Icons.favorite_border_rounded),
        selectedIcon: Icon(Icons.favorite_rounded),
        label: 'Saved',
      ),
      NavigationDestination(
        icon: Icon(Icons.route_outlined),
        selectedIcon: Icon(Icons.route_rounded),
        label: 'Trips',
      ),
      NavigationDestination(
        icon: Icon(Icons.person_outline_rounded),
        selectedIcon: Icon(Icons.person_rounded),
        label: 'Profile',
      ),
    ],
  ),
);
}