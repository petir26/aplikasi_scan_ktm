class ApiConstants {
  // Android emulator host address. For a physical phone, pass the computer's
  // LAN address with --dart-define=API_BASE_URL=http://<HOST_IP>:8080/api.
  static const baseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://10.0.2.2:8080/api',
  );
  static const apiKey = String.fromEnvironment(
    'API_KEY',
    defaultValue: 'dev-ktm-scanner-key',
  );
}
