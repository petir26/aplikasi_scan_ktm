class NimParser {
  static bool isValid(String value) => RegExp(r'^\d{8,15}$').hasMatch(value);
}
