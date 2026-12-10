class ApiConstants {
  // Android emulator: 10.0.2.2. For a physical phone, use the computer's LAN IP.
  static const baseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://10.0.2.2:8080/api',
  );
  static const apiKey = String.fromEnvironment(
    'API_KEY',
    defaultValue: 'dev-ktm-scanner-key',
  );
}
