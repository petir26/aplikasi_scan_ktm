class ApiConstants {
  // LAN address of this development computer for a physical Android phone.
  // Update this value when the computer changes Wi-Fi networks.
  static const baseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://10.121.194.26:8080/api',
  );
  static const apiKey = String.fromEnvironment(
    'API_KEY',
    defaultValue: 'dev-ktm-scanner-key',
  );
}
