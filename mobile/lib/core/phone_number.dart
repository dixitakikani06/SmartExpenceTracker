/// "98765 43210", "098765 43210" or "+91 98765-43210" → "+919876543210".
/// Other countries need their "+" code. Returns null when the number is not valid.
String? normalizePhone(String input) {
  final s = input.replaceAll(RegExp(r'[\s().-]'), '');
  final indian = RegExp(r'^(?:\+?91|0)?([6-9][0-9]{9})$').firstMatch(s);
  if (indian != null) return '+91${indian[1]}';
  if (s.startsWith('+91')) return null;
  return RegExp(r'^\+[1-9][0-9]{7,14}$').hasMatch(s) ? s : null;
}
