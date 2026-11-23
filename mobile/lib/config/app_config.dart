class AppConfig {
  AppConfig._();

  static const apiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://10.0.2.2:3000/api',
  );

  static String get normalizedApiBaseUrl =>
      apiBaseUrl.replaceFirst(RegExp(r'/+$'), '');

  static String get serverBaseUrl => normalizedApiBaseUrl.endsWith('/api')
      ? normalizedApiBaseUrl.substring(0, normalizedApiBaseUrl.length - 4)
      : normalizedApiBaseUrl;

  static String absoluteUrl(String value) {
    if (value.startsWith('http://') || value.startsWith('https://')) return value;
    return '$serverBaseUrl${value.startsWith('/') ? value : '/$value'}';
  }
}
