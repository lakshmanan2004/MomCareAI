import 'auth_strings.dart';

class AuthValidators {
  AuthValidators._();

  static final RegExp _emailRegex = RegExp(
    r'^[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}$',
  );

  static String? validateEmail(String? value, AuthStrings strings) {
    final trimmed = (value ?? '').trim();
    if (trimmed.isEmpty) {
      return strings.emailRequired;
    }
    if (!_emailRegex.hasMatch(trimmed)) {
      return strings.emailInvalid;
    }
    return null;
  }

  static String? validateFullName(String? value, AuthStrings strings) {
    final trimmed = (value ?? '').trim();
    if (trimmed.isEmpty) {
      return strings.nameRequired;
    }
    if (trimmed.length < 2 || trimmed.length > 80) {
      return strings.nameLength;
    }
    return null;
  }

  static String? validateLoginPassword(String? value, AuthStrings strings) {
    if ((value ?? '').isEmpty) {
      return strings.passwordRequired;
    }
    return null;
  }

  static String? validateStrongPassword(String? value, AuthStrings strings) {
    final password = value ?? '';
    if (password.isEmpty) {
      return strings.passwordRequired;
    }
    if (password.length < 8) {
      return strings.passwordTooShort;
    }
    final hasUpper = RegExp(r'[A-Z]').hasMatch(password);
    final hasLower = RegExp(r'[a-z]').hasMatch(password);
    final hasDigit = RegExp(r'[0-9]').hasMatch(password);
    if (!hasUpper || !hasLower || !hasDigit) {
      return strings.passwordComplexity;
    }
    return null;
  }

  static String? validateConfirmPassword(
    String? value,
    String password,
    AuthStrings strings,
  ) {
    if ((value ?? '').isEmpty) {
      return strings.confirmPasswordRequired;
    }
    if (value != password) {
      return strings.passwordsDoNotMatch;
    }
    return null;
  }
}
