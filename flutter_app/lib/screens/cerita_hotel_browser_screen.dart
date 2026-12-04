import 'package:flutter/material.dart';
import '../core/api_service.dart';
import 'cerita_test_booking_screen.dart';

class CeritaHotelBrowserScreen extends StatefulWidget {
  final String areaCode;
  final String areaName;
  final String? destinationSlug;
  final String? destinationTitle;
  final String? locality;
  final int? districtId;
  final String? districtName;
  final String initialJourney;

  const CeritaHotelBrowserScreen({
    super.key,
    required this.areaCode,
    required this.areaName,
    this.destinationSlug,
    this.destinationTitle,
    this.locality,
    this.districtId,
    this.districtName,
    this.initialJourney = 'nature',
  });

  @override
  State<CeritaHotelBrowserScreen> createState() =>
      _CeritaHotelBrowserScreenState();
}

class _CeritaHotelBrowserScreenState extends State<CeritaHotelBrowserScreen> {
  static const mint = Color(0xFF73E0C1);
  static const gold = Color(0xFFF5CA78);
  static const surface = Color(0xFF132F3F);
  static const panel = Color(0xFF173F4C);

  static const journeyOptions = [
    'nature',
    'adventure',
    'culture',
    'food',
    'beach',
    'city',
    'family',
    'relaxation',
  ];

  static const amenityOptions = [
    'Any facility',
    'pool',
    'wifi',
    'fitness',
    'dining',
    'meeting',
    'shuttle',
    'spa',
    'family',
    'tennis',
    'beach',
    'concierge',
  ];

  final _budget = TextEditingController(text: '250');
  final _search = TextEditingController();

  List<Map<String, dynamic>> _hotels = [];
  List<Map<String, dynamic>> _districts = [];

  String _journey = 'nature';
  String _facility = 'Any facility';
  String _notice = '';

  int? _districtId;
  String? _districtName;
  int _minRating = 0;

  bool _onlyDestination = true;
  bool _loading = false;
  bool _searched = false;

  String? _error;
  double? _savedTripBudget;

  @override
  void initState() {
    super.initState();

    _journey = journeyOptions.contains(
      widget.initialJourney.toLowerCase(),
    )
        ? widget.initialJourney.toLowerCase()
        : 'nature';

    _districtId = widget.districtId;
    _districtName = widget.districtName;

    _onlyDestination = widget.destinationSlug != null && _districtId == null;

    _loadSavedBudget();
    _loadDistricts();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _findHotels();
    });
  }

  @override
  void dispose() {
    _budget.dispose();
    _search.dispose();
    super.dispose();
  }

  // ==============================
  // HELPER FUNCTIONS
  // ==============================

  String _title(String text) {
    if (text.isEmpty) return text;
    return '${text[0].toUpperCase()}${text.substring(1)}';
  }

  double? _number(dynamic value) {
    if (value == null) return null;

    if (value is num) {
      return value.toDouble();
    }

    return double.tryParse(value.toString());
  }

  String _price(dynamic value) {
    final number = _number(value);

    if (number == null) {
      return '';
    }

    return 'RM ${number.toStringAsFixed(0)}';
  }

  int _integer(dynamic value) {
    if (value is int) return value;
    return int.tryParse(value?.toString() ?? '') ?? 0;
  }

  // ==============================
  // HOTEL RATINGS
  // ==============================

  String _rating(Map<String, dynamic> hotel) {
    final communityRating = _number(hotel['community_rating']);

    final publishedRating = _number(hotel['reference_rating']);

    final importedRating = _number(
      hotel['illustrative_guest_rating_10'] ??
          hotel['imported_guest_rating_10'],
    );

    // Real ratings submitted through CERITA.
    if (communityRating != null) {
      return '${communityRating.toStringAsFixed(1)} / 5 · CERITA reviews';
    }

    // Existing published rating snapshot.
    if (publishedRating != null) {
      return '${publishedRating.toStringAsFixed(1)} / 5 · Published rating';
    }

    // Illustrative ratings imported from Excel.
    if (importedRating != null) {
      return '${importedRating.toStringAsFixed(1)} / 10 · Planning score';
    }

    return 'Guest rating unavailable';
  }

  // ==============================
  // HOTEL FACILITIES
  // ==============================

  List<String> _parseFacilities(dynamic value) {
    if (value is List) {
      return value
          .map((item) => item.toString().trim())
          .where((item) => item.isNotEmpty)
          .toList();
    }

    if (value is String && value.trim().isNotEmpty) {
      return value
          .split(RegExp(r'\|\||,'))
          .map((item) => item.trim())
          .where((item) => item.isNotEmpty)
          .toList();
    }

    return [];
  }

  List<String> _hotelFacilities(
    Map<String, dynamic> hotel,
  ) {
    final all = <String>[
      ..._parseFacilities(hotel['facilities']),
      ..._parseFacilities(hotel['imported_facilities']),
      ..._parseFacilities(hotel['display_facilities']),
    ];

    final seen = <String>{};

    return all.where((item) {
      return seen.add(item.toLowerCase());
    }).toList();
  }

  Widget _facilitiesSection(
    Map<String, dynamic> hotel,
  ) {
    final facilities = _hotelFacilities(hotel);

    final imported = _parseFacilities(hotel['imported_facilities']).isNotEmpty;

    return _informationPanel(
      icon: Icons.check_circle_outline_rounded,
      title: 'HOTEL FACILITIES',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (facilities.isEmpty)
            const Text(
              'Facility information is currently unavailable.',
              style: TextStyle(color: Colors.white70),
            )
          else
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: facilities.map((facility) {
                return Chip(
                  avatar: const Icon(
                    Icons.check_circle_outline_rounded,
                    color: mint,
                    size: 16,
                  ),
                  label: Text(
                    facility,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                    ),
                  ),
                  backgroundColor: panel,
                  side: const BorderSide(
                    color: Color(0xFF355365),
                  ),
                );
              }).toList(),
            ),
          if (imported) ...[
            const SizedBox(height: 12),
            const Text(
              'Amenities are included for trip planning and should be confirmed with the hotel.',
              style: TextStyle(
                fontSize: 11,
                color: Colors.white70,
              ),
            ),
          ],
        ],
      ),
    );
  }

  // ==============================
  // SAVED TRIP BUDGET
  // ==============================

  Future<void> _loadSavedBudget() async {
    try {
      final result = await ApiService.instance.homeData();

      if (!mounted) return;

      final preferences = result['preferences'];

      if (preferences is Map) {
        final amount = _number(preferences['budget']);

        if (amount != null && amount >= 100 && amount <= 10000) {
          setState(() {
            _savedTripBudget = amount;
          });
        }
      }
    } catch (_) {
      // The browser still works without saved preferences.
    }
  }

  // ==============================
  // LOAD DISTRICTS
  // ==============================

  Future<void> _loadDistricts() async {
    try {
      final response = await ApiService.instance.destinationDistricts();

      if (!mounted) return;

      final raw = response['districts'];

      if (raw is! List) return;

      final districts = raw
          .whereType<Map>()
          .map((item) => Map<String, dynamic>.from(item))
          .where(
            (district) => district['area_code']?.toString() == widget.areaCode,
          )
          .toList();

      districts.sort(
        (a, b) => '${a['name']}'.compareTo('${b['name']}'),
      );

      setState(() {
        _districts = districts;
      });
    } catch (_) {
      // District filtering can still use the initial district.
    }
  }

  // ==============================
  // LOAD HOTELS FROM NODE.JS API
  // ==============================

  Future<void> _findHotels() async {
    final cap = double.tryParse(_budget.text.trim());

    if (cap == null || cap < 1 || cap > 10000) {
      setState(() {
        _error = 'Enter a nightly budget from RM1 to RM10,000.';
      });
      return;
    }

    setState(() {
      _loading = true;
      _error = null;
      _searched = false;
    });

    try {
      final response = await ApiService.instance.ceritaBrowseHotels(
        state: widget.areaCode,
        hotelCap: cap,
        journeyStyle: _journey,
        destinationSlug: _districtId == null && _onlyDestination
            ? widget.destinationSlug
            : null,
        districtId: _districtId,
        search: _search.text,
        facility: _facility == 'Any facility' ? '' : _facility,
        minRating: _minRating,
      );

      if (!mounted) return;

      final raw = response['hotels'];

      setState(() {
        _hotels = raw is List
            ? raw
                .whereType<Map>()
                .map(
                  (item) => Map<String, dynamic>.from(item),
                )
                .toList()
            : [];

        _notice = '${response['notice'] ?? ''}';
        _searched = true;
      });
    } catch (error) {
      if (!mounted) return;

      setState(() {
        _error = error.toString();
      });
    } finally {
      if (mounted) {
        setState(() {
          _loading = false;
        });
      }
    }
  }

  // ==============================
  // HOTEL PICTURES
  // ==============================

  Widget _placeholder(double height) {
    return Container(
      width: double.infinity,
      height: height,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(15),
        gradient: const LinearGradient(
          colors: [
            Color(0xFF235E61),
            Color(0xFF102C3D),
          ],
        ),
      ),
      child: const Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.hotel_rounded,
            color: gold,
            size: 38,
          ),
          SizedBox(height: 7),
          Text(
            'Hotel image unavailable',
            style: TextStyle(
              color: Colors.white70,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }

  Widget _hotelPicture(
    Map<String, dynamic> hotel, {
    double height = 142,
  }) {
    final url = '${hotel['photo_url'] ?? ''}';
    final uri = Uri.tryParse(url);

    if (uri != null && uri.scheme == 'https' && uri.host.isNotEmpty) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(15),
        child: Image.network(
          uri.toString(),
          width: double.infinity,
          height: height,
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) {
            return _placeholder(height);
          },
        ),
      );
    }

    return _placeholder(height);
  }

  // ==============================
  // PRICE DISPLAY
  // ==============================

  Widget _priceInformation(
    Map<String, dynamic> hotel,
  ) {
    final checkedRate = _number(hotel['nightly_rm']);

    final estimatedRate = _number(hotel['development_min_room_rm']);

    final roomCount = _integer(
      hotel['room_type_count'],
    );

    if (checkedRate != null) {
      return Text(
        '${_price(checkedRate)}/night · Indicative rate',
        style: const TextStyle(
          color: mint,
          fontWeight: FontWeight.w800,
        ),
      );
    }

    if (estimatedRate != null) {
      return Text(
        'From ${_price(estimatedRate)}/night · Planning estimate',
        style: const TextStyle(
          color: mint,
          fontWeight: FontWeight.w800,
        ),
      );
    }

    if (roomCount > 0) {
      return Text(
        '$roomCount room ${roomCount == 1 ? 'type' : 'types'} available to explore',
        style: const TextStyle(
          color: mint,
          fontWeight: FontWeight.w700,
        ),
      );
    }

    // Hide the old "nightly price not verified" message.
    return const SizedBox.shrink();
  }

  // ==============================
  // HOTEL CARD
  // ==============================

  Widget _hotelCardBody(
    Map<String, dynamic> hotel,
  ) {
    final facilities = _hotelFacilities(hotel);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '${hotel['name'] ?? 'Hotel'}',
          style: const TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w900,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          '${hotel['locality'] ?? widget.areaName} · ${_title('${hotel['accommodation_type'] ?? 'hotel'}')}',
          style: const TextStyle(
            fontSize: 12,
            color: Colors.white70,
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            const Icon(
              Icons.star_rounded,
              color: gold,
              size: 18,
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                _rating(hotel),
                style: const TextStyle(fontSize: 12),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        _priceInformation(hotel),
        const SizedBox(height: 10),
        Text(
          '${hotel['description'] ?? 'Hotel description unavailable.'}',
          maxLines: 3,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            fontSize: 12,
            color: Colors.white70,
            height: 1.5,
          ),
        ),
        if (facilities.isNotEmpty) ...[
          const SizedBox(height: 10),
          Text(
            'Facilities: ${facilities.take(4).join(' · ')}',
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: mint,
              fontSize: 11,
            ),
          ),
        ],
        if (hotel['journey_match'] == true) ...[
          const SizedBox(height: 8),
          const Text(
            'Matches your journey style',
            style: TextStyle(
              color: gold,
              fontSize: 11,
            ),
          ),
        ],
        const SizedBox(height: 12),
        const Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            Text(
              'View hotel details',
              style: TextStyle(
                color: mint,
                fontWeight: FontWeight.w700,
              ),
            ),
            Icon(
              Icons.chevron_right_rounded,
              color: mint,
            ),
          ],
        ),
      ],
    );
  }

  Widget _hotelCard(
    Map<String, dynamic> hotel,
  ) {
    return Card(
      color: surface,
      margin: const EdgeInsets.only(bottom: 13),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: const BorderSide(
          color: Color(0xFF355365),
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: () => _openDetails(hotel),
        child: Padding(
          padding: const EdgeInsets.all(13),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final wide = constraints.maxWidth >= 550;

              if (wide) {
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      width: 210,
                      child: _hotelPicture(
                        hotel,
                        height: 165,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: _hotelCardBody(hotel),
                    ),
                  ],
                );
              }

              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _hotelPicture(
                    hotel,
                    height: 145,
                  ),
                  const SizedBox(height: 12),
                  _hotelCardBody(hotel),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  // ==============================
  // REUSABLE HOTEL DETAILS PANEL
  // ==============================

  Widget _informationPanel({
    required IconData icon,
    required String title,
    required Widget child,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: panel,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: const Color(0xFF355365),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                icon,
                color: mint,
                size: 21,
              ),
              const SizedBox(width: 8),
              Text(
                title,
                style: const TextStyle(
                  color: mint,
                  fontWeight: FontWeight.w800,
                  fontSize: 14,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          child,
        ],
      ),
    );
  }

  // ==============================
  // HOTEL DETAILS
  // ==============================

  Future<void> _openDetails(
    Map<String, dynamic> hotel,
  ) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF102A39),
      builder: (sheetContext) {
        return SafeArea(
          child: FractionallySizedBox(
            heightFactor: 0.85,
            child: ListView(
              padding: const EdgeInsets.all(22),
              children: [
                _hotelPicture(
                  hotel,
                  height: 185,
                ),
                const SizedBox(height: 15),
                Text(
                  '${hotel['name']}',
                  style: const TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 7),
                Text(
                  '${hotel['locality'] ?? widget.areaName}',
                  style: const TextStyle(
                    color: Colors.white70,
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    const Icon(
                      Icons.star_rounded,
                      color: gold,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        _rating(hotel),
                        style: const TextStyle(
                          color: gold,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                _priceInformation(hotel),
                const SizedBox(height: 18),

                // ABOUT HOTEL
                _informationPanel(
                  icon: Icons.info_outline_rounded,
                  title: 'ABOUT THE HOTEL',
                  child: Text(
                    '${hotel['description'] ?? 'Hotel description unavailable.'}',
                    style: const TextStyle(
                      fontSize: 13,
                      height: 1.6,
                      color: Colors.white,
                    ),
                  ),
                ),

                const SizedBox(height: 14),

                // LOCATION
                _informationPanel(
                  icon: Icons.location_on_outlined,
                  title: 'HOTEL LOCATION',
                  child: SelectableText(
                    (hotel['address'] ?? '').toString().trim().isEmpty
                        ? 'Hotel address unavailable.'
                        : hotel['address'].toString(),
                    style: const TextStyle(
                      fontSize: 13,
                      height: 1.5,
                      color: Colors.white,
                    ),
                  ),
                ),

                const SizedBox(height: 14),

                // FACILITIES
                _facilitiesSection(hotel),

                const SizedBox(height: 14),

                // ROOM SUMMARY
                if (_integer(hotel['room_type_count']) > 0)
                  _informationPanel(
                    icon: Icons.bed_outlined,
                    title: 'ROOM OPTIONS',
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${_integer(hotel['room_type_count'])} room types recorded for this hotel.',
                          style: const TextStyle(
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          'View room categories and bed arrangements during booking.',
                          style: TextStyle(
                            color: Colors.white70,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),

                const SizedBox(height: 16),

                const Text(
                  'Room prices and availability are for trip planning. A booking request does not confirm a hotel reservation or collect payment.',
                  style: TextStyle(
                    color: gold,
                    fontSize: 12,
                  ),
                ),

                const SizedBox(height: 18),

                FilledButton.icon(
                  onPressed: () {
                    Navigator.of(sheetContext).pop();

                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => CeritaTestBookingScreen(
                          hotel: hotel,
                          areaCode: widget.areaCode,
                          journeyStyle: _journey,
                          destinationSlug: widget.destinationSlug,
                          initialTotalBudget: _savedTripBudget,
                        ),
                      ),
                    );
                  },
                  icon: const Icon(
                    Icons.calendar_month_rounded,
                  ),
                  label: const Text(
                    'Continue to booking request',
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  // ==============================
  // MY BOOKING REQUESTS
  // ==============================

  Future<void> _showMyTestBookings() async {
    try {
      final response = await ApiService.instance.ceritaTestBookings();

      if (!mounted) return;

      final raw = response['bookings'];

      final bookings = raw is List
          ? raw
              .whereType<Map>()
              .map(
                (item) => Map<String, dynamic>.from(item),
              )
              .toList()
          : <Map<String, dynamic>>[];

      await showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        backgroundColor: const Color(0xFF102A39),
        builder: (context) {
          return SafeArea(
            child: FractionallySizedBox(
              heightFactor: 0.7,
              child: ListView(
                padding: const EdgeInsets.all(20),
                children: [
                  const Text(
                    'MY BOOKING REQUESTS',
                    style: TextStyle(
                      color: mint,
                      fontSize: 17,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Requests are for trip planning and do not confirm hotel reservations.',
                    style: TextStyle(
                      color: gold,
                      fontSize: 12,
                    ),
                  ),
                  const SizedBox(height: 16),
                  if (bookings.isEmpty)
                    const Text(
                      'No booking requests saved yet.',
                    ),
                  for (final booking in bookings)
                    Card(
                      color: surface,
                      child: ListTile(
                        title: Text(
                          '${booking['hotel_name']}',
                        ),
                        subtitle: Text(
                          'Request #${booking['id']} · ${booking['check_in']} to ${booking['check_out']} · ${booking['status']}',
                        ),
                        trailing: Text(
                          _price(
                            booking['hotel_total_rm'],
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          );
        },
      );
    } catch (error) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Could not load booking requests: $error',
          ),
        ),
      );
    }
  }

  // ==============================
  // MAIN PAGE
  // ==============================

  @override
  Widget build(BuildContext context) {
    final cap = double.tryParse(_budget.text.trim());

    return Scaffold(
      backgroundColor: const Color(0xFF071F2E),
      appBar: AppBar(
        title: const Text(
          'CERITA · Hotel Discovery',
        ),
        backgroundColor: const Color(0xFF112E3E),
        actions: [
          IconButton(
            tooltip: 'My booking requests',
            onPressed: _showMyTestBookings,
            icon: const Icon(
              Icons.receipt_long_rounded,
            ),
          ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            maxWidth: 1050,
          ),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(
              16,
              18,
              16,
              48,
            ),
            children: [
              // HEADER
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(22),
                  gradient: const LinearGradient(
                    colors: [
                      Color(0xFF205B56),
                      Color(0xFF112E43),
                    ],
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'CERITA / HOTEL BOOKING FIRST',
                      style: TextStyle(
                        color: gold,
                        fontSize: 11,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 1.3,
                      ),
                    ),
                    const SizedBox(height: 11),
                    Text(
                      'Stays in ${_districtName ?? widget.areaName}',
                      style: const TextStyle(
                        fontSize: 27,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    if (widget.destinationTitle != null)
                      Text(
                        'For ${widget.destinationTitle}',
                        style: const TextStyle(
                          color: Colors.white70,
                        ),
                      ),
                    const SizedBox(height: 8),
                    const Text(
                      'Explore accommodation, compare room estimates and plan your trip with the remaining budget.',
                      style: TextStyle(
                        color: Colors.white70,
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 15),

              // DESTINATION FILTER
              if (widget.destinationSlug != null && _districtId == null)
                SwitchListTile.adaptive(
                  title: Text(
                    _onlyDestination
                        ? 'Hotels linked to this destination'
                        : 'All hotels in the state',
                  ),
                  subtitle: const Text(
                    'Some destination-linked hotels may be in nearby towns.',
                  ),
                  value: _onlyDestination,
                  onChanged: (value) {
                    setState(() {
                      _onlyDestination = value;
                    });
                    _findHotels();
                  },
                ),

              // DISTRICT SELECTION
              if (_districts.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(
                    bottom: 12,
                  ),
                  child: DropdownButtonFormField<int>(
                    key: ValueKey(
                      'district_${_districtId ?? 0}_${_districts.length}',
                    ),
                    initialValue: _districts.any(
                      (district) => _integer(district['id']) == _districtId,
                    )
                        ? (_districtId ?? 0)
                        : 0,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'District / Daerah',
                    ),
                    items: [
                      DropdownMenuItem<int>(
                        value: 0,
                        child: Text(
                          'All districts in ${widget.areaName}',
                        ),
                      ),
                      for (final district in _districts)
                        DropdownMenuItem<int>(
                          value: _integer(district['id']),
                          child: Text(
                            '${district['name']}',
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                    ],
                    onChanged: (value) {
                      if (value == null) return;

                      setState(() {
                        _districtId = value == 0 ? null : value;

                        _districtName = value == 0
                            ? null
                            : _districts
                                .firstWhere(
                                  (district) =>
                                      _integer(district['id']) == value,
                                )['name']
                                .toString();

                        _onlyDestination = false;
                      });

                      _findHotels();
                    },
                  ),
                ),

              if (_districts.isEmpty && _districtId != null)
                Padding(
                  padding: const EdgeInsets.only(
                    bottom: 12,
                  ),
                  child: Text(
                    'District: ${_districtName ?? 'Selected district'}',
                    style: const TextStyle(
                      color: mint,
                    ),
                  ),
                ),

              const SizedBox(height: 8),

              // SEARCH
              TextField(
                controller: _search,
                decoration: const InputDecoration(
                  prefixIcon: Icon(
                    Icons.search_rounded,
                  ),
                  labelText: 'Hotel name, town or property type',
                ),
                onSubmitted: (_) => _findHotels(),
              ),

              const SizedBox(height: 12),

              // FILTERS
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  SizedBox(
                    width: 175,
                    child: TextField(
                      controller: _budget,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Hotel budget (RM/night)',
                      ),
                      onSubmitted: (_) => _findHotels(),
                    ),
                  ),
                  SizedBox(
                    width: 180,
                    child: DropdownButtonFormField<String>(
                      initialValue: _journey,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Journey type',
                      ),
                      items: journeyOptions.map(
                        (journey) {
                          return DropdownMenuItem(
                            value: journey,
                            child: Text(
                              _title(journey),
                            ),
                          );
                        },
                      ).toList(),
                      onChanged: (value) {
                        if (value != null) {
                          setState(() {
                            _journey = value;
                          });
                        }
                      },
                    ),
                  ),
                  SizedBox(
                    width: 180,
                    child: DropdownButtonFormField<String>(
                      initialValue: _facility,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Facility',
                      ),
                      items: amenityOptions.map(
                        (facility) {
                          return DropdownMenuItem(
                            value: facility,
                            child: Text(
                              _title(facility),
                            ),
                          );
                        },
                      ).toList(),
                      onChanged: (value) {
                        if (value != null) {
                          setState(() {
                            _facility = value;
                          });
                        }
                      },
                    ),
                  ),
                  SizedBox(
                    width: 170,
                    child: DropdownButtonFormField<int>(
                      initialValue: _minRating,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Minimum verified rating',
                      ),
                      items: [0, 3, 4, 5].map(
                        (rating) {
                          return DropdownMenuItem(
                            value: rating,
                            child: Text(
                              rating == 0
                                  ? 'Any rating'
                                  : '$rating stars or higher',
                            ),
                          );
                        },
                      ).toList(),
                      onChanged: (value) {
                        if (value != null) {
                          setState(() {
                            _minRating = value;
                          });
                        }
                      },
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 14),

              // SEARCH BUTTON
              FilledButton.icon(
                onPressed: _loading ? null : _findHotels,
                icon: const Icon(
                  Icons.tune_rounded,
                ),
                label: Text(
                  _loading
                      ? 'Loading hotels...'
                      : 'Show hotels matching my preferences',
                ),
              ),

              if (_loading)
                const Padding(
                  padding: EdgeInsets.symmetric(
                    vertical: 10,
                  ),
                  child: LinearProgressIndicator(),
                ),

              if (_error != null)
                Padding(
                  padding: const EdgeInsets.symmetric(
                    vertical: 10,
                  ),
                  child: Text(
                    _error!,
                    style: const TextStyle(
                      color: Color(0xFFFFB6A5),
                    ),
                  ),
                ),

              const SizedBox(height: 22),

              // RESULTS
              if (_searched) ...[
                Text(
                  '${_hotels.length} hotels in ${_districtName ?? widget.areaName} · RM ${cap?.toStringAsFixed(0) ?? '-'} nightly cap',
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 5),
                const Text(
                  'Compare hotel information, facilities and room estimates.',
                  style: TextStyle(
                    color: gold,
                    fontSize: 12,
                  ),
                ),
                const SizedBox(height: 12),
                if (_hotels.isEmpty)
                  Text(
                    _districtId != null
                        ? 'No hotels match your filters in ${_districtName ?? 'this district'}.'
                        : 'No hotels match your filters. Try changing your preferences.',
                  ),
                for (final hotel in _hotels) _hotelCard(hotel),
                const SizedBox(height: 10),
                Text(
                  _notice,
                  style: const TextStyle(
                    color: Colors.white60,
                    fontSize: 12,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
