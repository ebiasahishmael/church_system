String? validateNewPassword(String? value) {
  if (value == null || value.isEmpty) return 'Enter a new password.';
  if (value.length < 8) return 'Use at least 8 characters.';
  if (value.length > 128) return 'Use no more than 128 characters.';
  if (value.trim().isEmpty) return 'The password cannot contain only spaces.';
  return null;
}

String? validateRecoveryEmail(String? value) {
  final email = value?.trim() ?? '';
  if (!RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(email)) {
    return 'Enter a valid email address.';
  }
  return null;
}
