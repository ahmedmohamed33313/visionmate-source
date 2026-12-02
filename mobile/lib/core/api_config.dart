/// Where the Django backend lives.
///
/// Override at build time, e.g.
///   flutter run --dart-define=API_BASE_URL=https://visionmate-api.onrender.com
///   flutter build apk --dart-define=API_BASE_URL=https://visionmate-api.onrender.com
class ApiConfig {
  static const String baseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'https://visionmate33313.pythonanywhere.com',
  );
}
