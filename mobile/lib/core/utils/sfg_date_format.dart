const List<String> _sfgShortMonths = [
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

/// Formats [value] in the device's local timezone as `1 Jan 2027`.
String formatSfgDate(DateTime value) {
  final local = value.toLocal();
  final month = _sfgShortMonths[local.month - 1];
  return '${local.day} $month ${local.year}';
}

/// Formats [value] in the device's local timezone as `1 Jan 2027, 9:15 AM`.
String formatSfgDateTime(DateTime value) {
  final local = value.toLocal();
  final date = formatSfgDate(local);
  final hour12 = local.hour % 12 == 0 ? 12 : local.hour % 12;
  final minute = local.minute.toString().padLeft(2, '0');
  final period = local.hour < 12 ? 'AM' : 'PM';
  return '$date, $hour12:$minute $period';
}
