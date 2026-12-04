import 'package:flutter_test/flutter_test.dart';
import 'package:smart_travel_malaysia/core/validators.dart';

void main() {
  test('user name validation', () {
    expect(TravelValidators.name('A'), isNotNull);
    expect(TravelValidators.name('Aina Sofea'), isNull);
  });

  test('email validation', () {
    expect(TravelValidators.email('invalid'), isNotNull);
    expect(TravelValidators.email('test@example.com'), isNull);
  });

  test('password validation', () {
    expect(TravelValidators.password('abcdefg'), isNotNull);
    expect(TravelValidators.password('abcdefgh'), isNotNull);
    expect(TravelValidators.password('Travel2026!'), isNull);
  });

  test('confirm password validation', () {
    expect(TravelValidators.confirmPassword('a', 'b'), isNotNull);
    expect(TravelValidators.confirmPassword('Travel2026!', 'Travel2026!'), isNull);
  });
}
