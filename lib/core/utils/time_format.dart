const _weekdaysShort = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
const _weekdaysFull = [
  'Monday',
  'Tuesday',
  'Wednesday',
  'Thursday',
  'Friday',
  'Saturday',
  'Sunday',
];
const _monthsShort = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec',
];
const _monthsFull = [
  'January',
  'February',
  'March',
  'April',
  'May',
  'June',
  'July',
  'August',
  'September',
  'October',
  'November',
  'December',
];

String _two(int n) => n.toString().padLeft(2, '0');

/// "23:59"
String formatTime(DateTime d) => '${_two(d.hour)}:${_two(d.minute)}';

/// "Wed, 21 Oct"
String formatShortDate(DateTime d) =>
    '${_weekdaysShort[d.weekday - 1]}, ${d.day} ${_monthsShort[d.month - 1]}';

/// "Wednesday, 21 October 2026"
String formatFullDate(DateTime d) =>
    '${_weekdaysFull[d.weekday - 1]}, ${d.day} ${_monthsFull[d.month - 1]} ${d.year}';

/// "Oct"
String monthShort(DateTime d) => _monthsShort[d.month - 1];

/// Whole calendar days from [from] to [to] (0 = same day, 1 = next day).
int calendarDaysBetween(DateTime from, DateTime to) => DateTime.utc(
  to.year,
  to.month,
  to.day,
).difference(DateTime.utc(from.year, from.month, from.day)).inDays;
