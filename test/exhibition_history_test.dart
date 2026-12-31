import 'package:flutter_test/flutter_test.dart';
import 'package:salone_transport_hub/services/ride_history.dart';

void main() {
  final trip = {
    'code': 'REQ-38',
    'currency': 'NLe',
    'status': 'completed',
    'payment_status': 'confirmed',
    'paid': 'Afrimoney',
    'amount': 123,
    'confirmed_at': '2026-12-10T08:23:08Z'
  };
  test('History matches method and status together', () {
    expect(matchesHistory(trip, 'AFRI', 'completed'), isTrue);
    expect(matchesHistory(trip, 'REQ-38', 'expired'), isFalse);
  });
  test('Confirmed earnings distinguish period, method and currency', () {
    final totals = confirmedEarnings([
      trip,
      {...trip, 'currency': 'USD', 'amount': 3},
      {...trip, 'payment_status': 'reported'},
      {...trip, 'confirmed_at': '2026-12-11T00:00:00Z'}
    ], DateTime.utc(2026, 12, 10), DateTime.utc(2026, 12, 11));
    expect(totals, {'NLe · Afrimoney': 123.0, 'USD · Afrimoney': 3.0});
  });
}
