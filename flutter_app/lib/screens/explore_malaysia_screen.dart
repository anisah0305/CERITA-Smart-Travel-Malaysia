import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import '../core/api_service.dart';
import '../core/travel_theme.dart';
import 'hotel_discovery_screen.dart';
import 'cerita_hotel_browser_screen.dart';
import '../widgets/cerita_inline_hotel_results.dart';

// Lesson 03: Malaysia Atlas. Reads 16 areas and curated destinations from MySQL.
// Register preferences are supplied by the parent CERITA home for ranking.
// No fictitious price, open-now claim, booking, or AI generation.

class MalaysiaArea {
  final String code, name, type, region;
  const MalaysiaArea(this.code, this.name, this.type, this.region);
  factory MalaysiaArea.fromJson(Map<String, dynamic> j) => MalaysiaArea(
    (j['code'] ?? '').toString(),
    (j['name'] ?? '').toString(),
    (j['area_type'] ?? '').toString(),
    (j['region'] ?? '').toString(),
  );
}

class MalaysiaDestination {
  final String slug, title, areaCode, state, locality, category;
  final String description, visitTip;
  final int? districtId;
  final String? districtName;
  final List<String> tags;
  const MalaysiaDestination({
    required this.slug, required this.title, required this.areaCode,
    required this.state, required this.locality, required this.category,
    required this.description, required this.visitTip, required this.tags,
    this.districtId, this.districtName,
  });
  factory MalaysiaDestination.fromJson(Map<String, dynamic> j) {
    final raw = j['tags'];
    final tags = raw is List
      ? raw.map((e) => e.toString().toLowerCase()).toList()
      : <String>[];
    return MalaysiaDestination(
      slug: (j['slug'] ?? '').toString(),
      title: (j['title'] ?? '').toString(),
      areaCode: (j['area_code'] ?? '').toString(),
      state: (j['state'] ?? '').toString(),
      locality: (j['locality'] ?? '').toString(),
      category: (j['category'] ?? '').toString(),
      description: (j['description'] ?? '').toString(),
      visitTip: (j['visit_tip'] ?? '').toString(),
      districtId: int.tryParse((j['district_id'] ?? '').toString()),
      districtName: j['district_name']?.toString(),
      tags: tags,
    );
  }
}

// LESSON 03.1: district dropdown backed by malaysia_districts.
class MalaysiaDistrict {
  final int id, placeCount;
  final String areaCode, name;
  final bool statisticalUnitOnly;
  const MalaysiaDistrict(this.id, this.areaCode, this.name,
    this.placeCount, this.statisticalUnitOnly);
  factory MalaysiaDistrict.fromJson(Map<String, dynamic> j) => MalaysiaDistrict(
    int.tryParse((j['id'] ?? '').toString()) ?? 0,
    (j['area_code'] ?? '').toString(),
    (j['name'] ?? '').toString(),
    int.tryParse((j['place_count'] ?? '').toString()) ?? 0,
    j['statistical_unit_only'] == true,
  );
}

const _cream = Color(0xFFFFEDC9);
const _gold = Color(0xFFFFD270);
const _blue = Color(0xFF60D6E2);
const _mint = Color(0xFF63F0D1);
const _ink = Color(0xFF092337);
const _colors = <Color>[
  Color(0xFF55D8D1), Color(0xFFFCB470), Color(0xFF95B9EF),
  Color(0xFF82DAAA), Color(0xFFF4CE73), Color(0xFFC0A6F4),
  Color(0xFFFFA5A1), Color(0xFF63C8ED),
];

// LESSON 03.3: Only destinations with verified, credited images get real photos.
// The other places intentionally retain their original atlas illustrations.
class _TravelPhoto {
  final String url, caption, credit, commonsUrl;
  const _TravelPhoto(this.url, this.caption, this.credit, this.commonsUrl);
}

const _bakoPhotos = <_TravelPhoto>[
  _TravelPhoto(
    'https://thumb.wikimedia.org/wikipedia/commons/thumb/d/d3/Bako_Sea_stack.jpg/960px-Bako_Sea_stack.jpg',
    'Iconic coastal sea stack', 'SarawakTourism · CC BY-SA 4.0',
    'https://commons.wikimedia.org/wiki/File:Bako_Sea_stack.jpg',
  ),
  _TravelPhoto(
    'https://thumb.wikimedia.org/wikipedia/commons/thumb/7/75/Beach_outside_park_HQ_at_Bako_NP.jpg/1280px-Beach_outside_park_HQ_at_Bako_NP.jpg',
    'Beach near park headquarters', 'Sgroey · CC BY 4.0',
    'https://commons.wikimedia.org/wiki/File:Beach_outside_park_HQ_at_Bako_NP.jpg',
  ),
  _TravelPhoto(
    'https://thumb.wikimedia.org/wikipedia/commons/thumb/5/52/Proboscis_monkey_%28Bako_National_Park%2C_July_2025%29.jpg/1280px-Proboscis_monkey_%28Bako_National_Park%2C_July_2025%29.jpg',
    'Proboscis monkey in Bako', 'Apocru · CC BY-SA 4.0',
    'https://commons.wikimedia.org/wiki/File:Proboscis_monkey_(Bako_National_Park,_July_2025).jpg',
  ),
];

Color _areaAccent(String code) {
  final sum = code.codeUnits.fold<int>(0, (a, b) => a + b);
  return _colors[sum % _colors.length];
}

IconData _categoryIcon(String category) {
  switch (category.toLowerCase()) {
    case 'beaches': return Icons.beach_access_rounded;
    case 'nature': return Icons.forest_rounded;
    case 'food': return Icons.ramen_dining_rounded;
    case 'culture': return Icons.museum_rounded;
    case 'adventure': return Icons.hiking_rounded;
    default: return Icons.location_city_rounded;
  }
}

class _AtlasArt extends StatelessWidget {
  final String keyName;
  final String category;
  final double height;
  const _AtlasArt({required this.keyName, required this.category,
    required this.height});

  @override
  Widget build(BuildContext context) {
    final accent = _areaAccent(keyName);
    return ClipRRect(
      borderRadius: BorderRadius.circular(19),
      child: SizedBox(
        height: height, width: double.infinity,
        child: Stack(fit: StackFit.expand, children: [
          DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(
            begin: Alignment.topLeft, end: Alignment.bottomRight,
            colors: [accent.withValues(alpha: .74), const Color(0xFF12556B), _ink],
          ))),
          CustomPaint(painter: _AtlasArtPainter(category)),
          Positioned(top: 12, right: 12, child: Container(
            decoration: BoxDecoration(
              color: const Color(0xC4092133),
              borderRadius: BorderRadius.circular(13),
              border: Border.all(color: Colors.white30),
            ),
            padding: const EdgeInsets.all(9),
            child: Icon(_categoryIcon(category), color: _gold, size: 25),
          )),
          Positioned(bottom: 11, left: 14,
            child: Text('CERITA  /  MALAYSIA', style: TextStyle(
              color: Colors.white.withValues(alpha: .8),
              fontSize: 9, fontWeight: FontWeight.w900, letterSpacing: 1.3,
            )),
          ),
        ]),
      ),
    );
  }
}

class _AtlasArtPainter extends CustomPainter {
  final String category;
  const _AtlasArtPainter(this.category);
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    canvas.drawCircle(Offset(w * .25, h * .29), h * .16,
      Paint()..color = const Color(0xCFFFF2D4));
    if (category == 'Beaches') {
      final waves = Path()..moveTo(0, h * .62)
        ..quadraticBezierTo(w * .37, h * .49, w * .66, h * .68)
        ..quadraticBezierTo(w * .82, h * .72, w, h * .59)
        ..lineTo(w, h)..lineTo(0, h)..close();
      canvas.drawPath(waves, Paint()..color = const Color(0xFF0E86A3));
      final beach = Path()..moveTo(0, h * .86)
        ..quadraticBezierTo(w * .51, h * .74, w, h * .89)
        ..lineTo(w,h)..lineTo(0,h)..close();
      canvas.drawPath(beach, Paint()..color = const Color(0xFFEED6AE));
    } else {
      final ridge = Path()..moveTo(0,h*.78)..lineTo(w*.19,h*.49)
        ..lineTo(w*.40,h*.75)..lineTo(w*.64,h*.32)
        ..lineTo(w,h*.78)..lineTo(w,h)..lineTo(0,h)..close();
      canvas.drawPath(ridge, Paint()..color = const Color(0xFF1B5968));
      final front = Path()..moveTo(0,h*.81)
        ..quadraticBezierTo(w*.4,h*.68,w*.67,h*.84)
        ..quadraticBezierTo(w*.86,h*.89,w,h*.76)
        ..lineTo(w,h)..lineTo(0,h)..close();
      canvas.drawPath(front, Paint()..color = const Color(0xFF07384A));
      if (category == 'City' || category == 'Culture' || category == 'Food') {
        final paint = Paint()..color = const Color(0xDD062B42);
        for (var i=0; i<9; i++) {
          final bh=h*(.12+((i*3)%5)*.045);
          canvas.drawRect(Rect.fromLTWH(w*i/8.4,h*.81-bh,w*.066,bh+h*.2),paint);
        }
      }
    }
  }
  @override
  bool shouldRepaint(covariant _AtlasArtPainter old) => old.category != category;
}

class ExploreMalaysiaScreen extends StatefulWidget {
  final String initialSearch;
  final String initialCategory;
  final List<String> interests;
  const ExploreMalaysiaScreen({super.key, this.initialSearch='',
    this.initialCategory='All', this.interests=const []});

  @override
  State<ExploreMalaysiaScreen> createState() => _ExploreMalaysiaScreenState();
}

class _ExploreMalaysiaScreenState extends State<ExploreMalaysiaScreen> {
  final _searchController = TextEditingController();
  List<MalaysiaArea> _areas = [];
  List<MalaysiaDistrict> _districts = [];
  int _districtId = 0;
  List<MalaysiaDestination> _places = [];
  bool _loading = true, _showAll = false, _showAttractions = false;
  String? _error;
  String _areaCode = '';
  String _region = 'All';
  String _category = 'All';
  String _search = '';
  static const _categories = ['All','Nature','Beaches','Food','Culture',
    'Adventure','Photography'];

  @override
  void initState() {
    super.initState();
    _search = widget.initialSearch;
    _category = widget.initialCategory;
    _searchController.text = _search;
    _loadAtlas();
  }

  @override
  void didUpdateWidget(covariant ExploreMalaysiaScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialSearch != oldWidget.initialSearch ||
        widget.initialCategory != oldWidget.initialCategory) {
      _search = widget.initialSearch;
      _category = widget.initialCategory;
      _searchController.text = _search;
      _areaCode = '';
      _districtId = 0;
      _showAll = false;
    }
  }

  @override
  void dispose() { _searchController.dispose(); super.dispose(); }

  Future<void> _loadAtlas() async {
    if (mounted) setState(() { _loading = true; _error = null; });
    try {
      final responses = await Future.wait([
        ApiService.instance.destinationAreas(),
        ApiService.instance.destinationList(),
        ApiService.instance.destinationDistricts(),
      ]);
      final areas = (responses[0]['areas'] as List).map((item) =>
        MalaysiaArea.fromJson(Map<String,dynamic>.from(item as Map))).toList();
      final places = (responses[1]['destinations'] as List).map((item) =>
        MalaysiaDestination.fromJson(Map<String,dynamic>.from(item as Map))).toList();
      final districts = (responses[2]['districts'] as List).map((item) =>
        MalaysiaDistrict.fromJson(Map<String,dynamic>.from(item as Map))).toList();
      if (mounted) setState(() {
        _areas = areas; _places = places; _districts = districts;
      });
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    } finally { if (mounted) setState(() => _loading = false); }
  }

  int _match(MalaysiaDestination destination) =>
    destination.tags.where((tag) => widget.interests.contains(tag)).length;

  List<MalaysiaArea> get _visibleAreas => _areas.where((a) =>
    _region == 'All' || a.region == _region).toList();

  List<MalaysiaDistrict> get _visibleDistricts => _districts.where(
    (d) => d.areaCode == _areaCode).toList();

  List<MalaysiaDestination> get _filtered {
    final term = _search.toLowerCase().trim();
    final byCode = {for (final a in _areas) a.code: a};
    final filtered = _places.where((d) {
      final area = byCode[d.areaCode];
      return (_areaCode.isEmpty || d.areaCode == _areaCode) &&
        (_districtId == 0 || d.districtId == _districtId) &&
        (_region == 'All' || area?.region == _region) &&
        (_category == 'All' || d.tags.contains(
          _category == 'Beaches' ? 'beach' : _category.toLowerCase())) &&
        (term.isEmpty || '${d.title} ${d.locality} ${d.state} ${d.category}'
          .toLowerCase().contains(term));
    }).toList();
    filtered.sort((a,b) {
      final score=_match(b).compareTo(_match(a));
      return score == 0 ? a.title.compareTo(b.title) : score;
    });
    return filtered;
  }

  Future<void> _open(MalaysiaDestination destination) async {
    await Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => DestinationDetailsScreen(slug: destination.slug),
    ));
  }

  // CERITA Module 01: hotel booking is the main Explore action.
  void _openAreaHotels(MalaysiaArea area, {MalaysiaDistrict? district}) {
    Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => CeritaHotelBrowserScreen(
        areaCode: area.code, areaName: area.name,
        districtId: district?.id, districtName: district?.name,
        initialJourney: widget.interests.isEmpty ? 'nature' : widget.interests.first,
      ),
    ));
  }

  void _openHotelBrowser(MalaysiaDestination place) {
    Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => CeritaHotelBrowserScreen(
        areaCode: place.areaCode, areaName: place.state,
        destinationSlug: place.slug, destinationTitle: place.title,
        locality: place.locality,
        districtId: place.districtId, districtName: place.districtName,
        initialJourney: widget.interests.isEmpty ? 'nature' : widget.interests.first,
      ),
    ));
  }

  @override
  Widget build(BuildContext context) {
    if (_loading && _areas.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null && _areas.isEmpty) {
      return Center(child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Icon(Icons.cloud_off_rounded, color: _mint, size: 45),
          const SizedBox(height: 12),
          Text('Could not load the Malaysia Atlas', style:
              Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 9),
          Text(_error!, textAlign: TextAlign.center),
          const SizedBox(height: 12),
          FilledButton(onPressed: _loadAtlas, child: const Text('Try again')),
          const SizedBox(height: 12),
          const Text('Check Node.js, MySQL, and run lesson03_all_malaysia.sql.',
            textAlign: TextAlign.center,
            style: TextStyle(color: TravelColors.muted, fontSize: 12)),
        ]),
      ));
    }
    final places = _filtered;
    final displayed = (_showAll || _areaCode.isNotEmpty ||
        _search.isNotEmpty || _category != 'All')
      ? places : places.take(12).toList();
    return RefreshIndicator(
      onRefresh: _loadAtlas,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(18,18,18,34),
        children: [
          Container(
            padding: const EdgeInsets.fromLTRB(22,24,22,24),
            decoration: BoxDecoration(
              gradient: const LinearGradient(colors: [Color(0xFF153E51),_ink]),
              borderRadius: BorderRadius.circular(26),
              border: Border.all(color: const Color(0xFF426678)),
            ),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(children: [
                  const Icon(Icons.auto_stories_rounded, color: _gold, size: 21),
                  const SizedBox(width: 9),
                  const Text('CERITA  /  THE MALAYSIA ATLAS',
                    style: TextStyle(color: _gold, fontSize: 11,
                      letterSpacing: 1.5, fontWeight: FontWeight.w900)),
                ]),
                const SizedBox(height: 14),
                const Text('16 places to begin.\nEndless stories to tell.',
                  style: TextStyle(fontSize: 29, height: 1.18,
                    color: Colors.white, fontWeight: FontWeight.w900)),
                const SizedBox(height: 10),
                Text('${_areas.length} states & federal territories · '
                  '${_places.length} starter destinations',
                  style: const TextStyle(color: Color(0xFFC9DAE1),fontSize: 12)),
              ]),
          ),
          const SizedBox(height: 20),
          if (_showAttractions) TextField(
            controller: _searchController,
            onChanged: (v) => setState(() { _search = v; _showAll=false; }),
            textInputAction: TextInputAction.search,
            decoration: const InputDecoration(
              hintText: 'Search attraction stories...',
              prefixIcon: Icon(Icons.search_rounded),
            ),
          ),
          const SizedBox(height: 19),
          const Text('WHERE DO YOU WANT TO GO?', style: TextStyle(
            color: _mint, letterSpacing: 1.7, fontSize: 11,
            fontWeight: FontWeight.w900)),
          const SizedBox(height: 10),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final item in ['All','Peninsular','Borneo'])
              ChoiceChip(label: Text(item == 'Borneo' ? 'Sabah · Sarawak · Labuan' :
                item == 'Peninsular' ? 'Peninsular Malaysia' : 'All Malaysia'),
                selected: _region == item,
                onSelected: (_) => setState(() {
                  _region = item; _areaCode = ''; _districtId = 0; _showAll = false;
                }),
              ),
          ]),
          const SizedBox(height: 14),
          LayoutBuilder(builder: (context, constraints) {
            final count = constraints.maxWidth >= 1150 ? 5 :
              constraints.maxWidth >= 750 ? 4 :
              constraints.maxWidth >= 480 ? 3 : 2;
            return GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: _visibleAreas.length,
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: count, mainAxisExtent: 116,
                crossAxisSpacing: 9, mainAxisSpacing: 9),
              itemBuilder: (_, i) => _areaCard(_visibleAreas[i]),
            );
          }),
          // Districts are displayed even when there are no seeded attractions.
          if (_areaCode.isNotEmpty) ...[
            const SizedBox(height: 18),
            Text('DISTRICTS / DAERAH (${_visibleDistricts.length})',
              style: const TextStyle(color: _gold, fontSize: 12,
                fontWeight: FontWeight.w900)),
            const SizedBox(height: 6),
            const Text('Tap a district to update the hotel cards below. Some districts have no catalogued hotels yet.',
              style: TextStyle(color: TravelColors.muted,fontSize: 11)),
            const SizedBox(height: 10),
            Wrap(spacing: 7, runSpacing: 8, children: [
              ChoiceChip(label: const Text('All districts'),
                selected: _districtId == 0,
                onSelected: (_) => setState(() => _districtId = 0)),
              for (final district in _visibleDistricts)
                ChoiceChip(
                  label: Text(district.name),
                  selected: _districtId == district.id,
                  onSelected: (_) {
                    setState(() {
                      _districtId = district.id;
                      _showAll = false;
                    });
                    // Filter the hotel cards below without opening a new screen.
                  },
                ),
            ]),
            if (_visibleDistricts.any((d) => d.statisticalUnitOnly))
              const Padding(padding: EdgeInsets.only(top: 7),
                child: Text('This state or federal territory is one '
                  'statistical unit. Cities, precincts and neighborhoods '
                  'can be added as a separate browsing level later.',
                  style: TextStyle(color: TravelColors.muted,fontSize: 11))),
          ],
          // CERITA MODULE01 INLINE HOTELS v1
          const SizedBox(height: 23),
          Row(children:[
            Expanded(child:Text(_areaCode.isEmpty ? 'Discover hotels' :
              'Hotels in ${_districtId == 0 ? _areas.firstWhere((a)=>a.code==_areaCode).name : _visibleDistricts.firstWhere((d)=>d.id==_districtId).name}',
              style:const TextStyle(fontWeight:FontWeight.w900,fontSize:23))),
            if(_areaCode.isNotEmpty) TextButton(onPressed:()=>setState((){
              _areaCode='';_districtId=0;_showAttractions=false;
            }),child:const Text('All states')),
          ]),
          const SizedBox(height:9),
          if(_areaCode.isEmpty)Container(padding:const EdgeInsets.all(21),
            decoration:BoxDecoration(color:TravelColors.card,
              borderRadius:BorderRadius.circular(20),
              border:Border.all(color:TravelColors.border)),
            child:const Row(children:[
              Icon(Icons.hotel_rounded,color:_mint,size:29),
              SizedBox(width:13),
              Expanded(child:Text('Select a state above to see hotel cards here. Then choose a district to narrow the results.',
                style:TextStyle(color:Colors.white70,height:1.5))),
            ]))
          else CeritaInlineHotelResults(
            areaCode:_areaCode,
            areaName:_areas.firstWhere((a)=>a.code==_areaCode).name,
            districtId:_districtId==0?null:_districtId,
            districtName:_districtId==0?null:_visibleDistricts.firstWhere((d)=>d.id==_districtId).name,
            initialJourney:widget.interests.isEmpty?'nature':widget.interests.first,
          ),
          const SizedBox(height:17),
          OutlinedButton.icon(
            icon:Icon(_showAttractions ? Icons.expand_less_rounded : Icons.auto_stories_rounded),
            onPressed:()=>setState(()=>_showAttractions=!_showAttractions),
            label:Text(_showAttractions ? 'Hide attraction stories' : 'Show attraction stories (optional)'),
          ),
          if(_showAttractions)...[
            const SizedBox(height:16),
            const Text('Attractions & destination stories',
              style:TextStyle(fontWeight:FontWeight.w900,fontSize:19)),
            const SizedBox(height:12),
          SizedBox(height: 42, child: ListView(scrollDirection: Axis.horizontal,
            children: _categories.map((category) => Padding(
              padding: const EdgeInsets.only(right: 8),
              child: ChoiceChip(
                label: Text(category), selected: _category == category,
                onSelected: (_) => setState(() {
                  _category = category; _showAll=false;
                }),
              ),
            )).toList(),
          )),
          const SizedBox(height: 14),
          Text('${places.length} places found • matched interests appear first',
            style: const TextStyle(color: TravelColors.muted, fontSize: 12)),
          const SizedBox(height: 14),
          if (places.isEmpty)
            Padding(padding: const EdgeInsets.symmetric(vertical: 36),
              child: Column(children: [
                const Icon(Icons.search_off_rounded, size: 42, color: _mint),
                const SizedBox(height: 12),
                Text(_districtId != 0
                  ? 'No destinations added for this district yet.'
                  : 'No destinations match these filters.'),
                TextButton(onPressed: () => setState(() {
                  _search=''; _searchController.clear();
                  _areaCode=''; _districtId=0; _category='All'; _region='All';
                }), child: const Text('Clear filters')),
              ]))
          else LayoutBuilder(builder: (context, constraints) {
            final cols = constraints.maxWidth >= 1080 ? 4 :
              constraints.maxWidth >= 710 ? 3 :
              constraints.maxWidth >= 430 ? 2 : 1;
            return GridView.builder(
              shrinkWrap: true, physics: const NeverScrollableScrollPhysics(),
              itemCount: displayed.length,
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: cols, mainAxisExtent: 284,
                mainAxisSpacing: 12, crossAxisSpacing: 12),
              itemBuilder: (_, i) => _destinationCard(displayed[i]),
            );
          }),
          if (!_showAll && _areaCode.isEmpty && _search.isEmpty &&
              _category == 'All' && places.length > 12) ...[
            const SizedBox(height: 18),
            OutlinedButton.icon(onPressed: () => setState(() => _showAll = true),
              icon: const Icon(Icons.expand_more_rounded),
              label: Text('Show all ${places.length} destinations')),
          ],
          ],
          const SizedBox(height:18),
          const Text('Hotel listings come from the CERITA MySQL catalogue. Rates, ratings, facilities and photos are shown only when recorded. Real availability and bookings are not confirmed.',
            style:TextStyle(color:TravelColors.muted,fontSize:11,height:1.55),
            textAlign:TextAlign.center),
        ],
      ),
    );
  }

  Widget _areaCard(MalaysiaArea area) {
    final accent=_areaAccent(area.code);
    final selected=_areaCode==area.code;
    return Material(
      color: selected ? const Color(0xFF1A5562) : TravelColors.card,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: () => setState(() { _areaCode=selected?'':area.code; _districtId=0; _showAll=false; _showAttractions=false; }),
        child: Container(padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(18),
            border: Border.all(color: selected ? _gold : TravelColors.border,
              width: selected ? 1.7 : 1)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              Row(mainAxisAlignment: MainAxisAlignment.spaceBetween,children: [
                Icon(area.region == 'Borneo' ? Icons.terrain_rounded :
                  Icons.place_rounded,color: accent, size: 26),
                Icon(selected ? Icons.check_circle_rounded :
                  Icons.arrow_outward_rounded,
                  color: selected ? _gold : Colors.white38,size: 17),
              ]),
              Text(area.name, maxLines: 2, overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: Colors.white,
                  fontWeight: FontWeight.w900,fontSize: 13)),
              Text(area.type == 'State' ? 'STATE' : 'FEDERAL TERRITORY',
                style: const TextStyle(color: TravelColors.muted,
                  fontSize: 9, letterSpacing: .8)),
            ])),
      ),
    );
  }

  Widget _destinationCard(MalaysiaDestination place) {
    final matches=_match(place);
    return Material(
      color: TravelColors.card, borderRadius: BorderRadius.circular(22),
      child: InkWell(
        borderRadius: BorderRadius.circular(22),
        onTap: () => _openHotelBrowser(place),
        child: Container(padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(22),
            border: Border.all(color: TravelColors.border)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start,children: [
            _AtlasArt(keyName: place.areaCode,category: place.category,height: 140),
            const SizedBox(height: 11),
            Text(place.title,maxLines: 1,overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w900)),
            const SizedBox(height: 5),
            Text('${place.districtName ?? place.locality} · ${place.state}',maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: TravelColors.muted,fontSize: 11)),
            const Spacer(),
            Row(children: [
              Expanded(child: Text(place.category.toUpperCase(),
                style: const TextStyle(fontWeight: FontWeight.w900,
                  fontSize: 10,color: _mint,letterSpacing: .7))),
              if (matches>0) Tooltip(message: '$matches matching interests',
                child: Row(children: [
                  const Icon(Icons.auto_awesome_rounded,color:_gold,size:14),
                  Text(' $matches',style: const TextStyle(
                    color:_gold,fontSize:11,fontWeight:FontWeight.w700)),
                ])),
              const SizedBox(width: 4),
              IconButton(
                tooltip: 'Read destination story',
                onPressed: () => _open(place),
                icon: const Icon(Icons.menu_book_rounded, color: _gold, size: 21),
              ),
              const Icon(Icons.arrow_forward_rounded,color: _mint,size:18),
            ]),
          ])),
      ),
    );
  }
}

class DestinationDetailsScreen extends StatefulWidget {
  final String slug;
  const DestinationDetailsScreen({super.key, required this.slug});

  @override
  State<DestinationDetailsScreen> createState() => _DestinationDetailsScreenState();
}

class _DestinationDetailsScreenState extends State<DestinationDetailsScreen> {
  MalaysiaDestination? _place;
  String? _error;
  bool _loading = true;
  bool _showFullStory = false;
  int _postcard = 0;
  final PageController _postcardController = PageController();

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _postcardController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final response = await ApiService.instance.destinationDetail(widget.slug);
      final place = MalaysiaDestination.fromJson(
        Map<String, dynamic>.from(response['destination'] as Map),
      );
      if (!mounted) return;
      setState(() {
        _place = place;
        _showFullStory = false;
        _postcard = 0;
      });
      if (_postcardController.hasClients) _postcardController.jumpToPage(0);
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _copyLocation(MalaysiaDestination place) async {
    final text = '${place.title}, ${place.locality}, ${place.state}, Malaysia';
    await Clipboard.setData(ClipboardData(text: text));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Location copied. Paste it into your maps app.')),
    );
  }

  Future<void> _openWebAddress(String url) async {
    try {
      final ok = await launchUrl(Uri.parse(url), mode: LaunchMode.platformDefault);
      if (!ok && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not open the website on this device.')),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not open the website. Check your connection.')),
        );
      }
    }
  }

  void _openMaps(MalaysiaDestination place) {
    final query = [place.title, place.districtName ?? place.locality,
      place.state, 'Malaysia'].where((x) => x.isNotEmpty).join(', ');
    final url = Uri.https('www.google.com', '/maps/search/', {
      'api': '1', 'query': query,
    });
    _openWebAddress(url.toString());
  }

  // Lesson 04: Find hotels near the selected destination's district/town.
  void _openHotels(MalaysiaDestination place) {
    Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => CeritaHotelBrowserScreen(
        areaCode: place.areaCode,
        areaName: place.state,
        destinationSlug: place.slug,
        destinationTitle: place.title,
        locality: place.locality,
        districtId: place.districtId, districtName: place.districtName,
      ),
    ));
  }

  void _openState(MalaysiaDestination place) {
    Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => Scaffold(
        appBar: AppBar(title: Text('Explore ${place.state}')),
        body: ExploreMalaysiaScreen(initialSearch: place.state),
      ),
    ));
  }

  void _openSimilar(MalaysiaDestination place) {
    const allowed = ['Nature', 'Beaches', 'Food', 'Culture', 'Adventure', 'Photography'];
    final category = allowed.contains(place.category) ? place.category : 'All';
    Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => Scaffold(
        appBar: AppBar(title: const Text('More travel stories')),
        body: ExploreMalaysiaScreen(
          initialCategory: category,
          interests: place.tags,
        ),
      ),
    ));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: TravelColors.background,
      appBar: AppBar(
        backgroundColor: TravelColors.background2,
        foregroundColor: Colors.white,
        title: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('CERITA', style: TextStyle(
              fontWeight: FontWeight.w900, color: _gold,
              letterSpacing: 2.5, fontSize: 12,
            )),
            Text('Destination notebook', style: TextStyle(fontSize: 14)),
          ],
        ),
        actions: [
          if (_place != null)
            IconButton(
              tooltip: 'Copy destination location',
              onPressed: () => _copyLocation(_place!),
              icon: const Icon(Icons.copy_all_rounded),
            ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? _errorState()
              : _place == null
                  ? const Center(child: Text('Destination not found.'))
                  : _detail(_place!),
    );
  }

  Widget _errorState() => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        const Icon(Icons.wifi_off_rounded, color: _mint, size: 44),
        const SizedBox(height: 12),
        const Text('This travel story could not be loaded',
          textAlign: TextAlign.center,
          style: TextStyle(fontWeight: FontWeight.w900, fontSize: 18)),
        const SizedBox(height: 8),
        Text(_error!, textAlign: TextAlign.center,
          style: const TextStyle(color: TravelColors.muted)),
        const SizedBox(height: 16),
        FilledButton.icon(
          onPressed: _load, icon: const Icon(Icons.refresh_rounded),
          label: const Text('Try again'),
        ),
      ]),
    ),
  );

  Widget _detail(MalaysiaDestination place) {
    return LayoutBuilder(builder: (context, constraints) {
      final wide = constraints.maxWidth >= 900;
      return ListView(
        padding: EdgeInsets.fromLTRB(wide ? 32 : 16, 22, wide ? 32 : 16, 45),
        children: [
          Center(child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1200),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              _breadcrumbs(place),
              const SizedBox(height: 18),
              if (wide)
                Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Expanded(flex: 12, child: _gallery(place, 460)),
                  const SizedBox(width: 24),
                  Expanded(flex: 10, child: _intro(place)),
                ])
              else ...[
                _gallery(place, 330),
                const SizedBox(height: 18),
                _intro(place),
              ],
              const SizedBox(height: 18),
              _visitorPanel(place),
              const SizedBox(height: 26),
              _sectionHeader('EXPLORE THE STORY', 'A little more about this place'),
              const SizedBox(height: 12),
              if (wide)
                Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Expanded(flex: 12, child: _story(place)),
                  const SizedBox(width: 20),
                  Expanded(flex: 10, child: _tipCard(place)),
                ])
              else ...[
                _story(place),
                const SizedBox(height: 16),
                _tipCard(place),
              ],
              const SizedBox(height: 28),
              _sectionHeader('TRAVEL MOODS', 'What makes this place special'),
              const SizedBox(height: 12),
              _tagPanel(place),
              const SizedBox(height: 28),
              _actionPanel(place),
              const SizedBox(height: 20),
              _accuracyNote(place),
            ]),
          )),
        ],
      );
    });
  }

  Widget _breadcrumbs(MalaysiaDestination place) => Wrap(
    crossAxisAlignment: WrapCrossAlignment.center,
    spacing: 6,
    runSpacing: 4,
    children: [
      const Icon(Icons.auto_stories_rounded, color: _gold, size: 17),
      const Text('THE MALAYSIA ATLAS', style: TextStyle(
        fontSize: 10, letterSpacing: 1.8,
        color: _gold, fontWeight: FontWeight.w900,
      )),
      const Icon(Icons.chevron_right_rounded, size: 15, color: Colors.white54),
      Text(place.state, style: const TextStyle(color: Colors.white70, fontSize: 11)),
      if (place.districtName != null && place.districtName!.isNotEmpty) ...[
        const Icon(Icons.chevron_right_rounded, size: 15, color: Colors.white54),
        Text(place.districtName!, style: const TextStyle(
          color: Colors.white70, fontSize: 11)),
      ],
    ],
  );

  Widget _gallery(MalaysiaDestination place, double height) {
    final headings = [
      'A PLACE TO DISCOVER',
      'FOLLOW YOUR CURIOSITY',
      'YOUR NEXT CHAPTER',
    ];
    final titles = place.slug == 'bako-national-park'
        ? ['Bako National Park', 'Coastal landscapes', 'Wildlife encounters']
        : [place.title, place.category, place.state];
    final captions = place.slug == 'bako-national-park'
        ? _bakoPhotos.map((photo) => photo.caption).toList()
        : [place.locality, 'Explore the story behind the destination',
            'Make memories, your way'];
    return Column(children: [
      Container(
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(26),
          border: Border.all(color: _gold.withValues(alpha: .42), width: 1.5),
        ),
        height: height,
        child: PageView.builder(
          controller: _postcardController,
          itemCount: 3,
          onPageChanged: (value) => setState(() => _postcard = value),
          itemBuilder: (context, index) => Stack(fit: StackFit.expand, children: [
            if (place.slug == 'bako-national-park')
              Image.network(
                _bakoPhotos[index].url,
                fit: BoxFit.cover,
                loadingBuilder: (context, child, progress) => progress == null
                    ? child
                    : Stack(fit: StackFit.expand, children: [
                        _AtlasArt(keyName: '${place.areaCode}-$index',
                          category: place.category, height: height),
                        const Center(child: CircularProgressIndicator()),
                      ]),
                errorBuilder: (context, error, stack) =>
                    _AtlasArt(keyName: '${place.areaCode}-$index',
                      category: place.category, height: height),
              )
            else
              _AtlasArt(keyName: '${place.areaCode}-$index',
                category: place.category, height: height),
            DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(
              begin: Alignment.topCenter, end: Alignment.bottomCenter,
              colors: [Colors.black.withValues(alpha: .25),
                Colors.transparent, Colors.black.withValues(alpha: .76)],
              stops: const [0, .36, 1],
            ))),
            Positioned(left: 20, top: 18,
              child: Container(padding: const EdgeInsets.symmetric(
                horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: _ink.withValues(alpha: .84),
                  border: Border.all(color: Colors.white24),
                  borderRadius: BorderRadius.circular(30),
                ),
                child: Text('${place.slug == 'bako-national-park' ? 'PHOTO' : 'POSTCARD'} 0${index + 1} / 03',
                  style: const TextStyle(color: _cream,
                    letterSpacing: 1.4, fontSize: 10, fontWeight: FontWeight.w900)),
              ),
            ),
            Positioned(right: 18, top: 20,
              child: Transform.rotate(angle: .13,
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    border: Border.all(color: _cream, width: 2),
                    borderRadius: BorderRadius.circular(50),
                    color: _ink.withValues(alpha: .53),
                  ),
                  child: const Column(mainAxisSize: MainAxisSize.min, children: [
                    Icon(Icons.flight_takeoff_rounded, color: _cream, size: 18),
                    Text('MY', style: TextStyle(color: _cream,
                      fontSize: 10, fontWeight: FontWeight.w900)),
                  ]),
                ),
              )),
            Positioned(left: 22, right: 22, bottom: 28,
              child: Column(crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min, children: [
                  Text(headings[index], style: const TextStyle(color: _gold,
                    fontSize: 10, fontWeight: FontWeight.w900, letterSpacing: 1.8)),
                  const SizedBox(height: 6),
                  Text(titles[index], maxLines: 2, overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: Colors.white,
                      fontSize: height >= 400 ? 35 : 28,
                      fontWeight: FontWeight.w900, height: 1.12)),
                  const SizedBox(height: 8),
                  Text(captions[index], maxLines: 2,
                    style: const TextStyle(color: Colors.white, fontSize: 13)),
                ])),
          ]),
        ),
      ),
      const SizedBox(height: 10),
      Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        IconButton(
          tooltip: 'Previous postcard',
          onPressed: _postcard == 0 ? null : () => _postcardController.previousPage(
            duration: const Duration(milliseconds: 320), curve: Curves.easeOutCubic),
          icon: const Icon(Icons.chevron_left_rounded),
        ),
        for (var i = 0; i < 3; i++)
          AnimatedContainer(
            duration: const Duration(milliseconds: 250),
            margin: const EdgeInsets.symmetric(horizontal: 4),
            width: _postcard == i ? 23 : 8,
            height: 8,
            decoration: BoxDecoration(
              color: _postcard == i ? _gold : Colors.white24,
              borderRadius: BorderRadius.circular(20),
            ),
          ),
        IconButton(
          tooltip: 'Next postcard',
          onPressed: _postcard == 2 ? null : () => _postcardController.nextPage(
            duration: const Duration(milliseconds: 320), curve: Curves.easeOutCubic),
          icon: const Icon(Icons.chevron_right_rounded),
        ),
      ]),
      if (place.slug == 'bako-national-park')
        TextButton.icon(
          onPressed: () => _openWebAddress(_bakoPhotos[_postcard].commonsUrl),
          icon: const Icon(Icons.photo_camera_outlined, size: 16),
          label: Text('Photo: ${_bakoPhotos[_postcard].credit} · View license'),
        )
      else
        const Text('Illustrated postcards · Verified photos are not available yet',
          textAlign: TextAlign.center,
          style: TextStyle(color: TravelColors.muted, fontSize: 11)),
    ]);
  }

  Widget _intro(MalaysiaDestination place) => Container(
    padding: const EdgeInsets.all(23),
    decoration: BoxDecoration(
      color: TravelColors.card,
      borderRadius: BorderRadius.circular(25),
      border: Border.all(color: TravelColors.border),
    ),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        const Icon(Icons.place_rounded, color: _mint, size: 17),
        const SizedBox(width: 7),
        Flexible(child: Text('${place.state.toUpperCase()} · MALAYSIA',
          style: const TextStyle(color: _mint, letterSpacing: 1.4,
            fontSize: 11, fontWeight: FontWeight.w900))),
      ]),
      const SizedBox(height: 13),
      Text(place.title, style: const TextStyle(fontSize: 31,
        height: 1.12, color: Colors.white, fontWeight: FontWeight.w900)),
      const SizedBox(height: 9),
      Text(place.slug == 'bako-national-park'
          ? 'Rainforest trails, remarkable coastal rock formations and wildlife.'
          : place.description.trim().isNotEmpty
              ? place.description.trim()
              : 'Discover what makes this destination worth exploring.',
        maxLines: 3, overflow: TextOverflow.ellipsis,
        style: const TextStyle(color: TravelColors.muted, height: 1.45)),
      const SizedBox(height: 20),
      Wrap(spacing: 8, runSpacing: 8, children: [
        _detailPill(Icons.category_rounded, place.category),
        if (place.locality.isNotEmpty)
          _detailPill(Icons.location_city_rounded, place.locality),
        if (place.districtName != null && place.districtName!.isNotEmpty &&
            place.districtName!.toLowerCase() != place.locality.toLowerCase())
          _detailPill(Icons.map_rounded, place.districtName!),
      ]),
      const SizedBox(height: 24),
      SizedBox(width: double.infinity,
        child: FilledButton.icon(
          onPressed: () => _openMaps(place),
          icon: const Icon(Icons.map_outlined),
          label: const Text('Open location in Google Maps'),
          style: FilledButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 15)),
        )),
      // Lesson 04: accommodation search for this state/district.
      const SizedBox(height: 9),
      SizedBox(width: double.infinity,
        child: OutlinedButton.icon(
          onPressed: () => _openHotels(place),
          icon: const Icon(Icons.hotel_rounded),
          label: const Text('Find nearby hotels'),
        )),
      const SizedBox(height: 9),
      SizedBox(width: double.infinity,
        child: OutlinedButton.icon(
          onPressed: () => _openState(place),
          icon: const Icon(Icons.explore_rounded),
          label: Text('Explore more in ${place.state}'),
        )),
      const SizedBox(height: 9),
      TextButton.icon(
        onPressed: () => _copyLocation(place),
        icon: const Icon(Icons.copy_rounded, size: 17),
        label: const Text('Copy location'),
      ),
    ]),
  );

  Widget _visitorPanel(MalaysiaDestination place) {
    if (place.slug != 'bako-national-park') {
      return Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(color: TravelColors.card,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: TravelColors.border)),
        child: const Row(children: [
          Icon(Icons.info_outline_rounded, color: _gold),
          SizedBox(width: 12),
          Expanded(child: Text('Detailed activities, entry fees and opening hours '
            'are being researched for this destination. View its story and use '
            'Maps to explore its location.',
            style: TextStyle(color: TravelColors.muted, height: 1.5))),
        ]),
      );
    }
    const facts = <(IconData, String, String)>[
      (Icons.hiking_rounded, 'TRAILS',
        'Tanjung Sapi and Telok Pandan Kecil are among the park trails.'),
      (Icons.pets_rounded, 'WILDLIFE',
        'Look out for proboscis monkeys, birds and other forest wildlife. Keep your distance.'),
      (Icons.directions_boat_rounded, 'GETTING THERE',
        'Travel to Bako Village, then take a boat to the park. Check current boat and tide conditions.'),
      (Icons.access_time_rounded, 'VISITOR HOURS',
        'Sarawak Tourism lists 8:00 AM–5:00 PM daily. Confirm before visiting.'),
    ];
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      _sectionHeader('PLAN THE EXPERIENCE', 'What you can do at Bako'),
      const SizedBox(height: 12),
      LayoutBuilder(builder: (context, c) => Wrap(
        spacing: 12, runSpacing: 12,
        children: facts.map((f) => SizedBox(
          width: c.maxWidth >= 750 ? (c.maxWidth - 36) / 4 :
                 c.maxWidth >= 450 ? (c.maxWidth - 12) / 2 : c.maxWidth,
          child: Container(
            padding: const EdgeInsets.all(17),
            decoration: BoxDecoration(color: TravelColors.card,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: TravelColors.border)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Icon(f.$1, color: _mint, size: 26),
              const SizedBox(height: 12),
              Text(f.$2, style: const TextStyle(color: _gold,
                letterSpacing: 1.3, fontWeight: FontWeight.w900, fontSize: 11)),
              const SizedBox(height: 7),
              Text(f.$3, style: const TextStyle(color: _cream,
                height: 1.45, fontSize: 12)),
            ]),
          ),
        )).toList(),
      )),
      const SizedBox(height: 10),
      TextButton.icon(
        onPressed: () => _openWebAddress(
          'https://www.sarawaktourism.com/web/things-to-do/thing-view/nature/national-parks-wildlife-reserves/bako-national-park'),
        icon: const Icon(Icons.open_in_new_rounded, size: 16),
        label: const Text('Read official Sarawak Tourism visitor information'),
      ),
      const Padding(
        padding: EdgeInsets.symmetric(horizontal: 7),
        child: Text('Fees and boat schedules are not quoted here. '
          'Check the park operator before visiting.',
          style: TextStyle(color: TravelColors.muted, fontSize: 11)),
      ),
    ]);
  }

  Widget _detailPill(IconData icon, String value) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
    decoration: BoxDecoration(
      color: _ink.withValues(alpha: .74),
      border: Border.all(color: Colors.white24),
      borderRadius: BorderRadius.circular(30),
    ),
    child: Row(mainAxisSize: MainAxisSize.min, children: [
      Icon(icon, color: _gold, size: 14),
      const SizedBox(width: 6),
      Flexible(child: Text(value, style: const TextStyle(
        color: Colors.white, fontSize: 11, fontWeight: FontWeight.w700))),
    ]),
  );

  Widget _sectionHeader(String kicker, String title) => Column(
    crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(kicker, style: const TextStyle(color: _gold,
        fontSize: 11, letterSpacing: 1.5, fontWeight: FontWeight.w900)),
      const SizedBox(height: 6),
      Text(title, style: const TextStyle(color: Colors.white,
        fontSize: 24, fontWeight: FontWeight.w900)),
    ]);

  Widget _story(MalaysiaDestination place) {
    final story = place.description.trim().isEmpty
        ? 'We are preparing a longer story for this destination.'
        : place.description.trim();
    final expandable = story.length > 170;
    return Container(
      padding: const EdgeInsets.all(21),
      decoration: BoxDecoration(color: TravelColors.card,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: TravelColors.border)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Row(children: [
          Icon(Icons.menu_book_rounded, color: _mint, size: 20),
          SizedBox(width: 8),
          Text('THE STORY', style: TextStyle(color: _mint,
            fontSize: 11, fontWeight: FontWeight.w900, letterSpacing: 1.5)),
        ]),
        const SizedBox(height: 14),
        Text(story,
          maxLines: expandable && !_showFullStory ? 4 : null,
          overflow: expandable && !_showFullStory ? TextOverflow.ellipsis : null,
          style: const TextStyle(color: _cream, fontSize: 15.5, height: 1.75)),
        if (expandable) ...[
          const SizedBox(height: 8),
          TextButton.icon(
            onPressed: () => setState(() => _showFullStory = !_showFullStory),
            icon: Icon(_showFullStory ? Icons.expand_less_rounded :
              Icons.expand_more_rounded),
            label: Text(_showFullStory ? 'Show less' : 'Read the full story'),
          ),
        ],
      ]),
    );
  }

  Widget _tipCard(MalaysiaDestination place) => Container(
    padding: const EdgeInsets.all(22),
    decoration: BoxDecoration(
      gradient: const LinearGradient(colors: [Color(0xFF1A4C57), Color(0xFF0D303F)]),
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: _mint.withValues(alpha: .38)),
    ),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Row(children: [
        Icon(Icons.tips_and_updates_rounded, color: _gold, size: 22),
        SizedBox(width: 9),
        Text('BEFORE YOU GO', style: TextStyle(color: _gold,
          letterSpacing: 1.3, fontWeight: FontWeight.w900, fontSize: 12)),
      ]),
      const SizedBox(height: 14),
      Text(place.visitTip.trim().isEmpty
          ? 'Confirm the latest visitor information with the attraction operator.'
          : place.visitTip.trim(),
        style: const TextStyle(fontSize: 14.5, height: 1.6,
          color: Colors.white)),
      const SizedBox(height: 12),
      const Text('Check operating details before you travel.',
        style: TextStyle(color: TravelColors.muted, fontSize: 11)),
    ]),
  );

  Widget _tagPanel(MalaysiaDestination place) => Container(
    padding: const EdgeInsets.all(18),
    decoration: BoxDecoration(color: TravelColors.card,
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: TravelColors.border)),
    child: Wrap(spacing: 9, runSpacing: 9, children: [
      if (place.tags.isEmpty)
        const Text('Category details coming soon.',
          style: TextStyle(color: TravelColors.muted)),
      for (final tag in place.tags)
        if (tag.isNotEmpty)
          Chip(
            avatar: const Icon(Icons.auto_awesome_rounded, size: 17, color: _gold),
            label: Text(tag == 'beach' ? 'Beaches' :
              '${tag[0].toUpperCase()}${tag.substring(1)}'),
          ),
    ]),
  );

  Widget _actionPanel(MalaysiaDestination place) => Container(
    padding: const EdgeInsets.all(19),
    decoration: BoxDecoration(
      gradient: const LinearGradient(colors: [Color(0xFF153E50), Color(0xFF103040)]),
      borderRadius: BorderRadius.circular(22),
      border: Border.all(color: _gold.withValues(alpha: .35)),
    ),
    child: Wrap(crossAxisAlignment: WrapCrossAlignment.center,
      alignment: WrapAlignment.spaceBetween,
      spacing: 14, runSpacing: 14,
      children: [
        const Column(crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min, children: [
          Text('YOUR STORY CONTINUES', style: TextStyle(color: _gold,
            fontSize: 11, letterSpacing: 1.3, fontWeight: FontWeight.w900)),
          SizedBox(height: 6),
          Text('Discover something similar', style: TextStyle(
            color: Colors.white, fontWeight: FontWeight.w900, fontSize: 18)),
        ]),
        FilledButton.icon(
          onPressed: () => _openSimilar(place),
          icon: const Icon(Icons.travel_explore_rounded),
          label: const Text('More places'),
        ),
      ]),
  );

  Widget _accuracyNote(MalaysiaDestination place) => Container(
    padding: const EdgeInsets.all(15),
    decoration: BoxDecoration(color: Colors.white.withValues(alpha: .05),
      borderRadius: BorderRadius.circular(16)),
    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Icon(Icons.info_outline_rounded, color: _gold, size: 19),
      const SizedBox(width: 10),
      Expanded(child: Text(
        place.slug == 'bako-national-park'
          ? 'Bako photos are attributed to their Wikimedia Commons creators. '
            'Visitor guidance is based on Sarawak Tourism; hours and access '
            'can change. Map search is approximate, not turn-by-turn routing. '
            'No ticket booking is provided in this prototype.'
          : 'This curated destination guide is not a booking service. '
            'Photographs, admission fees, operating hours and live availability '
            'are not yet verified for this destination. Confirm with the operator.',
        style: const TextStyle(color: TravelColors.muted, fontSize: 11, height: 1.55),
      )),
    ]),
  );
}
