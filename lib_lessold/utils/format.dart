import 'package:intl/intl.dart';

final _number = NumberFormat('#,##0.00');
final _dateFmt = DateFormat('MMM d, y');
final _dateTimeFmt = DateFormat('MMM d, y · h:mm a');

/// Money is stored as whole cents (centavos), so 12345 -> "₱123.45".
String pesos(int cents) => '₱${_number.format(cents / 100)}';
String dollars(int cents) => '\$${_number.format(cents / 100)}';
String moneyIn(String currency, int cents) =>
    currency == 'USD' ? dollars(cents) : pesos(cents);

String formatDate(DateTime d) => _dateFmt.format(d);
String formatDateTime(DateTime d) => _dateTimeFmt.format(d);

DateTime dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

/// Days from today until [due]. Negative means overdue.
int daysUntil(DateTime due) =>
    dateOnly(due).difference(dateOnly(DateTime.now())).inDays;

String dueText(DateTime due) {
  final d = daysUntil(due);
  if (d < 0) return 'Overdue by ${-d} day${d == -1 ? '' : 's'}';
  if (d == 0) return 'Due today';
  if (d == 1) return 'Due tomorrow';
  return 'Due in $d days';
}

/// The next due date after [due]: +7 days (weekly) or +1 month (monthly).
DateTime nextDueAfter(DateTime due, String frequency) {
  if (frequency == 'weekly') {
    return DateTime(due.year, due.month, due.day + 7);
  }
  final year = due.month == 12 ? due.year + 1 : due.year;
  final month = due.month == 12 ? 1 : due.month + 1;
  final lastDay = DateTime(year, month + 1, 0).day;
  final day = due.day > lastDay ? lastDay : due.day;
  return DateTime(year, month, day);
}

String periodName(String period) {
  switch (period) {
    case 'daily':
      return 'Daily';
    case 'weekly':
      return 'Weekly';
    default:
      return 'Monthly';
  }
}

String periodNow(String period) {
  switch (period) {
    case 'daily':
      return 'today';
    case 'weekly':
      return 'this week';
    default:
      return 'this month';
  }
}
