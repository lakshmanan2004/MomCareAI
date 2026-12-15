/// Runtime environment configuration sourced from `--dart-define` values.
///
/// Never hardcode API keys or secrets in source control.
class AppConfig {
  AppConfig._();

  static const String apiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://10.0.2.2:8000/api/v1',
  );

  static const String firebaseWebApiKey = String.fromEnvironment(
    'FIREBASE_WEB_API_KEY',
    defaultValue: '',
  );

  static const String firebaseProjectId = String.fromEnvironment(
    'FIREBASE_PROJECT_ID',
    defaultValue: 'momcareai-6b983',
  );

  static const String firebaseRegion = String.fromEnvironment(
    'FIREBASE_REGION',
    defaultValue: 'asia-south1',
  );

  static bool get hasFirebaseWebApiKey => firebaseWebApiKey.trim().isNotEmpty;
}
