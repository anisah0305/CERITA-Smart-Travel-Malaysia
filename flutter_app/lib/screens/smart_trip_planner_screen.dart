import 'package:flutter/material.dart';
import '../core/api_service.dart';

/// CERITA Lesson 05 - hotel first, then budget-based itinerary.
/// No hotel booking is made; unknown prices must be entered as an estimate.
class SmartTripPlannerScreen extends StatefulWidget {
  const SmartTripPlannerScreen({super.key});

  @override
  State<SmartTripPlannerScreen> createState() => _SmartTripPlannerScreenState();
}

class _SmartTripPlannerScreenState extends State<SmartTripPlannerScreen> {
  static const mint = Color(0xFF75DCC4);
  static const navy = Color(0xFF102C3A);
  static const styles = <String>[
    'nature', 'adventure', 'culture', 'food', 'beach', 'city', 'family', 'relaxation',
  ];
  final totalCtrl = TextEditingController(text: '1500');
  final hotelCapCtrl = TextEditingController(text: '220');
  final mealsCtrl = TextEditingController(text: '45');
  final transportCtrl = TextEditingController(text: '60');
  final quotedRateCtrl = TextEditingController();
  late DateTimeRange dates;
  List<Map<String,dynamic>> states = [];
  List<Map<String,dynamic>> hotels = [];
  Map<String,dynamic>? selectedHotel;
  Map<String,dynamic>? plan;
  String? state;
  String journey = 'nature';
  List<String> interests = [];
  final Map<String,int> _myAttractionRatings = {};
  int guests = 2;
  int rooms = 1;
  String? error;
  bool loading = false;
  bool loadingHotels = false;
  bool generating = false;
  bool hotelsSearched = false;

  @override
  void initState() {
    super.initState();
    final start = DateTime.now().add(const Duration(days: 1));
    dates = DateTimeRange(start: DateTime(start.year,start.month,start.day),
      end: DateTime(start.year,start.month,start.day+2));
    _initialLoad();
  }

  @override
  void dispose() {
    totalCtrl.dispose(); hotelCapCtrl.dispose(); mealsCtrl.dispose();
    transportCtrl.dispose(); quotedRateCtrl.dispose();
    super.dispose();
  }

  double? _num(TextEditingController controller) => double.tryParse(controller.text.trim());
  String _ymd(DateTime d) => '${d.year.toString().padLeft(4,'0')}-${d.month.toString().padLeft(2,'0')}-${d.day.toString().padLeft(2,'0')}';
  String _rm(Object? value) => 'RM ${(num.tryParse('$value') ?? 0).toStringAsFixed(2)}';
  String _title(String input) => input.isEmpty ? input : '${input[0].toUpperCase()}${input.substring(1)}';
  void _clearRecommendations() { hotels=[]; hotelsSearched=false; selectedHotel=null; plan=null; error=null; quotedRateCtrl.clear(); }

  Future<void> _initialLoad() async {
    setState(() { loading=true; error=null; });
    try {
      final answers=await Future.wait([
        ApiService.instance.smartTripStates(), ApiService.instance.homeData(),
      ]);
      final values=answers[0]['states'];
      final saved=answers[1]['preferences'];
      if (!mounted) return;
      setState(() {
        states=(values is List) ? values.map((v)=>Map<String,dynamic>.from(v as Map)).toList() : [];
        if (saved is Map) {
          final b=num.tryParse('${saved['budget']}');
          if (b!=null && b>=100 && b<=10000) totalCtrl.text=b.toStringAsFixed(0);
          final st=(saved['travel_style'] ?? '').toString().toLowerCase();
          if (styles.contains(st)) journey=st;
          interests=(saved['interests'] ?? '').toString().split(',')
            .map((v)=>v.trim().toLowerCase()).where((v)=>v.isNotEmpty).toList();
        }
      });
    } catch (e) { if(mounted) setState(()=>error=e.toString()); }
    finally { if(mounted) setState(()=>loading=false); }
  }

  Future<void> _chooseDates() async {
    final today=DateTime.now();
    final min=DateTime(today.year,today.month,today.day);
    final chosen=await showDateRangePicker(context:context,firstDate:min,
      lastDate:min.add(const Duration(days:730)),initialDateRange:dates,
      helpText:'Choose check-in and check-out');
    if(chosen!=null && mounted) setState(() {dates=chosen; _clearRecommendations();});
  }

  Future<void> _findHotels() async {
    final cap=_num(hotelCapCtrl);
    if(state==null || cap==null || cap<1 || cap>10000) {
      setState(()=>error='Choose a state and enter a nightly hotel cap between RM1 and RM10,000.');return;
    }
    setState(() {loadingHotels=true; error=null; _clearRecommendations();});
    try {
      final response=await ApiService.instance.smartTripHotels(state!,cap,journeyStyle:journey);
      if (!mounted) return;
      setState(() {
        hotels=(response['hotels'] as List).map((v)=>Map<String,dynamic>.from(v as Map)).toList();
        hotelsSearched=true;
      });
    } catch(e) { if(mounted) setState(()=>error=e.toString()); }
    finally {if(mounted) setState(()=>loadingHotels=false);}
  }

  // Lesson 05.1: authenticated, user-submitted (not verified-stay) ratings.
  Future<void> _rateHotel(int stars) async {
    if (selectedHotel==null || state==null) return;
    final id=selectedHotel!['hotel_id'];
    try {
      await ApiService.instance.rateSmartTripItem({
        'kind':'hotel','hotel_id':id,'rating':stars,
      });
      final cap=_num(hotelCapCtrl);
      if (cap==null || !mounted) return;
      final response=await ApiService.instance.smartTripHotels(
        state!,cap,journeyStyle:journey);
      if (!mounted) return;
      final refreshed=(response['hotels'] as List)
        .map((v)=>Map<String,dynamic>.from(v as Map)).toList();
      setState(() {
        hotels=refreshed;
        for (final h in refreshed) {
          if (h['hotel_id']==id) {selectedHotel=h;break;}
        }
      });
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content:Text('Your CERITA hotel rating was saved. Recommendations updated.')));
    } catch(e) {if(mounted)setState(()=>error=e.toString());}
  }

  Future<void> _rateAttraction(String slug,int stars) async {
    try {
      await ApiService.instance.rateSmartTripItem({
        'kind':'attraction','destination_slug':slug,'rating':stars,
      });
      if (!mounted) return;
      setState(()=>_myAttractionRatings[slug]=stars);
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content:Text('Rating saved. Generate a new plan to update attraction ranking.')));
    } catch(e) {if(mounted)setState(()=>error=e.toString());}
  }

  String _communityRating(Map<String,dynamic> item) {
    final count=(item['rating_count'] as num?)?.toInt()??0;
    final avg=num.tryParse('${item['avg_rating']}');
    if(count==0 || avg==null)return 'No CERITA community ratings yet';
    return 'CERITA user rating ${avg.toStringAsFixed(1)}/5 ($count ratings; visits not verified)';
  }

  Future<void> _generate() async {
    if (selectedHotel==null) {setState(()=>error='Select a hotel first.');return;}
    final total=_num(totalCtrl), cap=_num(hotelCapCtrl);
    final meals=_num(mealsCtrl), transport=_num(transportCtrl);
    final quote=quotedRateCtrl.text.trim().isEmpty?null:_num(quotedRateCtrl);
    if (total==null || total<100 || total>10000 || cap==null || cap<1 ||
        meals==null || meals<0 || transport==null || transport<0 ||
        (quotedRateCtrl.text.trim().isNotEmpty && (quote==null || quote<=0))) {
      setState(()=>error='Check the total budget, hotel cap, meal and transport allowances, and optional hotel quote.');return;
    }
    if(selectedHotel!['nightly_rm']==null && quote==null) {
      setState(()=>error='This hotel has no recorded price. Enter your own nightly estimate before generating a plan.');return;
    }
    setState(() {generating=true; error=null; plan=null;});
    try {
      final response=await ApiService.instance.generateSmartTrip({
        'state':state,'journey_style':journey,'interests':interests,
        'check_in':_ymd(dates.start),'check_out':_ymd(dates.end),
        'total_budget_rm':total,'hotel_budget_nightly_rm':cap,
        'guests':guests,'rooms':rooms,'hotel_id':selectedHotel!['hotel_id'],
        'meal_per_person_day_rm':meals,'transport_per_group_day_rm':transport,
        if(quote!=null) 'nightly_estimate_rm':quote,
      });
      if(mounted) setState(()=>plan=Map<String,dynamic>.from(response['plan'] as Map));
    } catch(e) {if(mounted) setState(()=>error=e.toString());}
    finally {if(mounted) setState(()=>generating=false);}
  }

  Future<void> _loadLatest() async {
    setState(()=>error=null);
    try {
      final result=await ApiService.instance.latestSmartTrip();
      if(!mounted)return;
      if(result['plan']==null) {setState(()=>error='No saved itinerary yet.');return;}
      setState(()=>plan=Map<String,dynamic>.from(result['plan'] as Map));
    } catch(e) {if(mounted)setState(()=>error=e.toString());}
  }

  Widget _field(String title,TextEditingController controller,{String? help}) =>
    Padding(padding:const EdgeInsets.only(bottom:12),child:TextField(
      controller:controller,keyboardType:const TextInputType.numberWithOptions(decimal:true),
      decoration:InputDecoration(labelText:title,helperText:help,prefixText:'RM ',
        border:const OutlineInputBorder()),
    ));

  Widget _panel(String title,Widget content) => Card(
    margin:const EdgeInsets.only(bottom:18),
    child:Padding(padding:const EdgeInsets.all(18),child:Column(
      crossAxisAlignment:CrossAxisAlignment.start,children:[
        Text(title,style:const TextStyle(fontWeight:FontWeight.w800,fontSize:21)),
        const SizedBox(height:14),content,
      ])),
  );

  Widget _counter(String label,int value,int min,int max,void Function(int) set) =>
    Row(children:[Expanded(child:Text(label)),
      IconButton(onPressed:value<=min?null:()=>setState(() {set(value-1);_clearRecommendations();}),
        icon:const Icon(Icons.remove_circle_outline)),
      Text('$value',style:const TextStyle(fontWeight:FontWeight.bold)),
      IconButton(onPressed:value>=max?null:()=>setState(() {set(value+1);_clearRecommendations();}),
        icon:const Icon(Icons.add_circle_outline)),
    ]);

  Widget _preferences() => _panel('1 · Tell CERITA about your trip',Column(
    crossAxisAlignment:CrossAxisAlignment.start,children:[
      const Text('All hotel results will come from the hotels saved in CERITA MySQL.'),
      const SizedBox(height:16),
      DropdownButtonFormField<String>(
        value:state,decoration:const InputDecoration(labelText:'State / Federal Territory',border:OutlineInputBorder()),
        items:states.map((v)=>DropdownMenuItem<String>(value:v['code'].toString(),child:Text(v['name'].toString()))).toList(),
        onChanged:(value)=>setState(() {state=value;_clearRecommendations();})),
      const SizedBox(height:12),
      DropdownButtonFormField<String>(value:journey,
        decoration:const InputDecoration(labelText:'Type of journey',border:OutlineInputBorder()),
        items:styles.map((v)=>DropdownMenuItem(value:v,child:Text(_title(v)))).toList(),
        onChanged:(v)=>setState(() {journey=v??'nature';_clearRecommendations();})),
      const SizedBox(height:12),
      OutlinedButton.icon(onPressed:_chooseDates,icon:const Icon(Icons.date_range),
        label:Text('${_ymd(dates.start)} → ${_ymd(dates.end)}')),
      const SizedBox(height:4),
      const Text('Check-out must be after check-in (up to 13 nights).',style:TextStyle(fontSize:12)),
      const SizedBox(height:12),
      _counter('Travelers',guests,1,8,(n)=>guests=n),
      _counter('Rooms',rooms,1,4,(n)=>rooms=n),
      const SizedBox(height:8),
      _field('Total trip budget',totalCtrl,help:'Your whole-trip budget, RM100–RM10,000'),
      _field('Maximum hotel price per room / night',hotelCapCtrl,
        help:'Search preference. A hotel with no known rate is not assumed affordable.'),
      _field('Meals allowance per person / day',mealsCtrl,help:'Your own estimate, not a menu price.'),
      _field('Transport allowance per group / day',transportCtrl,help:'Your own estimate, not a live fare.'),
      const SizedBox(height:5),
      SizedBox(width:double.infinity,child:FilledButton.icon(
        onPressed:loadingHotels?null:_findHotels,
        icon:const Icon(Icons.hotel),label:Text(loadingHotels?'Loading hotels...':'Show all hotels by my budget'))),
    ]));

  Widget _hotelCard(Map<String,dynamic> h) {
    final status=(h['budget_status']??'unknown_price').toString();
    final isSelected=selectedHotel?['hotel_id']==h['hotel_id'];
    final name=(h['name']??'Hotel').toString();
    final rate=h['nightly_rm'];
    final label=status=='within_budget'?'Within nightly cap':status=='above_budget'?'Above nightly cap':'Price unavailable';
    return Card(
      color:isSelected?navy:null,
      shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(12),
        side:BorderSide(color:isSelected?mint:Colors.transparent,width:2)),
      child:ListTile(
        onTap:()=>setState(() {selectedHotel=h;quotedRateCtrl.clear();plan=null;error=null;}),
        leading:Icon(isSelected?Icons.radio_button_checked:Icons.hotel_outlined,color:isSelected?mint:null),
        title:Text(name,style:const TextStyle(fontWeight:FontWeight.w700)),
        subtitle:Text('${h['locality']??'Area not recorded'} · ${_title((h['accommodation_type']??'hotel').toString())}\n$label · ${_communityRating(h)}\n${h['recommendation_reason']??''}'),
        isThreeLine:true,
        trailing:rate==null?const Text('No rate'):Text('${_rm(rate)}\n/night',textAlign:TextAlign.end),
      ),
    );
  }

  Widget _hotelList() => _panel('2 · Compare hotels before planning',Column(
    crossAxisAlignment:CrossAxisAlignment.start,children:[
      Text('${hotels.length} hotels in your selected state. All catalogue properties are shown.',
        style:const TextStyle(fontWeight:FontWeight.w600)),
      const SizedBox(height:7),
      const Text('Ranked by: indicative hotel price (45%), documented journey-type tags (35%), and CERITA community ratings (20%). Known affordable hotels first; unknown rates next; over-cap hotels last. Missing tags/ratings are NOT invented.',style:TextStyle(fontSize:12)),
      const SizedBox(height:8),
      if(hotels.isEmpty) const Text('No properties found for this state.'),
      ...hotels.map(_hotelCard),
      if(selectedHotel!=null)...[
        const SizedBox(height:10),
        Text('Selected: ${selectedHotel!['name']}',style:const TextStyle(fontWeight:FontWeight.bold)),
        const SizedBox(height:5),
        Text(_communityRating(selectedHotel!),style:const TextStyle(fontSize:12)),
        Text((selectedHotel!['recommendation_reason']??'').toString(),
          style:const TextStyle(fontSize:12)),
        const Text('Rate this hotel in CERITA (your own opinion; stay not verified):',
          style:TextStyle(fontSize:12)),
        Wrap(spacing:1,children:List.generate(5,(i)=>IconButton(
          tooltip:'Rate hotel ${i+1} stars',
          onPressed:()=>_rateHotel(i+1),
          icon:Icon((selectedHotel!['my_rating'] as num? ?? 0)>=i+1
            ? Icons.star:Icons.star_border,color:Colors.amber),
        ))),
        const SizedBox(height:10),
        _field('Nightly quote / estimate (optional if hotel has a known rate)',quotedRateCtrl,
          help:'Required for unpriced hotels. Your entry is not a verified hotel rate.'),
        SizedBox(width:double.infinity,child:FilledButton.icon(
          onPressed:generating?null:_generate,
          icon:const Icon(Icons.auto_awesome),
          label:Text(generating?'Preparing your trip...':'Generate budget-based itinerary'))),
      ],
    ]));

  Widget _budgetLine(String label,Object? amount) => Padding(
    padding:const EdgeInsets.symmetric(vertical:4),child:Row(children:[
      Expanded(child:Text(label)),Text(_rm(amount),style:const TextStyle(fontWeight:FontWeight.w700)),
    ]));

  Widget _planWidget() {
    final p=plan!;
    final hotel=Map<String,dynamic>.from(p['hotel'] as Map);
    final budget=Map<String,dynamic>.from(p['budget'] as Map);
    final itinerary=(p['itinerary'] as List).map((v)=>Map<String,dynamic>.from(v as Map)).toList();
    return _panel('3 · Your personalized itinerary',Column(
      crossAxisAlignment:CrossAxisAlignment.start,children:[
        Text('${hotel['name']} · ${hotel['nights']} nights',style:const TextStyle(fontSize:18,fontWeight:FontWeight.w800)),
        const SizedBox(height:6),
        Text(hotel['price_basis']=='traveler_estimate'?
          'Hotel cost uses YOUR estimated nightly quote (unverified).':'Hotel cost uses indicative saved catalogue rate (not live).'),
        const SizedBox(height:12),
        _budgetLine('Whole trip budget',budget['total_rm']),
        _budgetLine('Hotel accommodation',budget['hotel_rm']),
        _budgetLine('Meals allowance',budget['meals_allowance_rm']),
        _budgetLine('Transport allowance',budget['transport_allowance_rm']),
        _budgetLine('Known indicative admissions',budget['priced_admissions_rm']),
        const Divider(height:20),
        _budgetLine('Not yet allocated',budget['unallocated_rm']),
        const SizedBox(height:5),
        Text('${budget['unknown_activity_fees']} recommended stops have unknown entry fees. '
          'Unallocated money is NOT guaranteed savings.',style:const TextStyle(fontSize:12)),
        const SizedBox(height:12),
        ...itinerary.map((day) {
          final stops=(day['stops'] as List).map((v)=>Map<String,dynamic>.from(v as Map)).toList();
          return Padding(padding:const EdgeInsets.only(bottom:14),child:Card(
            child:Padding(padding:const EdgeInsets.all(14),child:Column(
              crossAxisAlignment:CrossAxisAlignment.start,children:[
                Text('Day ${day['day']} · ${day['date']}',
                  style:const TextStyle(fontWeight:FontWeight.w900,fontSize:17)),
                const SizedBox(height:9),
                if(stops.isEmpty) const Text('Free time — no extra destinations were invented.'),
                ...stops.map((s)=>Padding(padding:const EdgeInsets.only(bottom:12),child:Column(
                  crossAxisAlignment:CrossAxisAlignment.start,children:[
                    Text('• ${s['title']} (${s['locality']})',style:const TextStyle(fontWeight:FontWeight.w700)),
                    Text(s['reason'].toString(),style:const TextStyle(fontSize:12)),
                    Text(_communityRating(s),style:const TextStyle(fontSize:12)),
                    Wrap(spacing:0,children:List.generate(5,(i)=>IconButton(
                      tooltip:'Rate attraction ${i+1} stars',
                      onPressed:()=>_rateAttraction(s['slug'].toString(),i+1),
                      icon:Icon((_myAttractionRatings[s['slug'].toString()]??0)>=i+1
                        ?Icons.star:Icons.star_border,color:Colors.amber),
                    ))),
                    Text(s['fee_status']=='unknown'?'Entry fee not verified':
                      'Indicative group entry: ${_rm(s['estimated_group_fee_rm'])}',
                      style:const TextStyle(fontSize:12)),
                    Text((s['visit_tip']??'').toString(),style:const TextStyle(fontSize:12)),
                  ]))),
                Text((day['note']??'').toString(),style:const TextStyle(fontSize:12)),
              ]))),);
        }),
        const Divider(),
        Text((p['disclaimer']??'').toString(),style:const TextStyle(fontSize:12)),
        const SizedBox(height:7),
        const Text('This uses a content-based ranking engine, not a connected generative AI model. '
          'All saved itineraries are planning prototypes, not hotel reservations.',
          style:TextStyle(fontSize:12)),
      ]));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar:AppBar(title:const Text('CERITA Smart Plan')),
    body:loading?const Center(child:CircularProgressIndicator()):
    ListView(padding:const EdgeInsets.all(18),children:[
      Center(child:ConstrainedBox(constraints:const BoxConstraints(maxWidth:950),
        child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
          const Text('Your journey, within your budget',
            style:TextStyle(fontSize:27,fontWeight:FontWeight.w900)),
          const SizedBox(height:5),
          const Text('Choose your travel preferences → compare every hotel → '
            'select a stay → generate a realistic budget outline.'),
          const SizedBox(height:12),
          Align(alignment:Alignment.centerLeft,
            child:TextButton.icon(onPressed:_loadLatest,
              icon:const Icon(Icons.history),label:const Text('Show my last saved plan'))),
          const SizedBox(height:10),
          if(error!=null) Padding(padding:const EdgeInsets.only(bottom:12),
            child:Text(error!,style:const TextStyle(color:Colors.orangeAccent))),
          _preferences(),
          if(loadingHotels) const LinearProgressIndicator(),
          if(hotelsSearched)_hotelList(),
          if(generating) const LinearProgressIndicator(),
          if(plan!=null)_planWidget(),
        ]))),
    ]),
  );
}
