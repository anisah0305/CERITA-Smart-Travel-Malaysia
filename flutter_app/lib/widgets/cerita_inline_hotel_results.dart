import 'package:url_launcher/url_launcher.dart';
import 'package:flutter/material.dart';
import '../core/api_service.dart';
import '../screens/cerita_test_booking_screen.dart';

/// Hotels shown DIRECTLY below the selected state/district in Explore.
/// Reuses Module 01.1 authenticated MySQL API. No remote booking providers.
/// Imported hotel ratings and rates may be illustrative; booking is not live.
/// Rates and room choices in this academic app do not confirm availability.
class CeritaInlineHotelResults extends StatefulWidget {
  final String areaCode;
  final String areaName;
  final int? districtId;
  final String? districtName;
  final String initialJourney;

  const CeritaInlineHotelResults({super.key, required this.areaCode,
    required this.areaName, this.districtId, this.districtName,
    this.initialJourney='nature'});

  @override
  State<CeritaInlineHotelResults> createState() => _CeritaInlineHotelResultsState();
}

class _CeritaInlineHotelResultsState extends State<CeritaInlineHotelResults> {
  static const _mint=Color(0xFF65E9CA);
  static const _gold=Color(0xFFF4C976);
  static const _card=Color(0xFF132D3F);
  static const _styles=['nature','adventure','culture','food','beach','city','family','relaxation'];
  // Options are populated from MySQL for the selected state/district.
  // Never show facility types with zero recorded hotels.
  static const _facilityNames = <String,String>{
    'wifi':'Wi-Fi', 'parking':'Parking', 'aircon':'Air conditioning',
    'frontdesk':'Front desk / reception', 'housekeeping':'Housekeeping',
    'bathroom':'Private bathroom', 'pool':'Swimming pool',
    'fitness':'Gym / fitness', 'dining':'Restaurant / dining',
    'meeting':'Meeting facilities', 'shuttle':'Shuttle service',
    'spa':'Spa', 'family':'Family facilities', 'tennis':'Tennis',
    'beach':'Beach access', 'concierge':'Concierge',
  };
  static const _budgetOptions=<int>[30,50,75,100,150,200,250,300,400,500,750,1000,1500,2500,5000,10000];

  final _budget=TextEditingController(text:'250');
  final _search=TextEditingController();
  String _style='nature';
  String _facility='Any facility';
  Map<String,int> _recordedFacilityCounts = {};
  double _minRating=0;
  String _sortMode = 'Recommended';
  bool _showAlternatives=false;
  List<Map<String,dynamic>> _hotels=[];
  bool _loading=false;
  String? _error;
  double? _savedTripBudget;
  int _requestSequence=0;

  @override
  void initState(){
    super.initState();
    final initial=widget.initialJourney.toLowerCase();
    _style=_styles.contains(initial)?initial:(initial=='beaches'?'beach':'nature');
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if(mounted){_findHotels();_loadSavedBudget();}
    });
  }

  @override
  void didUpdateWidget(covariant CeritaInlineHotelResults oldWidget){
    super.didUpdateWidget(oldWidget);
    if(oldWidget.areaCode!=widget.areaCode || oldWidget.districtId!=widget.districtId){
      // Preserve budget, rating and journey. Reset facilities because the
      // chosen facility may not exist in the new district's hotel catalogue.
      _facility='Any facility';
      _recordedFacilityCounts={};
      _findHotels();
    }
  }

  @override
  void dispose(){
    _requestSequence++;
    _budget.dispose();
    _search.dispose();
    super.dispose();
  }

  Future<void> _loadSavedBudget() async {
    try{
      final response=await ApiService.instance.homeData();
      final prefs=response['preferences'];
      if(!mounted || prefs is! Map)return;
      final amount=num.tryParse('${prefs['budget']}');
      if(amount!=null&&amount>=100&&amount<=10000){
        setState(()=>_savedTripBudget=amount.toDouble());
      }
    }catch(_){/* Optional saved travel budget. */}
  }

  Future<void> _findHotels() async {
    final cap=double.tryParse(_budget.text.trim());
    if(cap==null||cap<1||cap>10000){
      ++_requestSequence;
      setState((){_loading=false;_error='Enter a nightly hotel budget from RM1 to RM10,000.';});
      return;
    }
    final request=++_requestSequence;
    setState((){_loading=true;_error=null;_showAlternatives=false;_hotels=[];});
    try{
      final response=await ApiService.instance.ceritaBrowseHotels(
        state:widget.areaCode,hotelCap:cap,journeyStyle:_style,
        districtId:widget.districtId,
        search:_search.text.trim(),
        facility:_facility=='Any facility'?'':_facility,
        // Apply the selected exact hotel star rating on the backend.
        minRating:_minRating,
      );
      if(!mounted||request!=_requestSequence)return;
      final results=response['hotels'];
      final receivedFacilities=response['available_facilities'];
      final counts=<String,int>{};
      if(receivedFacilities is List){
        for(final item in receivedFacilities){
          if(item is! Map) continue;
          final key='${item['key'] ?? ''}';
          final count=int.tryParse('${item['hotel_count'] ?? ''}') ?? 0;
          if(_facilityNames.containsKey(key) && count>0) counts[key]=count;
        }
      }
      final invalidChoice=_facility!='Any facility' && !counts.containsKey(_facility);
      setState((){
        _hotels=results is List ? results.whereType<Map>()
          .map((h){
            final hotel=Map<String,dynamic>.from(h);
            // Do not treat a missing classification as a published star rating.
            if(_minRating>0 && _ratingStars(hotel)!=_minRating){
              hotel['match_status']='alternative';
            }
            return hotel;
          }).toList() : [];
        _recordedFacilityCounts=counts;
        if(invalidChoice) _facility='Any facility';
      });
      // Re-evaluate ranking once when changing state or dataset means the
      // previously selected amenity is not present in this area.
      if(invalidChoice){
        await _findHotels();
      }
    }catch(e){
      if(mounted&&request==_requestSequence)setState(()=>_error='$e');
    }finally{
      if(mounted&&request==_requestSequence)setState(()=>_loading=false);
    }
  }

  double? _number(Object? value) {
    if (value is num) return value.toDouble();
    return double.tryParse(value?.toString() ?? '');
  }

  String _rm(Object? amount) {
    final n = _number(amount);
    return n == null ? '' : 'RM ${n.toStringAsFixed(0)}';
  }

  // Hotel classification is a separate field from guest review scores.
  // Never convert the previous illustrative 10-point score into hotel stars.
  double? _ratingStars(Map<String, dynamic> hotel) {
    final stars = _number(hotel['hotel_star_rating']);
    if (stars == null || !stars.isFinite || stars < 1 || stars > 5) {
      return null;
    }
    return stars;
  }

  // Keep the planning-only number separate from published classifications.
  // The exact star filter continues to use _ratingStars, never this fallback.
  int? _provisionalStars(Map<String, dynamic> hotel) {
    if (_ratingStars(hotel) != null ||
        '${hotel['hotel_id']}' != '455' ||
        hotel['area_code'] != 'kelantan' ||
        hotel['hotel_star_verification_status'] != 'provisional') {
      return null;
    }
    final stars = _number(hotel['provisional_hotel_star_rating']);
    return stars == 1 ? 1 : null;
  }

  String _rating(Map<String, dynamic> hotel) {
    final stars = _ratingStars(hotel) ?? _provisionalStars(hotel);
    return stars == null
        ? 'Hotel stars not available'
        : '${stars == stars.truncateToDouble() ? stars.toStringAsFixed(0) : stars.toStringAsFixed(1)} ${stars == 1 ? 'star' : 'stars'}';
  }

  // Only the explicitly recorded provisional property classification has a note.
  bool _usesIllustrativeRating(Map<String, dynamic> hotel) =>
      _provisionalStars(hotel) != null;

  bool _hasStreetAddress(Map<String, dynamic> hotel) {
    final address = '${hotel['address'] ?? ''}'.trim().toLowerCase();
    if (address.isEmpty) return false;
    if (address == 'n/a' || address == 'unknown') return false;
    return ![
      'not recorded',
      'not verified',
      'not yet verified',
      'not available',
      'unavailable',
      'address pending',
      'address unknown',
      'to be confirmed',
    ].any(address.contains);
  }

  String _addressText(Map<String, dynamic> hotel) {
    if (_hasStreetAddress(hotel)) {
      return '${hotel['address']}'.trim();
    }
    // Never invent a street address. Show the known town/state instead.
    final town = '${hotel['locality'] ?? widget.districtName ?? ''}'.trim();
    final area = widget.areaName.trim();
    return [
      if (town.isNotEmpty) town,
      if (area.isNotEmpty && town.toLowerCase() != area.toLowerCase()) area,
      'Malaysia',
    ].join(', ');
  }

  Widget _ratingInfo(Map<String, dynamic> hotel) {
    if (!_usesIllustrativeRating(hotel)) return const SizedBox.shrink();
    return const Tooltip(
      message: 'Provisional catalogue classification for trip planning; not an official hotel star rating.',
      child: Padding(
        padding: EdgeInsets.only(left: 6),
        child: Icon(Icons.info_outline_rounded,
            size: 15, color: Colors.white70),
      ),
    );
  }

  List<String> _facilityItems(Object? source) {
    if (source is List) {
      return source.map((e) => e.toString().trim())
          .where((e) => e.isNotEmpty).toList();
    }
    if (source is String && source.trim().isNotEmpty) {
      return source.split(RegExp(r'\|\||,'))
          .map((e) => e.trim()).where((e) => e.isNotEmpty).toList();
    }
    return <String>[];
  }

  String _prettyFacility(String value) {
    switch (value.toLowerCase().trim()) {
      case 'wifi': return 'Wi-Fi';
      case 'pool': return 'Swimming pool';
      case 'fitness': return 'Fitness centre';
      case 'dining': return 'Dining';
      case 'meeting': return 'Meeting facilities';
      case 'shuttle': return 'Shuttle service';
      case 'spa': return 'Spa';
      case 'family': return 'Family facilities';
      case 'tennis': return 'Tennis';
      case 'beach': return 'Beach access';
      case 'concierge': return 'Concierge';
      default: return value;
    }
  }

  List<String> _hotelFacilities(Map<String, dynamic> hotel) {
    final all = <String>[
      ..._facilityItems(hotel['facilities']),
      ..._facilityItems(hotel['imported_facilities']),
      ..._facilityItems(hotel['display_facilities']),
    ];
    final seen = <String>{};
    return all.map(_prettyFacility).where((name) {
      final key = name.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');
      return key.isNotEmpty && seen.add(key);
    }).toList();
  }

  /// Show numeric rates; a single booking notice explains their limitations.
  String? _priceLabel(Map<String, dynamic> hotel) {
    final checked = _number(hotel['nightly_rm']);
    if (checked != null && checked > 0) {
      return '${_rm(checked)} / night';
    }
    final estimated = _number(hotel['development_min_room_rm']);
    if (estimated != null && estimated > 0) {
      return 'From ${_rm(estimated)} / night';
    }
    return null;
  }

  /// The API returns checked-price matches first, then estimated planning
  /// matches and finally other hotels. Alternatives are never silent matches.
  String _matchText(Map<String,dynamic> hotel) {
    switch ('${hotel['match_status'] ?? ''}') {
      case 'checked_match': return 'Preference match · checked rate';
      case 'planning_match': return 'Preference match · indicative details';
      case 'alternative': return 'Does not meet all selected preferences';
      default: return 'Compare hotel details';
    }
  }

  Widget _matchBadge(Map<String,dynamic> hotel) {
    final status='${hotel['match_status'] ?? ''}';
    final color=status=='alternative' ? _gold : _mint;
    final rawNotes=hotel['match_notes'];
    final notes=rawNotes is List
      ? rawNotes.map((x)=>x.toString()).where((x)=>x.isNotEmpty).toList()
      : <String>[];
    return Tooltip(
      message: notes.isEmpty
        ? 'Prices and hotel details are indicative unless checked with the property.'
        : notes.join('\n'),
      child:Container(
        padding:const EdgeInsets.symmetric(horizontal:9,vertical:5),
        decoration:BoxDecoration(
          borderRadius:BorderRadius.circular(8),
          color:color.withValues(alpha:.10),
          border:Border.all(color:color.withValues(alpha:.45)),
        ),
        child:Row(mainAxisSize:MainAxisSize.min,children:[
          Icon(status=='alternative'?Icons.info_outline_rounded:
            Icons.tune_rounded,size:13,color:color),
          const SizedBox(width:5),
          Flexible(child:Text(_matchText(hotel),maxLines:1,
            overflow:TextOverflow.ellipsis,
            style:TextStyle(color:color,fontSize:10,fontWeight:FontWeight.w700))),
        ]),
      ),
    );
  }

  Widget _placeholder(double height)=>Container(
    height:height,width:double.infinity,alignment:Alignment.center,
    decoration:BoxDecoration(borderRadius:BorderRadius.circular(14),
      gradient:const LinearGradient(colors:[Color(0xFF24575C),Color(0xFF102E40)])),
    child:const Column(mainAxisAlignment:MainAxisAlignment.center,
      mainAxisSize:MainAxisSize.min,children:[
        Icon(Icons.hotel_rounded,color:_gold,size:40),
      ]));

  Widget _picture(Map<String,dynamic> h,{double height=142}){
    // The backend only returns photo_url when attribution/licence are recorded.
    final uri=Uri.tryParse('${h['photo_url']??''}');
    if(uri==null||uri.scheme!='https'||uri.host.isEmpty)return _placeholder(height);
    return ClipRRect(borderRadius:BorderRadius.circular(14),
      child:Image.network(uri.toString(),height:height,width:double.infinity,
        fit:BoxFit.cover,errorBuilder:(_,__,___)=>_placeholder(height)));
  }

  Widget _recommendationButton(Map<String, dynamic> hotel) {
    final score = _number(hotel['ranking_score']);

    if (score == null ||
        !score.isFinite ||
        score < 0 ||
        score > 100) {
      return const SizedBox.shrink();
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: SizedBox(
        width: double.infinity,
        height: 54,
        child: TextButton(
          style: TextButton.styleFrom(
            backgroundColor: const Color(0xFFDDECE4),
            foregroundColor: const Color(0xFF28664F),
            padding: const EdgeInsets.symmetric(
              horizontal: 10,
              vertical: 6,
            ),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
          onPressed: () => _showRecommendationDetails(hotel),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  'Match score: ${score.toStringAsFixed(1)}/100\n'
                  'Why this hotel?',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const Icon(
                Icons.chevron_right_rounded,
                size: 20,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _showRecommendationDetails(
    Map<String, dynamic> hotel,
  ) async {
    const green = Color(0xFF28664F);
    const dark = Color(0xFF263D30);

    final score = _number(hotel['ranking_score']);
    final raw = hotel['recommendation_explanations'];

    final explanations = raw is List
        ? raw.whereType<String>()
            .map((item) => item.trim())
            .where((item) => item.isNotEmpty)
            .toList()
        : <String>[];

    final weights = hotel['recommendation_weights'];

    Widget scoreBar(String label, String key, String weightKey) {
      final value = _number(hotel[key]);

      if (value == null ||
          !value.isFinite ||
          value < 0 ||
          value > 100) {
        return const SizedBox.shrink();
      }

      final weight = weights is Map
          ? _number(weights[weightKey])
          : null;

      final weightLabel = weight == null
          ? ''
          : ' | Weight: ${weight.toStringAsFixed(1)}%';

      return Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '$label$weightLabel',
              style: const TextStyle(
                color: dark,
                fontSize: 12,
                fontWeight: FontWeight.w500,
              ),
            ),
            const SizedBox(height: 5),
            Row(
              children: [
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: LinearProgressIndicator(
                      value: value / 100,
                      minHeight: 8,
                      backgroundColor: const Color(0xFFD4E1D8),
                      color: green,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Text(
                  '${value.toStringAsFixed(1)}/100',
                  style: const TextStyle(
                    color: green,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ],
        ),
      );
    }

    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: const Color(0xFFF5F9F6),
        scrollable: true,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(22),
        ),
        title: const Text(
          'Why this hotel?',
          style: TextStyle(
            color: green,
            fontWeight: FontWeight.bold,
          ),
        ),
        content: SizedBox(
          width: 380,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '${hotel['name'] ?? 'Hotel'}',
                style: const TextStyle(
                  color: dark,
                  fontSize: 17,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 12),
              if (score != null)
                Text(
                  '${score.toStringAsFixed(1)}/100',
                  style: const TextStyle(
                    color: green,
                    fontSize: 30,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              const Text(
                'Preference suitability score',
                style: TextStyle(
                  color: dark,
                  fontSize: 12,
                ),
              ),
              const SizedBox(height: 16),

              if (hotel['match_status'] == 'alternative')
                const Padding(
                  padding: EdgeInsets.only(bottom: 12),
                  child: Text(
                    'Alternative hotel: Some selected requirements '
                    'may not be satisfied.',
                    style: TextStyle(
                      color: Color(0xFF946200),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),

              const Text(
                'Recommendation reasons',
                style: TextStyle(
                  color: green,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 10),

              if (explanations.isEmpty)
                const Text(
                  'Detailed explanations are currently unavailable.',
                  style: TextStyle(color: dark),
                ),

              for (final reason in explanations)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(
                        Icons.info_outline_rounded,
                        color: green,
                        size: 18,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          reason,
                          style: const TextStyle(
                            color: dark,
                            fontSize: 13,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

              const Divider(),
              const SizedBox(height: 8),
              const Text(
                'Recommendation breakdown',
                style: TextStyle(
                  color: green,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 14),

              scoreBar(
                'Budget suitability',
                'budget_suitability_score',
                'budget',
              ),

              scoreBar(
                'Journey relevance',
                'journey_relevance_score',
                'journey',
              ),

              scoreBar(
                'Facility preference',
                'facility_preference_score',
                'facility',
              ),

              const Divider(),
              const Text(
                'Scores reflect recorded preference suitability, '
                'not hotel quality. Prices are indicative and '
                'facilities and availability should be confirmed.',
                style: TextStyle(
                  color: dark,
                  fontSize: 11,
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            style: TextButton.styleFrom(
              foregroundColor: green,
            ),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  Widget _hotelCard(Map<String,dynamic> hotel){
    final priceLabel=_priceLabel(hotel);
    final facilityList=_hotelFacilities(hotel);
    return Card(color:_card,margin:EdgeInsets.zero,
      shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(19),
        side:const BorderSide(color:Color(0xFF3A5868))),
      clipBehavior:Clip.antiAlias,
      child:InkWell(onTap:()=>_details(hotel),child:Padding(
        padding:const EdgeInsets.all(12),
        child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
          _picture(hotel),const SizedBox(height:10),
          _recommendationButton(hotel),
          Text('${hotel['name']??'Hotel'}',maxLines:1,overflow:TextOverflow.ellipsis,
            style:const TextStyle(fontSize:17,fontWeight:FontWeight.w900)),
          const SizedBox(height:4),
          Text('${hotel['locality']??widget.districtName??widget.areaName} · ${hotel['accommodation_type']??'Accommodation'}',
            maxLines:1,overflow:TextOverflow.ellipsis,
            style:const TextStyle(color:Colors.white70,fontSize:11)),
          const SizedBox(height:6),
          Row(children:[
            const Icon(Icons.location_on_outlined,color:_mint,size:15),
            const SizedBox(width:4),
            Expanded(child:Text(_addressText(hotel),maxLines:2,
              overflow:TextOverflow.ellipsis,
              style:const TextStyle(color:Colors.white70,fontSize:11))),
          ]),
          const SizedBox(height:7),
          Row(children:[const Icon(Icons.star_rounded,color:_gold,size:16),
            const SizedBox(width:5),Expanded(child:Text(_rating(hotel),
              maxLines:1,overflow:TextOverflow.ellipsis,
              style:const TextStyle(fontSize:12))),
            _ratingInfo(hotel),
          ]),
          const SizedBox(height:7),
          if(priceLabel!=null)
            Text(priceLabel,maxLines:1,overflow:TextOverflow.ellipsis,
              style:const TextStyle(color:_mint,fontWeight:FontWeight.w800))
          else
            const Text('See room options',style:TextStyle(color:_mint,fontWeight:FontWeight.w800)),
          const SizedBox(height:7),
          _matchBadge(hotel),
          const SizedBox(height:7),
          Text('${hotel['description']??'Hotel description not verified yet.'}',
            maxLines:2,overflow:TextOverflow.ellipsis,
            style:const TextStyle(color:Colors.white70,fontSize:11,height:1.35)),
          if(facilityList.isNotEmpty)Padding(padding:const EdgeInsets.only(top:6),
            child:Text('Facilities: ${facilityList.take(3).join(' · ')}',
              maxLines:1,overflow:TextOverflow.ellipsis,
              style:const TextStyle(color:_mint,fontSize:11))),
          const Spacer(),
          const Align(alignment:Alignment.centerRight,
            child:Row(mainAxisSize:MainAxisSize.min,children:[
              Text('Hotel details',style:TextStyle(color:_mint,fontWeight:FontWeight.bold,fontSize:12)),
              Icon(Icons.chevron_right_rounded,color:_mint,size:18)])),
        ]))));
  }

  Future<void> _details(Map<String,dynamic> h) async {
    final selectedRoom = ValueNotifier<Map<String, dynamic>?>(null);

    await showModalBottomSheet<void>(context:context,isScrollControlled:true,
      backgroundColor:const Color(0xFF102A39),builder:(sheetContext)=>SafeArea(
        child:FractionallySizedBox(heightFactor:.86,
          child:ListView(padding:const EdgeInsets.all(20),children:[
            _picture(h,height:220),const SizedBox(height:14),
            Text('${h['name']??'Hotel'}',style:const TextStyle(fontSize:24,fontWeight:FontWeight.w900)),
            Text('${h['locality']??widget.areaName}',style:const TextStyle(color:Colors.white70)),
            const SizedBox(height:10),
            Row(children:[
              Text(_rating(h),style:const TextStyle(color:_gold,
                fontWeight:FontWeight.w700)),
              _ratingInfo(h),
            ]),
            if (_provisionalStars(h) != null)
              const Padding(
                padding: EdgeInsets.only(top: 5),
                child: Text(
                  'Provisional catalogue classification for trip planning; not an official hotel star rating.',
                  style: TextStyle(color: Colors.white70, fontSize: 12),
                ),
              ),
            const SizedBox(height:11),
            if(_priceLabel(h)!=null)
              Text(_priceLabel(h)!,style:const TextStyle(
                color:_mint,fontWeight:FontWeight.w700)),
            const SizedBox(height:8),
            _matchBadge(h),
            const SizedBox(height:15),
            
Container(
  width: double.infinity,
  padding: const EdgeInsets.all(16),
  decoration: BoxDecoration(
    color: const Color(0xFF173F4C),
    borderRadius: BorderRadius.circular(16),
    border: Border.all(
      color: const Color(0xFF355365),
    ),
  ),
  child: Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const Row(
        children: [
          Icon(
            Icons.info_outline_rounded,
            color: _mint,
            size: 20,
          ),
          SizedBox(width: 8),
          Text(
            'ABOUT THE HOTEL',
            style: TextStyle(
              color: _mint,
              fontWeight: FontWeight.w900,
              fontSize: 14,
            ),
          ),
        ],
      ),
      const SizedBox(height: 12),
      Text(
        (h['description'] ?? '').toString().trim().isEmpty
            ? 'Hotel description is not available yet.'
            : h['description'].toString().trim(),
        style: const TextStyle(
          color: Colors.white70,
          fontSize: 13,
          height: 1.6,
        ),
      ),
    ],
  ),
),
            
const SizedBox(height: 12),

Builder(
  builder: (locationContext) {
    final address = _addressText(h);

    final hotelName =
        (h['name'] ?? '').toString().trim();

    final locality =
        (h['locality'] ?? '').toString().trim();

    final hasAddress = _hasStreetAddress(h);

    final mapQuery = [
      hotelName,
      if (hasAddress)
        address
      else if (locality.isNotEmpty)
        locality,
      'Malaysia',
    ].where((value) => value.isNotEmpty).join(', ');

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF173F4C),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: const Color(0xFF355365),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(
                Icons.location_on_outlined,
                color: _mint,
                size: 21,
              ),
              SizedBox(width: 8),
              Text(
                'HOTEL LOCATION',
                style: TextStyle(
                  color: _mint,
                  fontWeight: FontWeight.w900,
                  fontSize: 14,
                ),
              ),
            ],
          ),

          const SizedBox(height: 12),

          SelectableText(
            hasAddress ? address : 'Area: $address',
            style: const TextStyle(
              color: Colors.white70,
              fontSize: 13,
              height: 1.5,
            ),
          ),

          const SizedBox(height: 12),

          OutlinedButton.icon(
            onPressed: () async {
              final url = Uri.https(
                'www.google.com',
                '/maps/search/',
                {
                  'api': '1',
                  'query': mapQuery,
                },
              );

              try {
                final opened = await launchUrl(
                  url,
                  mode: LaunchMode.externalApplication,
                );

                if (!opened && locationContext.mounted) {
                  ScaffoldMessenger.of(locationContext)
                      .showSnackBar(
                    const SnackBar(
                      content: Text(
                        'Could not open Google Maps.',
                      ),
                    ),
                  );
                }
              } catch (error) {
                if (locationContext.mounted) {
                  ScaffoldMessenger.of(locationContext)
                      .showSnackBar(
                    const SnackBar(
                      content: Text(
                        'Unable to open the map.',
                      ),
                    ),
                  );
                }
              }
            },
            icon: const Icon(
              Icons.map_outlined,
              size: 18,
            ),
            label: Text(
              hasAddress
                  ? 'View on Google Maps'
                  : 'Search hotel on Google Maps',
            ),
            style: OutlinedButton.styleFrom(
              foregroundColor: _mint,
              side: const BorderSide(
                color: _mint,
              ),
            ),
          ),

        ],
      ),
    );
  },
),
            const SizedBox(height:11),
           
Builder(
  builder: (context) {
    final facilities = _hotelFacilities(h);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF173F4C),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: const Color(0xFF355365),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(
                Icons.check_circle_outline,
                color: _mint,
                size: 21,
              ),
              SizedBox(width: 8),
              Text(
                'HOTEL FACILITIES',
                style: TextStyle(
                  color: _mint,
                  fontSize: 14,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ],
          ),

          const SizedBox(height: 12),

          if (facilities.isNotEmpty)
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: facilities.map((facility) {
                return Chip(
                  avatar: const Icon(
                    Icons.check,
                    size: 16,
                    color: _mint,
                  ),
                  label: Text(
                    facility,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                    ),
                  ),
                  backgroundColor: const Color(0xFF102A39),
                  side: const BorderSide(
                    color: Color(0xFF355365),
                  ),
                );
              }).toList(),
            )
          else
            const Text(
              'Facility information is currently unavailable.',
              style: TextStyle(color: Colors.white70, fontSize: 12),
            ),
        ],
      ),
    );
  },
),
            
            const SizedBox(height: 12),

            // CERITA - Room Options
            Builder(
              builder: (context) {
                final hotelId = int.tryParse(
                  '${h['hotel_id'] ?? h['id'] ?? ''}',
                );

                if (hotelId == null || hotelId <= 0) {
                  return const SizedBox.shrink();
                }

                return FutureBuilder<Map<String, dynamic>>(
                  future: ApiService.instance
                      .ceritaGetHotelRooms(hotelId),
                  builder: (context, snapshot) {
                    final rawRooms = snapshot.data?['rooms'];

                    final rooms = rawRooms is List
                        ? rawRooms
                            .whereType<Map>()
                            .map((room) =>
                                Map<String, dynamic>.from(room))
                            .toList()
                        : <Map<String, dynamic>>[];

                    return Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: const Color(0xFF173F4C),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: const Color(0xFF355365),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment:
                            CrossAxisAlignment.start,
                        children: [
                          const Row(
                            children: [
                              Icon(
                                Icons.bed_outlined,
                                color: _mint,
                                size: 22,
                              ),
                              SizedBox(width: 8),
                              Text(
                                'Choose your room',
                                style: TextStyle(
                                  color: _mint,
                                  fontSize: 14,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                            ],
                          ),

                          const SizedBox(height: 14),

                          if (snapshot.connectionState ==
                              ConnectionState.waiting)
                            const Center(
                              child: CircularProgressIndicator(
                                color: _mint,
                              ),
                            )
                          else if (snapshot.hasError)
                            const Text(
                              'Unable to load room information.',
                              style: TextStyle(
                                color: Colors.white70,
                              ),
                            )
                          else if (rooms.isEmpty)
                            const Text(
                              'Room information is currently unavailable.',
                              style: TextStyle(
                                color: Colors.white70,
                              ),
                            )
                          else ...[
                            // CERITA_MODERN_ROOM_CARD
for (final room in rooms)
  ValueListenableBuilder<Map<String, dynamic>?>(
    valueListenable: selectedRoom,
    builder: (context, chosen, _) {
      const green = _mint;
      const dark = Colors.white;
      const muted = Colors.white70;

      final roomName =
          '${room['room_name'] ?? 'Room'}';

      final bed =
          '${room['bed_configuration'] ?? ''}'.trim();

      final guests = int.tryParse(
        '${room['max_guests'] ?? ''}',
      );

      final price = double.tryParse(
        '${room['nightly_rm'] ?? ''}',
      );

      final rawDescription =
          '${room['room_description'] ?? ''}'.trim();

      final propertyLevel = RegExp(
        r'hotel-level|property-level',
        caseSensitive: false,
      ).hasMatch(rawDescription);

      final description = rawDescription.replaceAll(
        RegExp(
          r'Planning only\.\s*|'
          r'Hotel-level indicative reference, not a verified room-specific price\.\s*|'
          r'Published property-level nightly reference; availability, taxes and dates may change\.\s*',
          caseSensitive: false,
        ),
        '',
      ).trim();

      final roomId = int.tryParse(
        '${room['id'] ?? ''}',
      );

      final validRoom = roomId != null &&
          roomId > 0 &&
          price != null &&
          price.isFinite &&
          price > 0;

      final isSelected = roomId != null &&
          chosen?['id'] == room['id'];

      return Container(
        width: double.infinity,
        margin: const EdgeInsets.only(bottom: 16),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: const Color(0xFF102A39),
          borderRadius: BorderRadius.circular(22),
          border: Border.all(
            color: isSelected
                ? green
                : const Color(0xFF355365),
            width: isSelected ? 2 : 1,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.06),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              height: 150,
              width: double.infinity,
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [
                    Color(0xFF24575C),
                    Color(0xFF102E40),
                  ],
                ),
                borderRadius: BorderRadius.circular(16),
              ),
              child: const Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.bed_rounded,
                    size: 68,
                    color: green,
                  ),
                  SizedBox(height: 8),
                  Text(
                    'Room photo unavailable',
                    style: TextStyle(
                      color: muted,
                      fontSize: 11,
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 16),

            Row(
              children: [
                Expanded(
                  child: Text(
                    roomName,
                    style: const TextStyle(
                      color: dark,
                      fontSize: 19,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                if (isSelected)
                  const Icon(
                    Icons.check_circle_rounded,
                    color: green,
                    size: 24,
                  ),
              ],
            ),

            const SizedBox(height: 14),

            Row(
              children: [
                const Icon(
                  Icons.bed_outlined,
                  color: green,
                  size: 20,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    bed.isEmpty
                        ? 'Bed details unavailable'
                        : bed,
                    style: const TextStyle(
                      color: muted,
                      fontSize: 13,
                    ),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 8),

            Row(
              children: [
                const Icon(
                  Icons.people_outline_rounded,
                  color: green,
                  size: 20,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    guests != null && guests > 0
                        ? 'Up to $guests guests'
                        : 'Guest capacity unavailable',
                    style: const TextStyle(
                      color: muted,
                      fontSize: 13,
                    ),
                  ),
                ),
              ],
            ),

            if (description.isNotEmpty) ...[
              const SizedBox(height: 14),
              Text(
                description,
                style: const TextStyle(
                  color: muted,
                  fontSize: 13,
                  height: 1.5,
                ),
              ),
            ],

            const SizedBox(height: 12),
            const Divider(color: Color(0xFF355365)),
            const SizedBox(height: 10),

            Text(
              price != null &&
                      price.isFinite &&
                      price > 0
                  ? 'RM${price.toStringAsFixed(2)}'
                  : 'Price unavailable',
              style: const TextStyle(
                color: green,
                fontSize: 26,
                fontWeight: FontWeight.w800,
              ),
            ),

            const SizedBox(height: 4),

            Text(
              propertyLevel
                  ? 'Hotel-level estimate / room / night'
                  : 'Estimated price / room / night',
              style: const TextStyle(
                color: muted,
                fontSize: 12,
              ),
            ),

            const SizedBox(height: 16),

            SizedBox(
              width: double.infinity,
              height: 48,
              child: FilledButton.icon(
                onPressed: validRoom
                    ? () {
                        selectedRoom.value = room;
                      }
                    : null,
                icon: Icon(
                  isSelected
                      ? Icons.check_circle_rounded
                      : Icons.arrow_forward_rounded,
                  size: 19,
                ),
                label: Text(
                  isSelected
                      ? 'Selected Room'
                      : 'Select Room',
                ),
                style: FilledButton.styleFrom(
                  backgroundColor: isSelected
                      ? const Color(0xFF24575C)
                      : green,
                  foregroundColor: isSelected
                      ? green
                      : const Color(0xFF102A39),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(13),
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    },
  ),

                          ],
                        ],
                      ),
                    );
                  },
                );
              },
            ),

            if(h['photo_url']!=null)Padding(padding:const EdgeInsets.only(top:8),
              child:Text('Photo: ${h['photo_credit']??''} · ${h['photo_license']??''}',
                style:const TextStyle(color:Colors.white70,fontSize:11))),
            const SizedBox(height:15),
            
const Text(
  'Hotel catalogue scores, facilities and prices may be illustrative. Booking requests do not reserve rooms or take payment.',
  style: TextStyle(
    color: _gold,
    fontSize: 12,
  ),
),
            const SizedBox(height:14),
            
ValueListenableBuilder<Map<String, dynamic>?>(
  valueListenable: selectedRoom,
  builder: (buttonContext, chosenRoom, _) {
    return SizedBox(
      width: double.infinity,
      child: FilledButton.icon(
        icon: const Icon(
          Icons.calendar_month_rounded,
        ),
        label: Text(
          chosenRoom == null
              ? 'Select a Room to Continue'
              : 'Continue to Booking',
        ),
        onPressed: chosenRoom == null
            ? null
            : () {
                Navigator.of(sheetContext).pop();

                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => CeritaTestBookingScreen(
                      hotel: h,
                      selectedRoom: chosenRoom,
                      areaCode: widget.areaCode,
                      journeyStyle: _style,
                      initialTotalBudget: _savedTripBudget,
                    ),
                  ),
                );
              },
      ),
    );
  },
),
          ]))));
  }

  void _resetPreferences(){
    setState((){
      _budget.text='250';
      _facility='Any facility';
      _minRating=0;
      _sortMode = 'Recommended';
      final initial=widget.initialJourney.toLowerCase();
      _style=_styles.contains(initial)?initial:'nature';
      _showAlternatives=false;
    });
    _findHotels();
  }

  List<Map<String, dynamic>> _sortedHotels(
    List<Map<String, dynamic>> hotels,
  ) {
    final result = List<Map<String, dynamic>>.of(hotels);

    if (_sortMode == 'Recommended') {
      return result;
    }

    double? price(Map<String, dynamic> hotel) {
      final value = _number(hotel['estimated_nightly_rm']);
      return value != null && value.isFinite && value > 0
          ? value
          : null;
    }

    int compareNumbers(
      double? a,
      double? b, {
      bool descending = false,
    }) {
      if (a == null && b == null) return 0;
      if (a == null) return 1;
      if (b == null) return -1;

      return descending
          ? b.compareTo(a)
          : a.compareTo(b);
    }

    result.sort((a, b) {
      final nameA = '${a['name'] ?? ''}'.toLowerCase();
      final nameB = '${b['name'] ?? ''}'.toLowerCase();

      int comparison = 0;

      switch (_sortMode) {
        case 'Price: Low to high':
          comparison = compareNumbers(price(a), price(b));
          break;

        case 'Price: High to low':
          comparison = compareNumbers(
            price(a),
            price(b),
            descending: true,
          );
          break;

        case 'Hotel stars: High to low':
          comparison = compareNumbers(
            _ratingStars(a),
            _ratingStars(b),
            descending: true,
          );
          break;

        case 'Hotel name: A-Z':
          comparison = nameA.compareTo(nameB);
          break;
      }

      if (comparison == 0) {
        comparison = nameA.compareTo(nameB);
      }

      return comparison;
    });

    return result;
  }

  Widget _hotelGrid(List<Map<String,dynamic>> items){
    return LayoutBuilder(builder:(context,box){
      final cols=box.maxWidth>=1080?4:box.maxWidth>=680?3:box.maxWidth>=440?2:1;
      return GridView.builder(shrinkWrap:true,
        physics:const NeverScrollableScrollPhysics(),
        itemCount:items.length,
        gridDelegate:SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount:cols,mainAxisExtent:514,mainAxisSpacing:12,crossAxisSpacing:12),
        itemBuilder:(_,i)=>_hotelCard(items[i]));
    });
  }

  // User-friendly facility labels. Keys sent to Node.js remain unchanged.
  String _facilityLabel(String key) {
    if (key == 'Any facility') return 'Any facility';

    const displayNames = <String, String>{
      'frontdesk': 'Reception / front desk',
      'fitness': 'Fitness centre / gym',
      'family': 'Family-friendly facilities',
    };

    final name = displayNames[key] ?? _facilityNames[key] ?? key;
    return name;
  }

  Widget _dropdown<T>(String label,T selected,List<T> options,String Function(T) display,
    ValueChanged<T?> changed){
    return DropdownButtonFormField<T>(
      key:ValueKey('$label:$selected'),initialValue:selected,isExpanded:true,
      decoration:InputDecoration(labelText:label),
      items:[for(final option in options) DropdownMenuItem<T>(value:option,
        child:Text(display(option),overflow:TextOverflow.ellipsis))],
      onChanged:changed);
  }

  @override
  Widget build(BuildContext context){
    final matching=_sortedHotels(_hotels.where((h)=>h['match_status']!='alternative').toList());
    final alternatives=_sortedHotels(_hotels.where((h)=>h['match_status']=='alternative').toList());
    final checked=matching.where((h)=>h['match_status']=='checked_match').length;
    final estimated=matching.where((h)=>h['match_status']=='planning_match').length;
    final facilityChoices=<String>[
      'Any facility',
      for(final key in _facilityNames.keys)
        if((_recordedFacilityCounts[key]??0)>0) key,
    ];
    final selectedFacility=facilityChoices.contains(_facility)
      ?_facility:'Any facility';

    return Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      Container(padding:const EdgeInsets.all(15),decoration:BoxDecoration(
        color:const Color(0xFF112E40),borderRadius:BorderRadius.circular(18),
        border:Border.all(color:const Color(0xFF34566A))),
        child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
          Text('Explore hotels in ${widget.districtName??widget.areaName}',
            style:const TextStyle(fontSize:16,fontWeight:FontWeight.w900)),
          const SizedBox(height:5),
          const Text('Tap each option to refine your hotel matches. Only matching hotels appear first.',
            style:TextStyle(color:Colors.white70,fontSize:12)),
          const SizedBox(height:13),
          LayoutBuilder(builder:(context,box){
            final wide=box.maxWidth>700;
            final fields=<Widget>[
              _dropdown<int>('Nightly budget',int.tryParse(_budget.text)??250,
                _budgetOptions,
                (v)=>v==10000?'Flexible budget':'Up to RM$v / night',
                (v){if(v!=null){setState(()=>_budget.text='$v');_findHotels();}}),
              _dropdown<String>('Journey type',_style,_styles,
                (s)=>s[0].toUpperCase()+s.substring(1),
                (v){if(v!=null){setState(()=>_style=v);_findHotels();}}),
              _dropdown<double>('Hotel stars',_minRating,[0,1,2,3,3.5,4,4.5,5],
                (n)=>n==0?'Any rating':'${n == n.truncateToDouble() ? n.toStringAsFixed(0) : n.toStringAsFixed(1)} ${n==1?'star':'stars'}',
                (v){if(v!=null){setState(()=>_minRating=v);_findHotels();}}),
              _dropdown<String>('Preferred facility',selectedFacility,facilityChoices,
                (s)=>_facilityLabel(s),
                (v){if(v!=null){setState(()=>_facility=v);_findHotels();}}),
              _dropdown<String>(
                'Sort by',
                _sortMode,
                const [
                  'Recommended',
                  'Price: Low to high',
                  'Price: High to low',
                  'Hotel stars: High to low',
                  'Hotel name: A-Z',
                ],
                (value) => value,
                (value) {
                  if (value != null) {
                    setState(() => _sortMode = value);
                  }
                },
              ),
            ];
            return Wrap(spacing:10,runSpacing:10,children:[
              for(final field in fields)SizedBox(width:wide?(box.maxWidth-10)/2:
                (box.maxWidth>470?(box.maxWidth-10)/2:box.maxWidth),child:field),
            ]);
          }),
          const SizedBox(height:10),
          Align(alignment:Alignment.centerRight,
            child:TextButton.icon(onPressed:_loading?null:_resetPreferences,
              icon:const Icon(Icons.restart_alt_rounded,size:18),
              label:const Text('Reset preferences'))),
          const Text('Hotel star classifications are displayed from the recorded booking-platform '
            'sources. Provisional catalogue classifications and unrated hotels are not counted as star-rated matches. '
            'Some facility and price details still require confirmation.',
            style:TextStyle(fontSize:11,color:Colors.white70)),
        ])),
      const SizedBox(height:14),
      if(_loading)const Center(child:Padding(padding:EdgeInsets.all(24),
        child:CircularProgressIndicator())),
      if(_error!=null)Container(padding:const EdgeInsets.all(14),
        decoration:BoxDecoration(color:_card,borderRadius:BorderRadius.circular(14)),
        child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
          Text('Hotel search failed: $_error',style:const TextStyle(color:_gold)),
          const SizedBox(height:8),OutlinedButton.icon(onPressed:_findHotels,
            icon:const Icon(Icons.refresh_rounded),label:const Text('Retry')),
        ])),
      if(!_loading&&_error==null)...[
        Row(children:[Expanded(child:Text('${matching.length} matching hotels',
          style:const TextStyle(fontWeight:FontWeight.w800))),
          TextButton.icon(onPressed:_findHotels,icon:const Icon(Icons.refresh_rounded,size:16),
            label:const Text('Refresh'))]),
        if(matching.isNotEmpty)Padding(
          padding:const EdgeInsets.only(bottom:10),
          child:Text('$checked checked-price matches · $estimated indicative matches',
            style:const TextStyle(color:Colors.white70,fontSize:11)),
        ),
        if(matching.isEmpty)Container(padding:const EdgeInsets.all(16),
          decoration:BoxDecoration(color:_card,borderRadius:BorderRadius.circular(14)),
          child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
            const Text('No hotels meet every selected budget, facility and hotel-star preference.'),
            const SizedBox(height:6),
            const Text('Try a higher budget, a different facility, or Any rating. '
              'You can also view other hotels below.',
              style:TextStyle(color:Colors.white70,fontSize:12)),
          ])),
        if(matching.isNotEmpty)_hotelGrid(matching),
        if(alternatives.isNotEmpty)...[
          const SizedBox(height:12),
          SizedBox(width:double.infinity,child:OutlinedButton.icon(
            onPressed:()=>setState(()=>_showAlternatives=!_showAlternatives),
            icon:Icon(_showAlternatives?Icons.expand_less:Icons.expand_more),
            label:Text(_showAlternatives?'Hide other hotels':
              'Show ${alternatives.length} other hotels'),
          )),
          if(_showAlternatives)...[
            const SizedBox(height:8),
            const Text('These hotels do not meet every selected preference. '
              'Check each card for missing information or differences.',
              style:TextStyle(color:Colors.white70,fontSize:12)),
            const SizedBox(height:12),
            _hotelGrid(alternatives),
          ],
        ],
      ],
    ]);
  }
}
