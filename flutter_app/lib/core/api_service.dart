import 'dart:async';
import 'dart:convert';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;

// 10.0.2.2 = your Windows computer as seen by the Android emulator.
// Set API_BASE_URL with --dart-define when running Flutter.
const apiBaseUrl = String.fromEnvironment(
  'API_BASE_URL',
  defaultValue: 'http://10.0.2.2:4000',
);

class ApiException implements Exception {
  final String message;
  final int? status;
  const ApiException(this.message, [this.status]);

  @override
  String toString() => message;
}

class AuthUser {
  final String name;
  final String role;
  const AuthUser({required this.name, required this.role});

  bool get isAdmin => role == 'admin';

  factory AuthUser.fromResponse(Map<String, dynamic> response) {
    final raw = response['user'];
    if (raw is! Map) {
      throw const ApiException('The server did not return an account.');
    }
    return AuthUser(
      name: (raw['name'] ?? 'Traveler').toString(),
      role: (raw['role'] ?? 'traveler').toString(),
    );
  }
}

class ApiService {
  ApiService._();
  static final instance = ApiService._();
  static const _storage = FlutterSecureStorage();
  String? _token;

  bool get hasSession => _token != null && _token!.isNotEmpty;

  Future<void> restoreSession() async {
    _token = await _storage.read(key: 'smart_travel_token');
  }

  Future<void> saveSession(String token) async {
    _token = token;
    await _storage.write(key: 'smart_travel_token', value: token);
  }

  Future<void> logout() async {
    _token = null;
    await _storage.delete(key: 'smart_travel_token');
  }

  Future<Map<String, dynamic>> _request(
    String method,
    String endpoint, [
    Map<String, dynamic>? body,
  ]) async {
    final uri = Uri.parse('$apiBaseUrl/api/$endpoint');
    final headers = <String, String>{
      'Content-Type': 'application/json',
      if (_token != null) 'Authorization': 'Bearer $_token',
    };
    http.Response response;
    try {
      if (method == 'POST') {
        response = await http
            .post(uri, headers: headers, body: jsonEncode(body))
            .timeout(const Duration(seconds: 18));
      } else if (method == 'PUT') {
        response = await http
            .put(uri, headers: headers, body: jsonEncode(body))
            .timeout(const Duration(seconds: 18));
      } else {
        response = await http
            .get(uri, headers: headers)
            .timeout(const Duration(seconds: 18));
      }
    } on TimeoutException {
      throw const ApiException('Server timed out. Please try again.');
    } catch (_) {
      throw const ApiException(
        'Cannot reach the server. Start Node.js and MySQL, then retry.',
      );
    }

    late Map<String, dynamic> result;
    try {
      result = Map<String, dynamic>.from(jsonDecode(response.body) as Map);
    } catch (_) {
      throw ApiException('Unexpected response from server (${response.statusCode}).');
    }
    if (response.statusCode >= 400) {
      throw ApiException(
        (result['error'] ?? 'Something went wrong.').toString(),
        response.statusCode,
      );
    }
    return result;
  }

  Future<AuthUser> register({
    required String name,
    required String email,
    required String password,
    required String role,
    String? adminInviteCode,
  }) async {
    final result = await _request('POST', 'auth/register', {
      'name': name.trim(),
      'email': email.trim().toLowerCase(),
      'password': password,
      'role': role,
      if (role == 'admin') 'adminInviteCode': adminInviteCode ?? '',
    });
    final token = result['token'];
    if (token is! String || token.isEmpty) {
      throw const ApiException('Server did not issue a login session.');
    }
    await saveSession(token);
    return AuthUser.fromResponse(result);
  }

  Future<AuthUser> login({required String email, required String password}) async {
    final result = await _request('POST', 'auth/login', {
      'email': email.trim().toLowerCase(),
      'password': password,
    });
    final token = result['token'];
    if (token is! String || token.isEmpty) {
      throw const ApiException('Server did not issue a login session.');
    }
    await saveSession(token);
    return AuthUser.fromResponse(result);
  }

  /// Returns the same generic message even for an unknown email address.
  Future<void> requestPasswordReset({required String email}) async {
    await _request('POST', 'auth/request-password-reset', {
      'email': email.trim().toLowerCase(),
    });
  }

  Future<void> resetPassword({
    required String email,
    required String code,
    required String newPassword,
  }) async {
    await _request('POST', 'auth/reset-password', {
      'email': email.trim().toLowerCase(),
      'code': code.trim(),
      'newPassword': newPassword,
    });
    // Any existing session was invalidated by the reset.
    await logout();
  }

  Future<AuthUser> currentUser() async {
    final result = await _request('GET', 'me');
    return AuthUser.fromResponse(result);
  }
 
  Future<Map<String, dynamic>> homeData() async {
  return await _request('GET', 'me');
  }

  // LESSON 03: all Malaysian states and federal territories.
  Future<Map<String, dynamic>> destinationAreas() async {
    return await _request('GET', 'destinations/areas');
  }

  // LESSON 03.1: retrieve all 160 district statistical units.
  Future<Map<String, dynamic>> destinationDistricts() async {
    return await _request('GET', 'destinations/districts');
  }

  Future<Map<String, dynamic>> destinationList() async {
    return await _request('GET', 'destinations');
  }

  Future<Map<String, dynamic>> destinationDetail(String slug) async {
    return await _request('GET',
      'destinations/${Uri.encodeComponent(slug)}');
  }

  // Lesson 04.1: longer timeout for user-triggered map data search.
  Future<Map<String, dynamic>> hotelsNearDestination(String slug) async {
    final uri = Uri.parse('$apiBaseUrl/api/hotels/nearby?slug=${Uri.encodeQueryComponent(slug)}');
    http.Response response;
    try {
      response = await http.get(uri, headers: <String, String>{
        'Content-Type': 'application/json',
        if (_token != null) 'Authorization': 'Bearer $_token',
      }).timeout(const Duration(seconds: 95));
    } on TimeoutException {
      throw const ApiException('Hotel search took too long. Try again later.');
    } catch (_) {
      throw const ApiException('Could not connect to the hotel search service.');
    }
    Map<String, dynamic> result;
    try {
      result = Map<String, dynamic>.from(jsonDecode(response.body) as Map);
    } catch (_) {
      throw ApiException('Invalid hotel response (${response.statusCode}).');
    }
    if (response.statusCode >= 400) {
      throw ApiException((result['error'] ?? 'Hotel search failed.').toString(),
        response.statusCode);
    }
    return result;
  }

  // Lesson 05: every request uses the existing authenticated _request().
  Future<Map<String, dynamic>> smartTripStates() async {
    return _request('GET', 'smart-trips/states');
  }

  Future<Map<String, dynamic>> smartTripHotels(String state, double hotelCap,
      {String journeyStyle = 'nature'}) async {
    return _request('GET',
      'smart-trips/hotels?state=${Uri.encodeQueryComponent(state)}&hotel_budget_nightly=$hotelCap&journey_style=${Uri.encodeQueryComponent(journeyStyle)}');
  }

  Future<Map<String, dynamic>> rateSmartTripItem(Map<String, dynamic> details) async {
    return _request('POST', 'smart-trips/ratings', details);
  }

  Future<Map<String, dynamic>> generateSmartTrip(Map<String, dynamic> preferences) async {
    return _request('POST', 'smart-trips/generate', preferences);
  }

  Future<Map<String, dynamic>> latestSmartTrip() async {
    return _request('GET', 'smart-trips/latest');
  }

  // CERITA Module 01: MySQL-only hotel discovery with optional documented filters.
  Future<Map<String, dynamic>> ceritaBrowseHotels({
    required String state,
    required double hotelCap,
    required String journeyStyle,
    String? destinationSlug,
    int? districtId,
    String search = '',
    String facility = '',
    num minRating = 0,
  }) async {
    final args = <String, String>{
      'state': state,
      if (districtId != null) 'district_id': '$districtId',
      'hotel_budget_nightly': hotelCap.toStringAsFixed(2),
      'journey_style': journeyStyle,
      'min_rating': '$minRating',
      if (destinationSlug != null) 'destination_slug': destinationSlug,
      if (search.trim().isNotEmpty) 'q': search.trim(),
      if (facility.isNotEmpty) 'facility': facility,
    };
    final query = Uri(queryParameters: args).query;
    return _request('GET', 'cerita-hotels/browse?$query');
  }

  // Retrieve room types for a selected hotel.
  Future<Map<String, dynamic>> ceritaGetHotelRooms(int hotelId) {
    if (hotelId <= 0) {
      throw ArgumentError('Invalid hotel ID');
    }

    return _request(
      'GET',
      'cerita-hotels/$hotelId/rooms',
    );
  }

  Future<Map<String, dynamic>> ceritaCreateTestBooking(
      Map<String, dynamic> details) async {
    return _request('POST', 'cerita-hotels/test-bookings', details);
  }

  Future<Map<String, dynamic>> ceritaTestBookings() async {
    return _request('GET', 'cerita-hotels/test-bookings');
  }

  Future<Map<String, dynamic>> adminSummary() async {
    return await _request('GET', 'admin/summary');
  }

  Future<void> savePreferences({
    required List<String> interests,
    required double budget,
    required int days,
  }) async {
    if (interests.isEmpty) {
      throw const ApiException('Choose at least one travel interest.');
    }
    await _request('PUT', 'preferences', {
      'interests': interests.join(','),
      'travel_style': interests.first,
      'budget': budget.round(),
      'duration_days': days,
    });
  }
}
