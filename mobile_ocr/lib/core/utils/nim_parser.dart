class NimParser {
  static String sanitize(String value) =>
      value.trim().replaceAll(RegExp(r'\s+'), '');

  static bool isValid(String value) => RegExp(r'^\d{8,15}$').hasMatch(value);
}
