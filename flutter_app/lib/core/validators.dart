class TravelValidators {
  static String? name(String? raw) {
    final value = (raw ?? '').trim();
    if (value.length < 2 || value.length > 120) {
      return 'Enter your name (2–120 characters).';
    }
    return null;
  }

  static String? email(String? raw) {
    final value = (raw ?? '').trim();
    if (value.length > 190 ||
        !RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(value)) {
      return 'Enter a valid email address.';
    }
    return null;
  }

  static String? password(String? value) {
    final text = value ?? '';
    if (text.length < 8 || text.length > 72) {
      return 'Use 8–72 characters.';
    }
    if (!RegExp(r'[A-Za-z]').hasMatch(text) ||
        !RegExp(r'[0-9]').hasMatch(text)) {
      return 'Include at least one letter and one number.';
    }
    return null;
  }

  static String? confirmPassword(String? confirm, String password) {
    if (confirm != password) return 'Passwords do not match.';
    return null;
  }

  static int passwordStrength(String value) {
    var score = 0;
    if (value.length >= 8) score++;
    if (RegExp(r'[A-Za-z]').hasMatch(value) &&
        RegExp(r'[0-9]').hasMatch(value)) score++;
    if (RegExp(r'[^A-Za-z0-9]').hasMatch(value)) score++;
    if (value.length >= 12) score++;
    return score;
  }
}
