import 'package:flutter/material.dart';
import '../core/api_service.dart';

class CeritaTestBookingScreen extends StatefulWidget {
  final Map<String, dynamic> hotel;
  final Map<String, dynamic>? selectedRoom;
  final String areaCode;
  final String journeyStyle;
  final String? destinationSlug;
  final double? initialTotalBudget;

  const CeritaTestBookingScreen({
    super.key,
    required this.hotel,
    required this.areaCode,
    required this.journeyStyle,
    this.selectedRoom,
    this.destinationSlug,
    this.initialTotalBudget,
  });

  @override
  State<CeritaTestBookingScreen> createState() =>
      _CeritaTestBookingScreenState();
}

class _CeritaTestBookingScreenState extends State<CeritaTestBookingScreen> {
  static const mint = Color(0xFF73E0C1);
  static const gold = Color(0xFFF5CA78);

  late DateTimeRange dates;
  late final TextEditingController totalCtrl;
  late final TextEditingController capCtrl;

  final nightlyCtrl = TextEditingController();
  final mealCtrl = TextEditingController(text: '45');
  final transportCtrl = TextEditingController(text: '60');

  int guests = 2;
  int rooms = 1;

  bool saving = false;
  bool generating = false;

  Map<String, dynamic>? reservation;
  Map<String, dynamic>? itinerary;

  String? error;
  List<String> interests = [];

  @override
  void initState() {
    super.initState();

    final today = _malaysiaToday();

    final d = DateTime(
      today.year,
      today.month,
      today.day + 1,
    );

    dates = DateTimeRange(
      start: d,
      end: DateTime(d.year, d.month, d.day + 2),
    );

    final selectedRoomPrice = num.tryParse(
      '${widget.selectedRoom?['nightly_rm'] ?? ''}',
    );

    final hotelPrice = num.tryParse(
      '${widget.hotel['nightly_rm'] ?? ''}',
    );

    final price = selectedRoomPrice ?? hotelPrice;

    if (selectedRoomPrice != null && selectedRoomPrice > 0) {
      nightlyCtrl.text = selectedRoomPrice.toStringAsFixed(2);
    }

    final cap = price != null
        ? (price + 50).ceil().clamp(100, 10000).toString()
        : '300';

    capCtrl = TextEditingController(text: cap);

    totalCtrl = TextEditingController(
      text: (widget.initialTotalBudget ?? 1500)
          .round()
          .clamp(100, 10000)
          .toString(),
    );

    _loadInterests();
  }

  // Get room type ID from selected room.
  // Never substitute hotel_id for room_type_id.

  int? get _selectedRoomTypeId {
    final room = widget.selectedRoom;

    if (room == null) return null;

    final raw = room['room_type_id'] ?? room['id'];

    final id = int.tryParse('$raw');

    if (id == null || id <= 0) {
      return null;
    }

    return id;
  }

  Future<void> _loadInterests() async {
    try {
      final data = await ApiService.instance.homeData();

      final prefs = data['preferences'];

      if (prefs is Map) {
        interests = '${prefs['interests'] ?? ''}'
            .split(',')
            .map((s) => s.trim().toLowerCase())
            .where((s) => s.isNotEmpty)
            .take(10)
            .toList();
      }
    } catch (_) {
      // Itinerary still uses journey style.
    }
  }

  @override
  void dispose() {
    totalCtrl.dispose();
    capCtrl.dispose();
    nightlyCtrl.dispose();
    mealCtrl.dispose();
    transportCtrl.dispose();
    super.dispose();
  }

  String _ymd(DateTime d) {
    return '${d.year.toString().padLeft(4, '0')}-'
        '${d.month.toString().padLeft(2, '0')}-'
        '${d.day.toString().padLeft(2, '0')}';
  }

  String _date(DateTime d) {
    return '${d.day}/${d.month}/${d.year}';
  }

  String _rm(Object? n) {
    final v = num.tryParse('$n');

    return v == null ? 'Not recorded' : 'RM ${v.toStringAsFixed(2)}';
  }

  num? _value(TextEditingController ctrl) {
    return num.tryParse(ctrl.text.trim());
  }

  DateTime _malaysiaToday() {
    final now = DateTime.now().toUtc().add(
      const Duration(hours: 8),
    );

    return DateTime(now.year, now.month, now.day);
  }

  int _stayNights(DateTimeRange range) {
    final start = DateTime.utc(
      range.start.year,
      range.start.month,
      range.start.day,
    );

    final end = DateTime.utc(
      range.end.year,
      range.end.month,
      range.end.day,
    );

    return end.difference(start).inDays;
  }

  Future<void> _chooseDates() async {
    final today = _malaysiaToday();

    final lastDate = DateTime(
      today.year,
      today.month,
      today.day + 730,
    );

    final initialRange =
        dates.start.isBefore(today) ||
        dates.end.isAfter(lastDate) ||
        _stayNights(dates) < 1 ||
        _stayNights(dates) > 13
            ? DateTimeRange(
                start: today,
                end: DateTime(
                  today.year,
                  today.month,
                  today.day + 1,
                ),
              )
            : dates;

    final chosen = await showDateRangePicker(
      context: context,
      firstDate: today,
      lastDate: lastDate,
      initialDateRange: initialRange, currentDate: today,
      helpText: 'Select check-in and check-out (1–13 nights)',
    );

    if (chosen != null && mounted) {
      final selectedNights = _stayNights(chosen);

      if (chosen.start.isBefore(_malaysiaToday()) ||
          selectedNights < 1 ||
          selectedNights > 13) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Please select valid travel dates '
              'for a stay of 1 to 13 nights.',
            ),
          ),
        );
        return;
      }
      setState(() {
        dates = chosen;
        reservation = null;
        itinerary = null;
        error = null;
      });
    }
  }

  // Build API request.

  Map<String, dynamic>? _requestBody() {
    final total = _value(totalCtrl)?.toDouble();
    final cap = _value(capCtrl)?.toDouble();
    final meal = _value(mealCtrl)?.toDouble();

    final transport = _value(transportCtrl)?.toDouble();

    final estimate = nightlyCtrl.text.trim().isEmpty
        ? null
        : _value(nightlyCtrl)?.toDouble();

    if (total == null ||
        total < 100 ||
        total > 10000 ||
        cap == null ||
        cap < 1 ||
        cap > 10000 ||
        meal == null ||
        meal < 0 ||
        transport == null ||
        transport < 0 ||
        (nightlyCtrl.text.trim().isNotEmpty &&
            (estimate == null || estimate <= 0))) {
      return null;
    }

    final nights = _stayNights(dates);

    if (dates.start.isBefore(_malaysiaToday()) ||
        nights < 1 ||
        nights > 13) {
      return null;
    }

    return {
      'hotel_id': widget.hotel['hotel_id'],
      if (_selectedRoomTypeId != null) 'room_type_id': _selectedRoomTypeId,
      'state': widget.areaCode,
      if (widget.destinationSlug != null)
        'destination_slug': widget.destinationSlug,
      'check_in': _ymd(dates.start),
      'check_out': _ymd(dates.end),
      'total_budget_rm': total,
      'hotel_budget_nightly_rm': cap,
      if (estimate != null) 'nightly_estimate_rm': estimate,
      'guests': guests,
      'rooms': rooms,
      'meal_per_person_day_rm': meal,
      'transport_per_group_day_rm': transport,
    };
  }

  // Display errors.

  void _showError(String msg) {
    if (!mounted) return;

    setState(() {
      error = msg;
    });

    ScaffoldMessenger.of(context).hideCurrentSnackBar();

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor: const Color(0xFFB74444),
        duration: const Duration(seconds: 6),
      ),
    );
  }

  // Save booking request.

  Future<void> _saveReservation() async {
    if (saving || reservation != null) {
      return;
    }

    if (widget.selectedRoom != null && _selectedRoomTypeId == null) {
      _showError(
        'The selected room has no valid room type ID. '
        'Please check that the hotel selection page '
        'passes room_type_id with the room details.',
      );
      return;
    }

    final body = _requestBody();

    if (body == null) {
      _showError(
        'Please check your dates and budget fields. '
        'The total travel budget must be between '
        'RM100 and RM10,000.',
      );
      return;
    }

    if (widget.hotel['nightly_rm'] == null &&
        !body.containsKey('nightly_estimate_rm')) {
      _showError(
        'No checked hotel price is available. '
        'Please enter your own nightly estimate '
        'for travel planning.',
      );
      return;
    }

    setState(() {
      saving = true;
      error = null;
      reservation = null;
      itinerary = null;
    });

    try {
      final response = await ApiService.instance.ceritaCreateTestBooking(body);

      if (!mounted) return;

      final missingRoomInResponse =
          widget.selectedRoom != null && response['room_type_id'] == null;

      setState(() {
        reservation = response;

        if (missingRoomInResponse) {
          error = 'The booking request was recorded, '
              'but the backend did not link the selected room. '
              'Please check the Node.js booking endpoint. '
              'Do not submit this request again.';
        }
      });

      final bookingId = response['booking_id']?.toString() ?? 'N/A';

      ScaffoldMessenger.of(context).hideCurrentSnackBar();

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: missingRoomInResponse
              ? const Color(0xFFB56B32)
              : const Color(0xFF176C5E),
          duration: const Duration(seconds: 7),
          content: Text(
            missingRoomInResponse
                ? 'Booking request #$bookingId was recorded, '
                    'but the room was not linked.'
                : 'Booking request #$bookingId recorded successfully. '
                    'No room has been reserved and no payment was taken.',
          ),
        ),
      );
    } catch (e) {
      _showError(
        'Unable to save booking request: $e',
      );
    } finally {
      if (mounted) {
        setState(() {
          saving = false;
        });
      }
    }
  }

  // Generate itinerary from remaining budget.

  Future<void> _generatePlan() async {
    final body = _requestBody();

    if (body == null || reservation == null) {
      return;
    }

    if (generating) return;

    setState(() {
      generating = true;
      error = null;
    });

    try {
      final plan = await ApiService.instance.generateSmartTrip({
        ...body,
        'journey_style': widget.journeyStyle,
        'interests': interests,
      });

      if (!mounted) return;

      setState(() {
        itinerary = plan;
      });
    } catch (e) {
      _showError(e.toString());
    } finally {
      if (mounted) {
        setState(() {
          generating = false;
        });
      }
    }
  }

  // Budget input field.

  Widget _moneyField(
    String label,
    TextEditingController ctrl, {
    String? hint,
  }) {
    return TextField(
      controller: ctrl,
      keyboardType: const TextInputType.numberWithOptions(
        decimal: true,
      ),
      onChanged: (_) {
        if (reservation != null || itinerary != null || error != null) {
          setState(() {
            reservation = null;
            itinerary = null;
            error = null;
          });
        }
      },
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
      ),
    );
  }

  // Guest and room counters.

  Widget _counter(
    String name,
    int count,
    VoidCallback minus,
    VoidCallback plus,
  ) {
    return Row(
      children: [
        Expanded(child: Text(name)),
        IconButton(
          onPressed: minus,
          icon: const Icon(
            Icons.remove_circle_outline,
          ),
        ),
        Text(
          '$count',
          style: const TextStyle(
            fontWeight: FontWeight.w900,
          ),
        ),
        IconButton(
          onPressed: plus,
          icon: const Icon(
            Icons.add_circle_outline,
          ),
        ),
      ],
    );
  }

  // Budget result row.

  Widget _budgetRow(
    String title,
    Object? value, {
    bool strong = false,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(
        vertical: 5,
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              title,
              style: TextStyle(
                fontWeight: strong ? FontWeight.bold : FontWeight.normal,
              ),
            ),
          ),
          Text(
            _rm(value),
            style: TextStyle(
              color: strong ? mint : Colors.white,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }

  // Itinerary display.

  Widget _itineraryView(Map<String, dynamic> data) {
    final plan = data['plan'];

    if (plan is! Map) {
      return const Text(
        'Your itinerary could not be displayed.',
      );
    }

    final budget = plan['budget'];
    final rawDays = plan['itinerary'];
    final days = rawDays is List ? rawDays : <dynamic>[];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'YOUR PERSONALIZED ITINERARY',
          style: TextStyle(
            color: mint,
            fontWeight: FontWeight.w900,
            fontSize: 17,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          'Itinerary #${data['plan_id'] ?? 'N/A'}',
          style: const TextStyle(
            color: Colors.white70,
            fontSize: 13,
          ),
        ),
        const SizedBox(height: 16),
        if (budget is Map)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: const Color(0xFF153B3E),
              borderRadius: BorderRadius.circular(15),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'ATTRACTION BUDGET',
                  style: TextStyle(
                    color: mint,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 12),
                _budgetRow(
                  'Known admission fees',
                  budget['priced_admissions_rm'],
                ),
                const Divider(),
                _budgetRow(
                  'Budget not yet allocated',
                  budget['unallocated_rm'],
                  strong: true,
                ),
                const SizedBox(height: 8),
                const Text(
                  'Some activity fees have not been verified. '
                  'The unallocated budget may still need to '
                  'cover additional expenses.',
                  style: TextStyle(
                    color: gold,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
        const SizedBox(height: 20),
        if (days.isEmpty)
          const Text(
            'No itinerary activities are available yet.',
          ),
        for (final rawDay in days)
          if (rawDay is Map)
            Builder(
              builder: (context) {
                final rawStops = rawDay['stops'];

                final stops = rawStops is List ? rawStops : <dynamic>[];

                final dateValue = DateTime.tryParse(
                  '${rawDay['date'] ?? ''}',
                );

                final dateText = dateValue == null
                    ? '${rawDay['date'] ?? ''}'
                    : '${dateValue.day}/'
                        '${dateValue.month}/'
                        '${dateValue.year}';

                return Container(
                  width: double.infinity,
                  margin: const EdgeInsets.only(bottom: 16),
                  padding: const EdgeInsets.all(17),
                  decoration: BoxDecoration(
                    color: const Color(0xFF173F4C),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: mint.withValues(alpha: 0.35),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(
                            Icons.calendar_today_rounded,
                            color: mint,
                            size: 18,
                          ),
                          const SizedBox(width: 9),
                          Expanded(
                            child: Text(
                              'DAY ${rawDay['day'] ?? ''}'
                              ' · $dateText',
                              style: const TextStyle(
                                color: mint,
                                fontWeight: FontWeight.w900,
                                fontSize: 16,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 15),
                      if (stops.isEmpty)
                        const Text(
                          'Free time — no attractions scheduled.',
                          style: TextStyle(
                            color: Colors.white70,
                          ),
                        ),
                      for (final rawStop in stops)
                        if (rawStop is Map)
                          Container(
                            width: double.infinity,
                            margin: const EdgeInsets.only(
                              bottom: 12,
                            ),
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: const Color(0xFF214B55),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${rawStop['title'] ?? 'Attraction'}',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 16,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                const SizedBox(height: 7),
                                Row(
                                  children: [
                                    const Icon(
                                      Icons.location_on_outlined,
                                      color: mint,
                                      size: 16,
                                    ),
                                    const SizedBox(width: 5),
                                    Expanded(
                                      child: Text(
                                        '${rawStop['locality'] ?? 'Location unavailable'}'
                                        ' · '
                                        '${rawStop['category'] ?? 'Attraction'}',
                                        style: const TextStyle(
                                          color: Colors.white70,
                                          fontSize: 12,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                if (rawStop['visit_tip'] != null) ...[
                                  const SizedBox(height: 10),
                                  Text(
                                    '${rawStop['visit_tip']}',
                                    style: const TextStyle(
                                      color: Colors.white,
                                      height: 1.5,
                                    ),
                                  ),
                                ],
                                const SizedBox(height: 10),
                                if (rawStop['estimated_group_fee_rm'] != null)
                                  Text(
                                    'Estimated group admission: '
                                    '${_rm(rawStop['estimated_group_fee_rm'])}',
                                    style: const TextStyle(
                                      color: mint,
                                      fontSize: 12,
                                    ),
                                  )
                                else
                                  const Text(
                                    'Admission fee: Not yet verified',
                                    style: TextStyle(
                                      color: gold,
                                      fontSize: 12,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                      if (rawDay['note'] != null) ...[
                        const SizedBox(height: 5),
                        Text(
                          '${rawDay['note']}',
                          style: const TextStyle(
                            color: Colors.white60,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ],
                  ),
                );
              },
            ),
        const SizedBox(height: 8),
        const Text(
          'This itinerary is based on your preferences '
          'and available attraction information. '
          'Please verify operating hours, entrance fees, '
          'transport arrangements and travel distances '
          'before visiting.',
          style: TextStyle(
            color: gold,
            fontSize: 12,
            height: 1.5,
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final quoted = widget.hotel['nightly_rm'];

    final basis = quoted == null
        ? 'No checked hotel price recorded.'
        : 'Checked indicative nightly rate: '
            '${_rm(quoted)}.';

    return Scaffold(
      backgroundColor: const Color(0xFF071F2E),
      appBar: AppBar(
        title: const Text(
          'CERITA · Hotel Booking',
        ),
        backgroundColor: const Color(0xFF112E3E),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            maxWidth: 730,
          ),
          child: ListView(
            padding: const EdgeInsets.all(19),
            children: [
              // Hotel information.

              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: const Color(0xFF153B3E),
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Row(
                      children: [
                        Icon(
                          Icons.hotel_rounded,
                          color: mint,
                        ),
                        SizedBox(width: 9),
                        Text(
                          'HOTEL BOOKING',
                          style: TextStyle(
                            color: mint,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 9),
                    Text(
                      '${widget.hotel['name']}',
                      style: const TextStyle(
                        fontSize: 23,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(basis),
                    const SizedBox(height: 7),
                    const Text(
                      'Booking requests do not reserve '
                      'a room or process payment.',
                      style: TextStyle(
                        color: gold,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 18),

              // Selected room information.

              if (widget.selectedRoom != null) ...[
                Builder(
                  builder: (context) {
                    final room = widget.selectedRoom!;

                    final roomName = '${room['room_name'] ?? 'Selected Room'}';

                    final bedType = '${room['bed_configuration'] ?? ''}'.trim();

                    final maxGuests = room['max_guests'];

                    final nightlyPrice = num.tryParse(
                      '${room['nightly_rm'] ?? ''}',
                    );

                    final nights = _stayNights(dates);

                    final estimatedTotal = nightlyPrice == null
                        ? null
                        : nightlyPrice * nights * rooms;

                    return Container(
                      width: double.infinity,
                      margin: const EdgeInsets.only(
                        bottom: 18,
                      ),
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(
                        color: const Color(0xFF173F4C),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: mint,
                          width: 1.2,
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Row(
                            children: [
                              Icon(
                                Icons.bed_rounded,
                                color: mint,
                                size: 23,
                              ),
                              SizedBox(width: 9),
                              Text(
                                'YOUR SELECTED ROOM',
                                style: TextStyle(
                                  color: mint,
                                  fontSize: 15,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 15),
                          Text(
                            roomName,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          if (bedType.isNotEmpty) ...[
                            const SizedBox(
                              height: 8,
                            ),
                            Row(
                              children: [
                                const Icon(
                                  Icons.bed_outlined,
                                  color: Colors.white70,
                                  size: 18,
                                ),
                                const SizedBox(
                                  width: 8,
                                ),
                                Expanded(
                                  child: Text(
                                    bedType,
                                    style: const TextStyle(
                                      color: Colors.white70,
                                      fontSize: 13,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                          if (maxGuests != null) ...[
                            const SizedBox(
                              height: 7,
                            ),
                            Row(
                              children: [
                                const Icon(
                                  Icons.people_outline,
                                  color: Colors.white70,
                                  size: 18,
                                ),
                                const SizedBox(
                                  width: 8,
                                ),
                                Text(
                                  'Up to $maxGuests guests per room',
                                  style: const TextStyle(
                                    color: Colors.white70,
                                    fontSize: 13,
                                  ),
                                ),
                              ],
                            ),
                          ],
                          const Divider(height: 27),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Text(
                                'Room price / night',
                                style: TextStyle(
                                  color: Colors.white70,
                                ),
                              ),
                              Text(
                                _rm(nightlyPrice),
                                style: const TextStyle(
                                  color: mint,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Text(
                            '$nights nights x $rooms room(s)',
                            style: const TextStyle(
                              color: Colors.white70,
                              fontSize: 12,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Expanded(
                                child: Text(
                                  'Estimated Hotel Total',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 15,
                                  ),
                                ),
                              ),
                              Text(
                                _rm(estimatedTotal),
                                style: const TextStyle(
                                  color: mint,
                                  fontWeight: FontWeight.w900,
                                  fontSize: 19,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          const Text(
                            'Indicative room price for trip '
                            'planning. A reservation is '
                            'not yet confirmed.',
                            style: TextStyle(
                              color: Colors.white60,
                              fontSize: 11,
                              height: 1.5,
                            ),
                          ),
                          if (_selectedRoomTypeId == null) ...[
                            const SizedBox(
                              height: 12,
                            ),
                            const Text(
                              'Room identification is missing. '
                              'The booking request cannot be '
                              'submitted until the selected '
                              'room ID is available.',
                              style: TextStyle(
                                color: gold,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ],
                      ),
                    );
                  },
                ),
              ],

              // Dates.

              OutlinedButton.icon(
                onPressed: _chooseDates,
                icon: const Icon(
                  Icons.date_range,
                ),
                label: Text(
                  'Dates: ${_date(dates.start)} '
                  '→ ${_date(dates.end)}',
                ),
              ),

              const SizedBox(height: 11),

              // Guest counter.

              _counter(
                'Guests',
                guests,
                () {
                  if (guests > 1) {
                    setState(() {
                      guests--;
                      reservation = null;
                      itinerary = null;
                      error = null;
                    });
                  }
                },
                () {
                  if (guests < 8) {
                    setState(() {
                      guests++;
                      reservation = null;
                      itinerary = null;
                      error = null;
                    });
                  }
                },
              ),

              // Room counter.

              _counter(
                'Rooms',
                rooms,
                () {
                  if (rooms > 1) {
                    setState(() {
                      rooms--;
                      reservation = null;
                      itinerary = null;
                      error = null;
                    });
                  }
                },
                () {
                  if (rooms < 4) {
                    setState(() {
                      rooms++;
                      reservation = null;
                      itinerary = null;
                      error = null;
                    });
                  }
                },
              ),

              const Divider(height: 25),

              // Budget fields.

              _moneyField(
                'Total travel budget (RM)',
                totalCtrl,
              ),

              const SizedBox(height: 12),

              _moneyField(
                'Maximum hotel price per room/night (RM)',
                capCtrl,
              ),

              const SizedBox(height: 12),

              _moneyField(
                'Your own nightly price estimate (RM)',
                nightlyCtrl,
                hint: 'Leave blank to use checked '
                    'indicative rate, if available',
              ),

              const SizedBox(height: 10),

              const Text(
                'A personal estimate is not a verified '
                'quote. If entered, it will be recorded '
                'as traveler_estimate.',
                style: TextStyle(
                  color: gold,
                  fontSize: 12,
                ),
              ),

              const SizedBox(height: 12),

              _moneyField(
                'Meal allowance per person/day (RM)',
                mealCtrl,
              ),

              const SizedBox(height: 12),

              _moneyField(
                'Transport allowance per group/day (RM)',
                transportCtrl,
              ),

              // Error message.

              if (error != null)
                Padding(
                  padding: const EdgeInsets.only(
                    top: 12,
                  ),
                  child: Text(
                    error!,
                    style: const TextStyle(
                      color: Color(0xFFFFA5A5),
                    ),
                  ),
                ),

              const SizedBox(height: 18),

              // Save button.

              FilledButton.icon(
                onPressed:
                    (saving || reservation != null) ? null : _saveReservation,
                icon: const Icon(
                  Icons.save_rounded,
                ),
                label: Text(
                  saving
                      ? 'Saving booking request...'
                      : reservation != null
                          ? 'Booking request recorded'
                          : 'Save Booking Request',
                ),
              ),

              // Booking result.

              if (reservation != null) ...[
                const SizedBox(height: 22),

                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: const Color(0xFF143B43),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'BOOKING REQUEST RECORDED',
                        style: TextStyle(
                          color: mint,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        'Booking request #'
                        '${reservation!['booking_id']}',
                      ),
                      const SizedBox(height: 13),
                      if (reservation!['budget'] is Map) ...[
                        _budgetRow(
                          'Accommodation cost',
                          (reservation!['budget'] as Map)['hotel_rm'],
                        ),
                        _budgetRow(
                          'Meal allowance',
                          (reservation!['budget'] as Map)['meals_rm'],
                        ),
                        _budgetRow(
                          'Transport allowance',
                          (reservation!['budget'] as Map)['transport_rm'],
                        ),
                        const Divider(),
                        _budgetRow(
                          'Remaining for attractions',
                          (reservation!['budget'] as Map)['remaining_rm'],
                          strong: true,
                        ),
                      ],
                      const SizedBox(height: 7),
                      const Text(
                        'This request has not reserved '
                        'a room and no payment was taken.',
                        style: TextStyle(
                          color: gold,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 16),

                // Generate itinerary.

                FilledButton.icon(
                  onPressed: generating ? null : _generatePlan,
                  icon: const Icon(
                    Icons.auto_awesome_rounded,
                  ),
                  label: Text(
                    generating
                        ? 'Generating itinerary...'
                        : 'Generate itinerary '
                            'using remaining budget',
                  ),
                ),
              ],

              // Display generated itinerary.

              if (itinerary != null) ...[
                const SizedBox(height: 20),
                _itineraryView(itinerary!),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

// Display existing itinerary JSON safely.

class JsonLikeText {
  const JsonLikeText();

  String format(Object? value) {
    if (value is Map) {
      return value.entries
          .map(
            (e) => '${_pretty(e.key.toString())}: '
                '${format(e.value)}',
          )
          .join('\n');
    }

    if (value is List) {
      return value.map(format).join(' · ');
    }

    return '$value';
  }

  String _pretty(String s) {
    return s.replaceAll('_', ' ');
  }
}
