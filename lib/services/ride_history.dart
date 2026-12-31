/// History filters operate on the signed-in participant's existing trip board.
bool matchesHistory(Map<String, dynamic> row, String query, String status) {
  final match = ['code', 'pickup', 'destination', 'paid'].any((key) =>
      (row[key]?.toString() ?? '')
          .toLowerCase()
          .contains(query.trim().toLowerCase()));
  return match &&
      (status == 'All' ||
          row['status'] == status ||
          (status == 'expired' && row['expired'] == true));
}

/// Group by currency as well as method so historic amounts never change unit.
Map<String, double> confirmedEarnings(
    Iterable<Map<String, dynamic>> rows, DateTime from, DateTime until) {
  final totals = <String, double>{};
  for (final row in rows) {
    final at = DateTime.tryParse(row['confirmed_at']?.toString() ?? '');
    final amount = row['amount'];
    if (row['status'] != 'completed' ||
        row['payment_status'] != 'confirmed' ||
        at == null ||
        at.isBefore(from) ||
        !at.isBefore(until) ||
        amount is! num) {
      continue;
    }
    final key = "${row['currency']} · ${row['paid']}";
    totals.update(key, (n) => n + amount.toDouble(),
        ifAbsent: () => amount.toDouble());
  }
  return totals;
}
